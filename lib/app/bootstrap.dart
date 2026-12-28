import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/app_typography.dart';
import '../core/constants/app_constants.dart';
import '../core/network/network_connectivity_service.dart';
import '../core/network/offline_sync_queue_manager.dart';
import '../core/network/offline_sync_replay_handler.dart';
import '../core/services/app_language_service.dart';
import '../core/services/app_theme_service.dart';
import '../features/notifications/services/fcm_push_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/presence_service.dart';
import '../core/services/session_lifecycle_service.dart';
import '../core/services/sound_haptic_preferences.dart';
import '../core/storage/local_cache_service.dart';
import '../core/storage/remote_storage_datasource.dart';
import '../core/storage/secure_storage_service.dart';
import '../features/app_update/providers/app_update_provider.dart';
import '../features/authentication/data/datasources/auth_remote_datasource.dart';
import '../features/notifications/presentation/controllers/notification_center_controller.dart';
import '../firebase_options.dart';
import 'app.dart';
import 'config/app_config.dart';
import 'router/app_routes.dart';

/// Centralized async bootstrapper for SKAVIA.
/// Runs independent storage, preference, Firebase Core, and Supabase initializers
/// concurrently to minimize cold-start time, then wires auth-scoped notifications
/// and offline sync replay.
abstract class AppBootstrap {
  static void _handleNotificationPayload(String? payload) {
    final target = payload?.trim();
    if (target == null || target.isEmpty) return;
    final nav = SkaviaApp.rootNavigatorKey.currentState;
    if (nav == null) return;
    if (target.startsWith('/')) {
      nav.pushNamed(target);
      return;
    }
    if (target.contains('chat')) {
      nav.pushNamed(AppRoutes.chatList);
    } else if (target.contains('update') || target.contains('release')) {
      nav.pushNamed(AppRoutes.appUpdate);
    } else {
      nav.pushNamed(AppRoutes.notificationCenter);
    }
  }

  static Future<void> _guard(String label, Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      debugPrint('[$label] Notice: $e');
    }
  }

  static Future<void> init() async {
    WidgetsFlutterBinding.ensureInitialized();

    // The typefaces ship with the app, so text looks right without internet.
    GoogleFonts.config.allowRuntimeFetching = false;
    LicenseRegistry.addLicense(() async* {
      for (final family in const [
        'Inter',
        'PlusJakartaSans',
        'NotoSansBengali',
      ]) {
        yield LicenseEntryWithLineBreaks([
          family,
        ], await rootBundle.loadString('assets/google_fonts/OFL-$family.txt'));
      }
    });

    // 1. Hydrate local preferences and initialize Firebase before Supabase.
    // Firebase owns the durable user session and also supplies the JWT bridge
    // token used by Supabase RLS. Starting both SDKs concurrently can let the
    // first Supabase requests run before Firebase has restored that session.
    await Future.wait([
      _guard('Fonts', AppTypography.preload),
      _guard('LocalCache Init', LocalCacheService.instance.init),
      _guard('SecureStorage Init', () => SecureStorageService().init()),
      _guard('Theme Init', AppThemeService.init),
      _guard('Language Init', AppLanguageService.init),
      _guard('SoundPrefs Init', SoundHapticPreferences.instance.init),
      _guard('Presence Init', PresenceService.instance.init),
      _guard(
        'Firebase Init',
        () => Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        ),
      ),
    ]);

    // `currentUser` may be null for the first frame while Firebase restores a
    // saved device session. Wait for the initial auth snapshot before choosing
    // the first route or constructing the Supabase JWT bridge.
    try {
      final firebaseAuth = FirebaseAuth.instance;
      await firebaseAuth.authStateChanges().first.timeout(
        const Duration(seconds: 8),
        onTimeout: () => firebaseAuth.currentUser,
      );
      if (firebaseAuth.currentUser == null) {
        try {
          await firebaseAuth
              .authStateChanges()
              .firstWhere((u) => u != null)
              .timeout(const Duration(milliseconds: 1200));
        } catch (_) {}
      }
      if (firebaseAuth.currentUser == null) {
        await AuthRemoteDataSource().restoreDesktopSessionIfAvailable().timeout(
          const Duration(seconds: 8),
        );
      }
    } catch (e) {
      debugPrint('[Firebase Session Restore] Notice: $e');
    }

    await _guard(
      'Supabase Init',
      () => Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
        accessToken: AppConfig.enableFirebaseSupabaseJwtBridge
            ? () async {
                try {
                  return await SessionLifecycleService.instance
                      .getValidAccessToken();
                } catch (_) {
                  return null;
                }
              }
            : null,
      ),
    );

    // Firebase custom claims grant the authenticated Postgres role. Restore
    // them before the first screens issue RLS-protected queries; otherwise the
    // cold-start feed can fail even though the user is already signed in.
    try {
      final restoredUser = FirebaseAuth.instance.currentUser;
      SessionLifecycleService.instance.startListening();
      if (restoredUser != null) {
        await AuthRemoteDataSource().ensureSessionClaimsReady().timeout(
          const Duration(seconds: 8),
        );
      }
    } catch (e) {
      debugPrint('[Firebase Claim Bootstrap] Notice: $e');
    }

    // 2. Initialize Notification Channels, FCM Push & Auth-Scoped Inbox (audio player deferred lazily)
    await _guard('NotificationService Init', () async {
      await Future.wait([
        NotificationService.instance.initialize(),
        FcmPushService.instance.initialize(),
      ]);
      NotificationService.instance.onNotificationTapped.listen(
        _handleNotificationPayload,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final launchPayload = NotificationService.instance
            .consumeInitialLaunchPayload();
        if (launchPayload != null && launchPayload.isNotEmpty) {
          _handleNotificationPayload(launchPayload);
          return;
        }
        final fcmRoute = FcmPushService.instance.consumePendingRoute();
        if (fcmRoute != null && fcmRoute.isNotEmpty) {
          _handleNotificationPayload(fcmRoute);
        }
      });

      final currentUser = FirebaseAuth.instance.currentUser;
      bool hadAuthenticatedUser = currentUser != null;
      if (currentUser != null) {
        NotificationCenterController.instance.initialize(currentUser.uid);
        unawaited(FcmPushService.instance.syncUserToken(currentUser.uid));
      }
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) {
          hadAuthenticatedUser = true;
          NotificationCenterController.instance.initialize(user.uid);
          unawaited(FcmPushService.instance.syncUserToken(user.uid));
          unawaited(
            AppUpdateProvider.instance
                .checkForUpdates(trigger: 'session_restore')
                .then<void>((_) {}, onError: (_, _) {}),
          );
        } else {
          unawaited(
            Future<void>.delayed(const Duration(milliseconds: 1200), () {
              if (FirebaseAuth.instance.currentUser != null) return;
              unawaited(FcmPushService.instance.deactivateCurrentSession());
              RemoteStorageDataSource.clearSignedUrlCache();
              NotificationCenterController.instance.clearSession();
              LocalCacheService.instance.remove(
                AppConstants.userModeStorageKey,
              );
              if (hadAuthenticatedUser) {
                hadAuthenticatedUser = false;
                SkaviaApp.rootNavigatorKey.currentState
                    ?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
              }
            }),
          );
        }
      });
    });

    // 3. Initialize Network Monitoring & Offline Sync Engine with Live Replay
    try {
      NetworkConnectivityService.instance.startMonitoring();
      NetworkConnectivityService.instance.stateStream.listen((netState) {
        if (netState == NetworkQualityState.online &&
            FirebaseAuth.instance.currentUser != null) {
          unawaited(AuthRemoteDataSource().ensureSessionClaimsReady());
        }
      });
      OfflineSyncQueueManager.instance.registerBackendHandler(
        OfflineSyncReplayHandler.replay,
      );
      OfflineSyncQueueManager.instance.initialize();
    } catch (e) {
      debugPrint('[Offline Sync Init] Error: $e');
    }
  }
}
