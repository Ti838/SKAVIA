part of 'auth_remote_datasource.dart';

/// Signing in with a code sent by SMS or mail.
mixin _AuthRemoteDataSourceCodes
    on _AuthRemoteDataSourceBase, _AuthRemoteDataSourceSession {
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
    AuthRemoteDataSource.latestTargetPhone = phoneNumber;
    AuthRemoteDataSource.latestTargetEmail =
        (email != null && email.trim().isNotEmpty) ? email.trim() : null;
    AuthRemoteDataSource.latestDeliveryChannel = null;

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
              if (AuthRemoteDataSource.latestTargetEmail != null)
                'email': AuthRemoteDataSource.latestTargetEmail,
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
        AuthRemoteDataSource.latestDeliveryChannel = data['deliveryChannel']
            ?.toString();
        final deliveredEmail = data['email']?.toString();
        if (deliveredEmail != null && deliveredEmail.isNotEmpty) {
          AuthRemoteDataSource.latestTargetEmail = deliveredEmail;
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
    AuthRemoteDataSource.latestTargetPhone = null;
    AuthRemoteDataSource.latestTargetEmail = trimmed;
    AuthRemoteDataSource.latestDeliveryChannel = null;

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
        AuthRemoteDataSource.latestDeliveryChannel =
            data['deliveryChannel']?.toString() ?? 'email';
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
        : (AuthRemoteDataSource.latestTargetPhone ?? '');
    final email = (emailAddress != null && emailAddress.trim().isNotEmpty)
        ? emailAddress.trim()
        : (AuthRemoteDataSource.latestTargetEmail ?? '');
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

    AuthRemoteDataSource.latestDeliveryChannel = null;
    AuthRemoteDataSource.latestTargetEmail = null;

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
}
