import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language_service.dart';

/// Device-local app access lock. Credentials stay inside the operating system;
/// SKAVIA stores only whether the feature is enabled and its idle timeout.
class AppLockService extends ChangeNotifier {
  AppLockService._();

  static final AppLockService instance = AppLockService._();

  static const _enabledKey = 'app_lock_enabled_v1';
  static const _timeoutKey = 'app_lock_timeout_minutes_v1';
  static const allowedTimeouts = <int>[0, 1, 5, 15];

  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _initialized = false;
  bool _enabled = false;
  bool _locked = false;
  bool _authenticating = false;
  int _timeoutMinutes = 0;

  bool get isInitialized => _initialized;
  bool get isEnabled => _enabled;
  bool get isLocked => _locked;
  bool get isAuthenticating => _authenticating;
  int get timeoutMinutes => _timeoutMinutes;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      _enabled = preferences.getBool(_enabledKey) ?? false;
      final savedTimeout = preferences.getInt(_timeoutKey) ?? 0;
      _timeoutMinutes = allowedTimeouts.contains(savedTimeout)
          ? savedTimeout
          : 0;
      _locked = _enabled;
    } catch (error) {
      // Keep the app usable if the preferences plugin is unavailable. The
      // feature is device-local and remains opt-in until the setting is saved.
      _enabled = false;
      _locked = false;
      debugPrint(
        '[AppLockService] Could not load app-lock preferences: $error',
      );
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<bool> enable() async {
    await initialize();
    if (_enabled) return true;

    final authenticated = await _authenticate(
      AppLanguageService.isBengali
          ? 'SKAVIA অ্যাপ লক চালু করতে ডিভাইস যাচাইকরণ নিশ্চিত করুন।'
          : 'Confirm your device authentication to enable SKAVIA App Lock.',
    );
    if (!authenticated) return false;

    try {
      final preferences = await SharedPreferences.getInstance();
      final timeoutSaved = await preferences.setInt(
        _timeoutKey,
        _timeoutMinutes,
      );
      if (!timeoutSaved) return false;
      final enabledSaved = await preferences.setBool(_enabledKey, true);
      if (!enabledSaved) return false;
      _enabled = true;
      _locked = false;
      notifyListeners();
      return true;
    } catch (error) {
      debugPrint('[AppLockService] Could not save app-lock preference: $error');
      return false;
    }
  }

  Future<bool> disable() async {
    await initialize();
    if (!_enabled) return true;

    final authenticated = await _authenticate(
      AppLanguageService.isBengali
          ? 'SKAVIA অ্যাপ লক বন্ধ করতে ডিভাইস যাচাই করুন।'
          : 'Authenticate to turn off SKAVIA App Lock.',
    );
    if (!authenticated) return false;

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(_enabledKey, false);
      if (!saved) return false;
      _enabled = false;
      _locked = false;
      notifyListeners();
      return true;
    } catch (error) {
      debugPrint('[AppLockService] Could not save app-lock preference: $error');
      return false;
    }
  }

  Future<bool> setTimeoutMinutes(int minutes) async {
    if (!allowedTimeouts.contains(minutes)) return false;

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setInt(_timeoutKey, minutes);
      if (!saved) return false;
      _timeoutMinutes = minutes;
      notifyListeners();
      return true;
    } catch (error) {
      debugPrint('[AppLockService] Could not save lock timeout: $error');
      return false;
    }
  }

  void lock() {
    if (!_enabled || _locked) return;
    _locked = true;
    notifyListeners();
  }

  Future<bool> unlock() async {
    await initialize();
    if (!_enabled || !_locked) return true;

    final authenticated = await _authenticate(
      AppLanguageService.isBengali
          ? 'বায়োমেট্রিক বা ডিভাইসের স্ক্রিন লক দিয়ে SKAVIA আনলক করুন।'
          : 'Unlock SKAVIA with your biometrics or device screen lock.',
    );
    if (authenticated) {
      _locked = false;
      notifyListeners();
    }
    return authenticated;
  }

  Future<bool> _authenticate(String reason) async {
    if (_authenticating) return false;
    _authenticating = true;
    notifyListeners();
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (error) {
      debugPrint(
        '[AppLockService] Device authentication was unavailable: $error',
      );
      return false;
    } finally {
      _authenticating = false;
      notifyListeners();
    }
  }
}
