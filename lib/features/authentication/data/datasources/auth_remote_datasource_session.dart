part of 'auth_remote_datasource.dart';

/// Keeps the server's copy of the account and session in step.
mixin _AuthRemoteDataSourceSession on _AuthRemoteDataSourceBase {
  /// Restores a persisted Windows/Linux desktop session via Supabase-backed
  /// revocable session token when Firebase C++ SDK starts without disk persistence.
  Future<bool> restoreDesktopSessionIfAvailable() async {
    if (!AuthRemoteDataSource._supportsServerResumeSession) return false;
    final auth = _firebaseAuth;
    if (auth == null) return false;
    if (auth.currentUser != null) return true;

    final savedToken = await SecureStorageService().read(
      key: AuthRemoteDataSource._desktopSessionTokenKey,
    );
    if (savedToken == null || savedToken.trim().length < 32) return false;

    try {
      final response = await http
          .post(
            Uri.parse(AppConfig.firebaseSyncUrl),
            headers: {
              'Content-Type': 'application/json',
              'apikey': AppConfig.supabaseAnonKey,
            },
            body: jsonEncode({
              'mode': 'resume_desktop_session',
              'desktopSessionToken': savedToken.trim(),
            }),
          )
          .timeout(AppConfig.connectTimeout);

      final decoded = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : const <String, dynamic>{};
      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['ok'] != true) {
        if (response.statusCode == 401 || response.statusCode == 403) {
          await SecureStorageService().delete(
            key: AuthRemoteDataSource._desktopSessionTokenKey,
          );
        }
        return false;
      }

      final customToken = decoded['customToken']?.toString().trim() ?? '';
      if (customToken.isEmpty) return false;
      await auth.signInWithCustomToken(customToken);
      return auth.currentUser != null;
    } catch (e) {
      debugPrint('[Desktop Session Restore] Notice: $e');
      return false;
    }
  }

  /// Ensures an already-signed-in Firebase session carries `role: "authenticated"`
  /// before PostgREST queries run on cold start.
  Future<bool> ensureSessionClaimsReady() async {
    final user = _firebaseAuth?.currentUser;
    if (user == null) return false;
    try {
      final currentToken = await user.getIdToken();
      final existingResume = await SecureStorageService().read(
        key: AuthRemoteDataSource._desktopSessionTokenKey,
      );
      if (AuthRemoteDataSource.jwtHasAuthenticatedRole(currentToken) &&
          (!AuthRemoteDataSource._supportsServerResumeSession ||
              (existingResume != null && existingResume.trim().length >= 32))) {
        return true;
      }
      await _callFirebaseAuthSync(
        user: user,
        idToken: currentToken,
        syncProfile: true,
      );
      return AuthRemoteDataSource.jwtHasAuthenticatedRole(
        await user.getIdToken(),
      );
    } catch (e) {
      debugPrint('[Firebase Claim Bootstrap Notice]: $e');
      return false;
    }
  }

  Future<void> _callFirebaseAuthSync({
    required fb.User user,
    required String? idToken,
    String? fullName,
    String? email,
    String? phone,
    String primaryRole = 'Individual Customer',
    bool syncProfile = true,
  }) async {
    final token = (idToken != null && idToken.isNotEmpty)
        ? idToken
        : await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Firebase ID token could not be retrieved.');
    }

    final response = await http
        .post(
          Uri.parse(AppConfig.firebaseSyncUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
            'apikey': AppConfig.supabaseAnonKey,
          },
          body: jsonEncode({
            'syncProfile': syncProfile,
            if (fullName != null && fullName.trim().isNotEmpty)
              'fullName': fullName.trim(),
            if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
            if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
            'primaryRole': primaryRole,
            if (AuthRemoteDataSource._supportsServerResumeSession) ...{
              'issueDesktopSession': true,
              'deviceOs': defaultTargetPlatform.name,
            },
          }),
        )
        .timeout(AppConfig.receiveTimeout);

    Map<String, dynamic> decoded = <String, dynamic>{};
    try {
      final parsed = jsonDecode(response.body);
      if (parsed is Map<String, dynamic>) decoded = parsed;
    } catch (_) {}

    if (response.statusCode != 200 || decoded['ok'] != true) {
      final detail =
          decoded['error']?.toString() ??
          'HTTP ${response.statusCode} while syncing session';
      throw Exception('Account sync failed: $detail');
    }

    final resumeToken = decoded['desktopSessionToken']?.toString().trim() ?? '';
    if (AuthRemoteDataSource._supportsServerResumeSession &&
        resumeToken.length >= 32) {
      await SecureStorageService().write(
        key: AuthRemoteDataSource._desktopSessionTokenKey,
        value: resumeToken,
      );
    }

    if (decoded['claimsUpdated'] == true ||
        !AuthRemoteDataSource.jwtHasAuthenticatedRole(token)) {
      await user.getIdToken(true);
    }
  }

  @override
  /// Synchronize User Record into Firebase Claims + Supabase `users`, `customer_profiles`, `worker_profiles` & `user_sessions`
  Future<void> _syncUserToSupabase({
    required String userId,
    required String fullName,
    String? email,
    String? phone,
    String primaryRole = 'Individual Customer',
  }) async {
    final firebaseUser = _firebaseAuth?.currentUser;
    if (firebaseUser == null) return;

    try {
      final idToken = await firebaseUser.getIdToken();
      await _callFirebaseAuthSync(
        user: firebaseUser,
        idToken: idToken,
        fullName: fullName,
        email: email,
        phone: phone,
        primaryRole: primaryRole,
        syncProfile: true,
      );

      final supabase = _supabase;
      if (supabase != null) {
        await ProfileRemoteDataSource(supabase: supabase)
            .registerCurrentSession(userId);
      }
    } catch (e) {
      debugPrint('[Supabase Sync Error]: $e');
      rethrow;
    }
  }

  /// Sign Out from all sessions
  Future<void> signOut() async {
    AuthRemoteDataSource.latestDeliveryChannel = null;
    AuthRemoteDataSource.latestTargetEmail = null;
    AuthRemoteDataSource.latestTargetPhone = null;
    String? savedResumeToken;
    try {
      savedResumeToken = await SecureStorageService().read(
        key: AuthRemoteDataSource._desktopSessionTokenKey,
      );
    } catch (_) {}

    // Needs the signed-in token, so it has to finish before Firebase signs out.
    await FcmPushService.instance.deactivateCurrentSession().timeout(
      const Duration(seconds: 4),
      onTimeout: () {},
    );

    final futures = <Future<void>>[
      SecureStorageService()
          .delete(key: AuthRemoteDataSource._desktopSessionTokenKey)
          .catchError((_) {}),
    ];
    if (savedResumeToken != null && savedResumeToken.trim().length >= 32) {
      futures.add(
        http
            .post(
              Uri.parse(AppConfig.firebaseSyncUrl),
              headers: {
                'Content-Type': 'application/json',
                'apikey': AppConfig.supabaseAnonKey,
              },
              body: jsonEncode({
                'mode': 'revoke_desktop_session',
                'desktopSessionToken': savedResumeToken.trim(),
              }),
            )
            .timeout(const Duration(seconds: 4))
            .then<void>((_) {}, onError: (_, _) {}),
      );
    }
    if (_firebaseAuth != null) {
      futures.add(_firebaseAuth!.signOut());
    }
    futures.add(_googleSignIn.signOut().catchError((_) => null));
    await Future.wait(futures);
  }
}
