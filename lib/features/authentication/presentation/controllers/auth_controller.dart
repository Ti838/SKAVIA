import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../notifications/presentation/controllers/notification_center_controller.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../../../core/localization/bilingual_text.dart';

class AuthController extends ChangeNotifier {
  final AuthRemoteDataSource _dataSource = AuthRemoteDataSource();

  static String? _globalVerificationId;

  bool _isLoading = false;
  String? _errorMessage;
  fb.User? _user;
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  fb.User? get user => _user ?? _dataSource.currentFirebaseUser;
  bool get isAuthenticated => user != null;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? message) {
    _errorMessage = message;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Sign In with Email & Password
  Future<bool> login(String email, String password) async {
    _setLoading(true);
    _setError(null);
    try {
      final credential = await _dataSource.signInWithEmail(
        email: email,
        password: password,
      );
      _user = credential.user;
      _setLoading(false);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      _setError(
        localizedOrNull(e.message) ??
            pickText('Authentication failed.', 'সাইন ইন করা যায়নি।'),
      );
      _setLoading(false);
      return false;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Replaces the password after checking the current one.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _setLoading(true);
    _setError(null);
    try {
      final account = user;
      final email = account?.email;
      if (account == null || email == null) {
        _setError(pickText('Sign in again first.', 'আগে আবার সাইন ইন করুন।'));
        return false;
      }
      await account.reauthenticateWithCredential(
        fb.EmailAuthProvider.credential(
          email: email,
          password: currentPassword,
        ),
      );
      await account.updatePassword(newPassword);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      _setError(switch (e.code) {
        'wrong-password' || 'invalid-credential' => pickText(
          'The current password is not correct.',
          'বর্তমান পাসওয়ার্ড সঠিক নয়।',
        ),
        'weak-password' => pickText(
          'Choose a stronger password.',
          'আরও শক্ত পাসওয়ার্ড দিন।',
        ),
        'too-many-requests' => pickText(
          'Too many attempts. Try again in a few minutes.',
          'অনেকবার চেষ্টা হয়েছে। কয়েক মিনিট পরে আবার চেষ্টা করুন।',
        ),
        _ => pickText(
          'Could not change your password. Check your connection and try again.',
          'পাসওয়ার্ড বদলানো যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
        ),
      });
      return false;
    } catch (_) {
      _setError(
        pickText(
          'Could not change your password. Check your connection and try again.',
          'পাসওয়ার্ড বদলানো যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
        ),
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Whether this account signs in with a password (not only Google or phone).
  bool get hasPassword =>
      user?.providerData.any((p) => p.providerId == 'password') ?? false;

  Future<bool> loginWithEmail({
    required String email,
    required String password,
  }) => login(email, password);

  /// Register new user with selected primary role
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String primaryRole = 'Individual Customer',
  }) async {
    _setLoading(true);
    _setError(null);
    try {
      final credential = await _dataSource.registerWithEmail(
        fullName: fullName,
        email: email,
        password: password,
        phone: phone,
        primaryRole: primaryRole,
      );
      _user = credential.user;
      _setLoading(false);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      _setError(
        localizedOrNull(e.message) ??
            pickText('Registration failed.', 'নিবন্ধন করা যায়নি।'),
      );
      _setLoading(false);
      return false;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Sign In with Google
  Future<bool> loginWithGoogle() async {
    _setLoading(true);
    _setError(null);
    try {
      final credential = await _dataSource.signInWithGoogle();
      if (credential != null) {
        _user = credential.user;
        _setLoading(false);
        return true;
      }
      // User cancelled the Google sign-in picker
      _setLoading(false);
      return false;
    } on fb.FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'account-exists-with-different-credential':
          message = pickText(
            'An account already exists with the same email. Try signing in with email/password.',
            'এই ইমেইলে আগে থেকেই অ্যাকাউন্ট আছে। ইমেইল ও পাসওয়ার্ড দিয়ে সাইন ইন করে দেখুন।',
          );
          break;
        case 'invalid-credential':
          message = pickText(
            'Invalid credentials. Please try again.',
            'তথ্য সঠিক নয়। আবার চেষ্টা করুন।',
          );
          break;
        case 'google-sign-in-missing-tokens':
          message = pickText(
            'Google Sign-In configuration issue. Please contact support.',
            'Google সাইন ইনে সমস্যা হচ্ছে। সাপোর্টে যোগাযোগ করুন।',
          );
          break;
        case 'internal-error':
        case 'network-request-failed':
          final rawMsg = (e.message ?? '').toLowerCase();
          if (rawMsg.contains('connection reset') ||
              e.code == 'network-request-failed') {
            message = pickText(
              'Connection to Google Auth was reset by the network. Please switch Wi-Fi / mobile data or try again.',
              'Google-এর সঙ্গে সংযোগ কেটে গেছে। অন্য ওয়াই-ফাই বা মোবাইল ডেটা দিয়ে আবার চেষ্টা করুন।',
            );
          } else {
            message =
                localizedOrNull(e.message) ??
                pickText(
                  'Google Sign-In failed. Please try again.',
                  'Google সাইন ইন করা যায়নি। আবার চেষ্টা করুন।',
                );
          }
          break;
        default:
          message =
              localizedOrNull(e.message) ??
              pickText(
                'Google Sign-In failed. Please try again.',
                'Google সাইন ইন করা যায়নি। আবার চেষ্টা করুন।',
              );
      }
      _setError(message);
      _setLoading(false);
      return false;
    } catch (e) {
      final errStr = e.toString();
      // PlatformException from google_sign_in plugin
      if (errStr.contains('sign_in_canceled') ||
          errStr.contains('sign_in_cancelled') ||
          errStr.contains('ApiException: 12501')) {
        _setLoading(false);
        return false; // User cancelled — don't show error
      }
      if (errStr.contains('network_error') ||
          errStr.contains('ApiException: 7') ||
          errStr.contains('SocketException') ||
          errStr.contains('TimeoutException')) {
        _setError(
          pickText(
            'Network error. Please check your internet connection.',
            'নেটওয়ার্ক সমস্যা। ইন্টারনেট সংযোগ দেখে নিন।',
          ),
        );
      } else if (errStr.contains('ApiException: 10') ||
          errStr.contains('DEVELOPER_ERROR')) {
        _setError(
          pickText(
            'Google Sign-In is not configured correctly (code 10). '
                'SHA-1 fingerprint may need to be added to Firebase.',
            'Google সাইন ইন ঠিকভাবে সেট করা নেই (কোড ১০)। Firebase-এ SHA-1 ফিঙ্গারপ্রিন্ট যোগ করতে হতে পারে।',
          ),
        );
      } else if (errStr.contains('ApiException: 12500') ||
          errStr.contains('SIGN_IN_CURRENTLY_UNAVAILABLE')) {
        _setError(
          pickText(
            'Google Sign-In failed (code 12500). Please update Google Play Services '
                'and ensure a support email is configured in Firebase Google Sign-In settings.',
            'Google সাইন ইন করা যায়নি (কোড ১২৫০০)। Google Play Services আপডেট করুন এবং Firebase-এর Google সাইন ইন সেটিংসে সাপোর্ট ইমেইল আছে কি না দেখুন।',
          ),
        );
      } else if (errStr.contains('Account sync failed:')) {
        final cleaned = errStr.replaceFirst('Exception: ', '').trim();
        _setError(cleaned);
      } else {
        final cleaned = errStr
            .replaceFirst('Exception: ', '')
            .replaceAll('\n', ' ')
            .trim();
        final preview = cleaned.length > 140
            ? '${cleaned.substring(0, 140)}...'
            : cleaned;
        _setError(
          preview.isEmpty
              ? pickText(
                  'Google Sign-In failed. Please try again.',
                  'Google সাইন ইন করা যায়নি। আবার চেষ্টা করুন।',
                )
              : pickText(
                  'Google Sign-In failed: $preview',
                  'Google সাইন ইন করা যায়নি: $preview',
                ),
        );
      }
      _setLoading(false);
      return false;
    }
  }

  Future<bool> signInWithGoogle() => loginWithGoogle();

  String? _verificationId;
  String? get verificationId => _verificationId ?? _globalVerificationId;
  set verificationId(String? val) {
    _verificationId = val;
    _globalVerificationId = val;
  }

  /// Send OTP to phone number (with optional email delivery via Resend/SMTP)
  Future<bool> sendPhoneOtp(String phoneNumber, {String? email}) async {
    _setLoading(true);
    _setError(null);
    final completer = Completer<bool>();

    try {
      await _dataSource.sendPhoneOtp(
        phoneNumber: phoneNumber,
        email: email,
        onCodeSent: (verificationId, resendToken) {
          _verificationId = verificationId;
          _globalVerificationId = verificationId;
          _setLoading(false);
          if (!completer.isCompleted) completer.complete(true);
        },
        onVerificationFailed: (e) {
          debugPrint('[Firebase Phone Auth Error]: ${e.code} - ${e.message}');
          if (e.code == 'operation-not-allowed') {
            _setError(
              pickText(
                'Firebase Phone Authentication is disabled in Firebase Console (skavia-113a3). Please enable Phone sign-in in Firebase Console -> Authentication -> Sign-in method, or sign in using Email or Google.',
                'ফোন দিয়ে সাইন ইন এখন বন্ধ আছে। ইমেইল বা Google দিয়ে সাইন ইন করুন।',
              ),
            );
          } else if (e.code == 'invalid-phone-number') {
            _setError(
              pickText(
                'Invalid phone number format. Please ensure the number includes a valid Bangladesh prefix (e.g. 017... or +8801...).',
                'ফোন নম্বরটি সঠিক নয়। বাংলাদেশি নম্বর দিন (যেমন 017... বা +8801...)।',
              ),
            );
          } else if (e.code == 'quota-exceeded') {
            _setError(
              pickText(
                'Daily SMS quota exceeded. Please sign in using Email or Google, or use a test phone number in Firebase Console.',
                'আজকের এসএমএস সীমা শেষ হয়ে গেছে। ইমেইল বা Google দিয়ে সাইন ইন করুন।',
              ),
            );
          } else if (e.code == 'too-many-requests') {
            _setError(
              pickText(
                'Too many attempts from this device. Please wait a few minutes before trying again, or use Email / Google sign-in.',
                'এই ডিভাইস থেকে অনেকবার চেষ্টা করা হয়েছে। কয়েক মিনিট পরে আবার চেষ্টা করুন, অথবা ইমেইল / Google দিয়ে সাইন ইন করুন।',
              ),
            );
          } else if (e.code == 'app-not-authorized' ||
              (e.message != null &&
                  (e.message!.toLowerCase().contains('region') ||
                      e.message!.toLowerCase().contains('blocked')))) {
            _setError(
              pickText(
                'SMS to Bangladesh (+880) is not enabled in Firebase Console. Please add Bangladesh (+880) to Authentication -> Settings -> SMS region policy.',
                'বাংলাদেশি (+880) নম্বরে এসএমএস এখনও চালু নেই। ইমেইল বা Google দিয়ে সাইন ইন করুন।',
              ),
            );
          } else {
            _setError(
              localizedOrNull(e.message) ??
                  pickText(
                    'Phone verification failed.',
                    'ফোন যাচাই করা যায়নি।',
                  ),
            );
          }
          _setLoading(false);
          if (!completer.isCompleted) completer.complete(false);
        },
        onVerificationCompleted: (credential) async {
          try {
            final userCred = await _dataSource.signInWithPhoneCredential(
              credential,
            );
            _user = userCred.user;
          } catch (e) {
            debugPrint('[Phone Auth onVerificationCompleted auto-sign-in]: $e');
          }
          _setLoading(false);
          notifyListeners();
          if (!completer.isCompleted) completer.complete(true);
        },
        onCodeAutoRetrievalTimeout: (verificationId) {
          _verificationId = verificationId;
          _globalVerificationId = verificationId;
        },
      );
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future.timeout(
      const Duration(seconds: 45),
      onTimeout: () {
        _setLoading(false);
        _setError(
          pickText(
            'Verification code request timed out. Please check phone number.',
            'যাচাইকরণ কোডের অনুরোধে বেশি সময় লেগেছে। ফোন নম্বরটি দেখে নিন।',
          ),
        );
        return false;
      },
    );
  }

  /// Send 6-digit login OTP directly to an email inbox via Brevo/SMTP
  Future<bool> sendEmailOtp(String email) async {
    _setLoading(true);
    _setError(null);
    final completer = Completer<bool>();

    try {
      await _dataSource.sendEmailOtp(
        email: email,
        onCodeSent: (verificationId) {
          _verificationId = verificationId;
          _globalVerificationId = verificationId;
          _setLoading(false);
          if (!completer.isCompleted) completer.complete(true);
        },
        onVerificationFailed: (e) {
          _setError(
            localizedOrNull(e.message) ??
                pickText(
                  'Failed to send email verification code.',
                  'ইমেইলে যাচাইকরণ কোড পাঠানো যায়নি।',
                ),
          );
          _setLoading(false);
          if (!completer.isCompleted) completer.complete(false);
        },
      );
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _setLoading(false);
        _setError(
          pickText(
            'Email OTP request timed out. Please check your internet connection.',
            'ইমেইল কোডের অনুরোধে বেশি সময় লেগেছে। ইন্টারনেট সংযোগ দেখে নিন।',
          ),
        );
        return false;
      },
    );
  }

  /// Verify 6-digit SMS/Email code
  Future<bool> verifyPhoneOtp(
    String smsCode, {
    String? fullName,
    String? phoneNumber,
    String? emailAddress,
  }) async {
    final activeId = verificationId;
    if (activeId == null) {
      _setError(
        pickText(
          'Verification session expired. Please request a new code.',
          'যাচাইয়ের সময় শেষ হয়ে গেছে। নতুন কোড নিন।',
        ),
      );
      return false;
    }
    _setLoading(true);
    _setError(null);
    try {
      final credential = await _dataSource.verifyPhoneOtp(
        verificationId: activeId,
        smsCode: smsCode,
        fullName: fullName,
        phoneNumber: phoneNumber,
        emailAddress: emailAddress,
      );
      _user = credential.user;
      _setLoading(false);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      if (e.code == 'invalid-verification-code') {
        _setError(
          pickText(
            'Invalid verification code. Please check the 6-digit OTP.',
            'যাচাইকরণ কোডটি সঠিক নয়। ৬-সংখ্যার কোডটি দেখে নিন।',
          ),
        );
      } else if (e.code == 'session-expired') {
        _setError(
          pickText(
            'Verification session expired. Please tap Resend Code.',
            'যাচাইয়ের সময় শেষ হয়ে গেছে। আবার কোড পাঠান।',
          ),
        );
      } else {
        _setError(
          localizedOrNull(e.message) ??
              pickText('Invalid OTP code.', 'কোডটি সঠিক নয়।'),
        );
      }
      _setLoading(false);
      return false;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Send password reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    _setLoading(true);
    _setError(null);
    try {
      await _dataSource.sendPasswordResetEmail(email: email);
      _setLoading(false);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      _setError(
        localizedOrNull(e.message) ??
            pickText(
              'Password reset request failed.',
              'পাসওয়ার্ড রিসেটের অনুরোধ পাঠানো যায়নি।',
            ),
      );
      _setLoading(false);
      return false;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Logout and wipe session caches & stale OTP verification state
  Future<void> logout() async {
    final prevUid = user?.uid;
    await _dataSource.signOut();
    _user = null;
    _verificationId = null;
    _globalVerificationId = null;
    _errorMessage = null;
    LocalCacheService.instance.remove(AppConstants.userModeStorageKey);
    if (prevUid != null && prevUid.isNotEmpty) {
      LocalCacheService.instance.remove(
        '${AppConstants.userModeStorageKey}_$prevUid',
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('${AppConstants.userModeStorageKey}_$prevUid');
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConstants.userModeStorageKey);
    } catch (_) {}
    NotificationCenterController.instance.clearSession();
    ProfileController.shared.clearSession();
    notifyListeners();
  }
}
