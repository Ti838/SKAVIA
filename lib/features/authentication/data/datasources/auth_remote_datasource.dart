import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/storage/secure_storage_service.dart';
import 'desktop_google_oauth.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../profile/data/datasources/profile_remote_datasource.dart';

class AuthRemoteDataSource {
  /// Cached delivery channel and targets for OTP verification
  static String? latestDeliveryChannel;
  static String? latestTargetPhone;
  static String? latestTargetEmail;
  fb.FirebaseAuth? get _firebaseAuth {
    try {
      return fb.FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  SupabaseClient? get _supabase => tryGetSupabaseClient();

  static const String _desktopSessionTokenKey = 'desktop_session_resume_token_v1';
  static bool get _isDesktopSessionPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  static const String _googleWebClientId =
      '691596725478-qf8kcvtltvjh8mio4su339jh9iqp24s1.apps.googleusercontent.com';

  GoogleSignIn? _googleSignInInstance;
  GoogleSignIn get _googleSignIn => _googleSignInInstance ??= GoogleSignIn(
    scopes: ['email', 'profile'],
    serverClientId: kIsWeb ? null : _googleWebClientId,
  );

  fb.User? get currentFirebaseUser => _firebaseAuth?.currentUser;
  Session? get currentSupabaseSession => _supabase?.auth.currentSession;

  fb.FirebaseAuth _requireFirebaseAuth() {
    final auth = _firebaseAuth;
    if (auth == null) {
      throw fb.FirebaseAuthException(
        code: 'firebase-not-initialized',
        message: 'Authentication service is not initialized yet.',
      );
    }
    return auth;
  }

  /// Sign In with Email & Password
  Future<fb.UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _requireFirebaseAuth().signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (credential.user != null) {
      await _syncUserToSupabase(
        userId: credential.user!.uid,
        fullName: credential.user!.displayName ?? 'SKAVIA Member',
        email: credential.user!.email,
        phone: credential.user!.phoneNumber,
      );
    }
    return credential;
  }

  /// Register new user with Email, Password & Full Name, and selected Primary Role
  Future<fb.UserCredential> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String primaryRole = 'Individual Customer',
  }) async {
    final credential = await _requireFirebaseAuth()
        .createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );

    if (credential.user != null) {
      await credential.user!.updateDisplayName(fullName);

      await _syncUserToSupabase(
        userId: credential.user!.uid,
        fullName: fullName,
        email: email.trim(),
        phone: phone,
        primaryRole: primaryRole,
      );
    }
    return credential;
  }

  Future<fb.UserCredential> _signInWithCredentialWithRetry(
    fb.AuthCredential credential,
  ) async {
    const maxAttempts = 3;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await _requireFirebaseAuth().signInWithCredential(credential);
      } on fb.FirebaseAuthException catch (e) {
        final msg = (e.message ?? '').toLowerCase();
        final transient = e.code == 'network-request-failed' ||
            (e.code == 'internal-error' &&
                (msg.contains('connection reset') ||
                    msg.contains('timed out') ||
                    msg.contains('unable to resolve host') ||
                    msg.contains('eof')));
        if (!transient || attempt == maxAttempts) {
          rethrow;
        }
        await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
      }
    }
    throw fb.FirebaseAuthException(
      code: 'internal-error',
      message: 'Authentication could not complete after retries.',
    );
  }

  /// Sign In with Google & Sync to Supabase
  Future<fb.UserCredential?> signInWithGoogle() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux)) {
      try {
        final tokens = await performDesktopGoogleOAuth(
          webOrigin: AppConfig.releaseApiBaseUrl,
        );
        if (tokens == null) return null;
        final credential = fb.GoogleAuthProvider.credential(
          accessToken: tokens.accessToken,
          idToken: tokens.idToken,
        );
        final userCredential = await _signInWithCredentialWithRetry(credential);
        if (userCredential.user != null) {
          await _syncUserToSupabase(
            userId: userCredential.user!.uid,
            fullName: userCredential.user!.displayName ?? 'Google User',
            email: userCredential.user!.email,
            phone: userCredential.user!.phoneNumber,
          );
        }
        return userCredential;
      } on fb.FirebaseAuthException {
        rethrow;
      } catch (e) {
        debugPrint('[Desktop Google Auth Error]: $e');
        rethrow;
      }
    }
    try {
      // Clear any cached Google session so account picker stays predictable
      await _googleSignIn.signOut().catchError((_) => null);

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      if (googleAuth.accessToken == null && googleAuth.idToken == null) {
        throw fb.FirebaseAuthException(
          code: 'google-sign-in-missing-tokens',
          message:
              'Google Sign-In returned no tokens. '
              'Please add your debug SHA-1 fingerprint to Firebase Console.',
        );
      }

      final fb.AuthCredential credential = fb.GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _signInWithCredentialWithRetry(credential);
      if (userCredential.user != null) {
        await _syncUserToSupabase(
          userId: userCredential.user!.uid,
          fullName:
              userCredential.user!.displayName ??
              googleUser.displayName ??
              'Google User',
          email: userCredential.user!.email ?? googleUser.email,
          phone: userCredential.user!.phoneNumber,
        );
      }
      return userCredential;
    } on fb.FirebaseAuthException catch (e) {
      debugPrint('[Google Auth FirebaseException]: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[Google Auth Error]: $e');
      rethrow;
    }
  }

  /// Returns true if the decoded Firebase ID token already carries the
  /// Postgres `authenticated` role claim required by Supabase RLS policies.
  static bool jwtHasAuthenticatedRole(String? token) {
    if (token == null || token.isEmpty) return false;
    final parts = token.split('.');
    if (parts.length < 2) return false;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is Map<String, dynamic>) {
        return payload['role'] == 'authenticated';
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  /// Restores a persisted Windows/Linux desktop session via Supabase-backed
  /// revocable session token when Firebase C++ SDK starts without disk persistence.
  Future<bool> restoreDesktopSessionIfAvailable() async {
    if (!_isDesktopSessionPlatform) return false;
    final auth = _firebaseAuth;
    if (auth == null) return false;
    if (auth.currentUser != null) return true;

    final savedToken = await SecureStorageService().read(
      key: _desktopSessionTokenKey,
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
          await SecureStorageService().delete(key: _desktopSessionTokenKey);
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
      if (jwtHasAuthenticatedRole(currentToken)) return true;
      await _callFirebaseAuthSync(
        user: user,
        idToken: currentToken,
        syncProfile: true,
      );
      return jwtHasAuthenticatedRole(await user.getIdToken());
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

    if (decoded['claimsUpdated'] == true || !jwtHasAuthenticatedRole(token)) {
      await user.getIdToken(true);
    }
  }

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

  /// Send Verification OTP via SKAVIA Cloud OTP Engine (Real SMS gateway or Email via Resend/SMTP).
  Future<void> sendPhoneOtp({
    required String phoneNumber,
    String? email,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(fb.FirebaseAuthException error) onVerificationFailed,
    required void Function(fb.PhoneAuthCredential credential)
    onVerificationCompleted,
    void Function(String verificationId)? onCodeAutoRetrievalTimeout,
  }) async {
    latestTargetPhone = phoneNumber;
    latestTargetEmail = (email != null && email.trim().isNotEmpty)
        ? email.trim()
        : null;
    latestDeliveryChannel = null;

    try {
      final url = Uri.parse(
        '${AppConfig.releaseApiBaseUrl}/api/public/auth/phone/send-otp',
      );
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phoneNumber': phoneNumber,
              if (latestTargetEmail != null) 'email': latestTargetEmail,
            }),
          )
          .timeout(const Duration(seconds: 15));

      Map<String, dynamic> data = <String, dynamic>{};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}

      if (response.statusCode == 200 && data['success'] == true) {
        final verificationId =
            data['verificationId']?.toString() ??
            'vid_${DateTime.now().millisecondsSinceEpoch}';
        latestDeliveryChannel = data['deliveryChannel']?.toString();
        final deliveredEmail = data['email']?.toString();
        if (deliveredEmail != null && deliveredEmail.isNotEmpty) {
          latestTargetEmail = deliveredEmail;
        }
        onCodeSent(verificationId, null);
        return;
      }

      final errorMsg =
          data['error']?.toString() ?? 'Failed to dispatch verification code.';
      final code = response.statusCode == 429
          ? 'too-many-requests'
          : (response.statusCode == 400
                ? 'invalid-phone-number'
                : 'otp-dispatch-failed');
      onVerificationFailed(
        fb.FirebaseAuthException(code: code, message: errorMsg),
      );
    } catch (e) {
      debugPrint('[Cloud OTP Dispatch Error]: $e');
      onVerificationFailed(
        fb.FirebaseAuthException(
          code: 'network-request-failed',
          message: 'Unable to reach verification server. Please check your internet connection and try again.',
        ),
      );
    }
  }

  /// Send 6-digit OTP directly to user's Email via Resend/SMTP.
  Future<void> sendEmailOtp({
    required String email,
    required void Function(String verificationId) onCodeSent,
    required void Function(fb.FirebaseAuthException error) onVerificationFailed,
  }) async {
    final trimmed = email.trim();
    latestTargetPhone = null;
    latestTargetEmail = trimmed;
    latestDeliveryChannel = null;

    try {
      final url = Uri.parse(
        '${AppConfig.releaseApiBaseUrl}/api/public/auth/email/send-otp',
      );
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': trimmed}),
          )
          .timeout(const Duration(seconds: 15));

      Map<String, dynamic> data = <String, dynamic>{};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}
      if (response.statusCode == 200 && data['success'] == true) {
        final verificationId =
            data['verificationId']?.toString() ??
            'vid_${DateTime.now().millisecondsSinceEpoch}';
        latestDeliveryChannel = data['deliveryChannel']?.toString() ?? 'email';
        onCodeSent(verificationId);
        return;
      }

      final errorMsg =
          data['error']?.toString() ?? 'Failed to send verification email.';
      onVerificationFailed(
        fb.FirebaseAuthException(
          code: response.statusCode == 429
              ? 'too-many-requests'
              : 'otp-dispatch-failed',
          message: errorMsg,
        ),
      );
    } catch (e) {
      debugPrint('[Email OTP Dispatch Error]: $e');
      onVerificationFailed(
        fb.FirebaseAuthException(
          code: 'network-request-failed',
          message: 'Unable to reach verification server. Please check your internet connection.',
        ),
      );
    }
  }

  /// Verify 6-digit OTP code strictly on server, then authenticate into Firebase & Supabase.
  Future<fb.UserCredential> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
    String? fullName,
    String? phoneNumber,
    String? emailAddress,
  }) async {
    final phone = (phoneNumber != null && phoneNumber.trim().isNotEmpty)
        ? phoneNumber.trim()
        : (latestTargetPhone ?? '');
    final email = (emailAddress != null && emailAddress.trim().isNotEmpty)
        ? emailAddress.trim()
        : (latestTargetEmail ?? '');
    final isEmailOnlyFlow = phone.isEmpty && email.isNotEmpty;
    final code = smsCode.trim();

    if (code.length != 6 || !RegExp(r'^\d{6}$').hasMatch(code)) {
      throw fb.FirebaseAuthException(
        code: 'invalid-verification-code',
        message: 'Please enter a valid 6-digit numeric verification code.',
      );
    }

    final url = Uri.parse(
      isEmailOnlyFlow
          ? '${AppConfig.releaseApiBaseUrl}/api/public/auth/email/verify-otp'
          : '${AppConfig.releaseApiBaseUrl}/api/public/auth/phone/verify-otp',
    );
    final response = await http
        .post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            if (isEmailOnlyFlow) 'email': email else 'phoneNumber': phone,
            'smsCode': code,
            'verificationId': verificationId,
            'fullName': fullName,
          }),
        )
        .timeout(const Duration(seconds: 15));

    Map<String, dynamic> data = <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}

    if (response.statusCode != 200 || data['success'] != true) {
      final serverMessage =
          data['error']?.toString() ??
          'Invalid or expired verification code. Please check the 6-digit OTP or tap Resend.';
      final codeStr = response.statusCode == 429
          ? 'too-many-requests'
          : 'invalid-verification-code';
      throw fb.FirebaseAuthException(code: codeStr, message: serverMessage);
    }

    final userMap = data['user'] as Map<String, dynamic>?;
    final customToken = data['customToken']?.toString().trim();
    final existingEmail = userMap?['existingEmail']?.toString();
    if (!isEmailOnlyFlow &&
        existingEmail != null &&
        existingEmail.isNotEmpty &&
        !existingEmail.endsWith('@skavia.internal')) {
      throw fb.FirebaseAuthException(
        code: 'account-exists-with-different-credential',
        message:
            'This phone number is already linked to $existingEmail. Please sign in with Email or Google.',
      );
    }

    final resolvedName = userMap?['displayName']?.toString() ?? fullName;

    final auth = _requireFirebaseAuth();
    if (customToken == null || customToken.isEmpty) {
      throw fb.FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Verification token missing from server response. Please request a new OTP.',
      );
    }
    final fb.UserCredential credential = await auth.signInWithCustomToken(
      customToken,
    );

    latestDeliveryChannel = null;
    latestTargetEmail = null;

    if (credential.user != null) {
      if (resolvedName != null && resolvedName.isNotEmpty) {
        await credential.user!.updateDisplayName(resolvedName);
      }
      await _syncUserToSupabase(
        userId: credential.user!.uid,
        fullName:
            credential.user!.displayName ?? resolvedName ?? 'SKAVIA Member',
        email: isEmailOnlyFlow ? email : credential.user!.email,
        phone: phone.isNotEmpty ? phone : null,
      );
    }
    return credential;
  }

  /// Sign In directly with a PhoneAuthCredential (for auto-retrieval / instant verification)
  Future<fb.UserCredential> signInWithPhoneCredential(
    fb.AuthCredential credential, {
    String? fullName,
  }) async {
    final userCredential = await _requireFirebaseAuth().signInWithCredential(
      credential,
    );
    if (userCredential.user != null) {
      if (fullName != null && fullName.isNotEmpty) {
        await userCredential.user!.updateDisplayName(fullName);
      }
      await _syncUserToSupabase(
        userId: userCredential.user!.uid,
        fullName:
            userCredential.user!.displayName ?? fullName ?? 'SKAVIA Member',
        phone: userCredential.user!.phoneNumber,
      );
    }
    return userCredential;
  }

  /// Send password reset link to user email
  Future<void> sendPasswordResetEmail({required String email}) async {
    await _requireFirebaseAuth().sendPasswordResetEmail(email: email.trim());
  }

  /// Sign Out from all sessions
  Future<void> signOut() async {
    latestDeliveryChannel = null;
    latestTargetEmail = null;
    latestTargetPhone = null;
    final futures = <Future<void>>[
      SecureStorageService().delete(key: _desktopSessionTokenKey).catchError((_) {}),
    ];
    if (_firebaseAuth != null) {
      futures.add(_firebaseAuth!.signOut());
    }
    futures.add(_googleSignIn.signOut().catchError((_) => null));
    if (_supabase != null) {
      futures.add(_supabase!.auth.signOut().catchError((_) {}));
    }
    await Future.wait(futures);
  }
}
