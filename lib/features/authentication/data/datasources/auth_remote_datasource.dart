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

part 'auth_remote_datasource_session.dart';
part 'auth_remote_datasource_codes.dart';

/// Shared by the parts of [AuthRemoteDataSource].
abstract class _AuthRemoteDataSourceBase {
  fb.FirebaseAuth? get _firebaseAuth {
    try {
      return fb.FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  SupabaseClient? get _supabase => tryGetSupabaseClient();

  GoogleSignIn? _googleSignInInstance;

  GoogleSignIn get _googleSignIn => _googleSignInInstance ??= GoogleSignIn(
    scopes: ['email', 'profile'],
    serverClientId: kIsWeb ? null : AuthRemoteDataSource._googleWebClientId,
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
        final transient =
            e.code == 'network-request-failed' ||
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

  /// Send password reset link to user email
  Future<void> sendPasswordResetEmail({required String email}) async {
    await _requireFirebaseAuth().sendPasswordResetEmail(email: email.trim());
  }

  Future<void> _syncUserToSupabase({
    required String userId,
    required String fullName,
    String? email,
    String? phone,
    String primaryRole = 'Individual Customer',
  });
}

class AuthRemoteDataSource extends _AuthRemoteDataSourceBase
    with _AuthRemoteDataSourceSession, _AuthRemoteDataSourceCodes {
  /// Cached delivery channel and targets for OTP verification
  static String? latestDeliveryChannel;

  static String? latestTargetPhone;

  static String? latestTargetEmail;

  static const String _desktopSessionTokenKey =
      'desktop_session_resume_token_v1';

  static bool get _isDesktopSessionPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  static const String _googleWebClientId =
      '691596725478-qf8kcvtltvjh8mio4su339jh9iqp24s1.apps.googleusercontent.com';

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
}
