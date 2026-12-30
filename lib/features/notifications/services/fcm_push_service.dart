import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../app/app.dart';
import '../../../app/router/app_routes.dart';
import '../data/notification_link.dart';
import '../presentation/controllers/notification_center_controller.dart';
import '../../../core/constants/database_tables.dart';
import '../../../core/utils/supabase_guard.dart';
import '../../../core/services/notification_service.dart';

@pragma('vm:entry-point')
Future<void> skaviaFcmBackgroundHandler(RemoteMessage message) async {
  debugPrint('[FcmPushService Background]: ${message.messageId}');
}

/// Manages Firebase Cloud Messaging (FCM) token synchronization into
/// `public.fcm_tokens` and foreground/tap notification dispatch.
class FcmPushService {
  FcmPushService._internal();
  static final FcmPushService instance = FcmPushService._internal();

  bool _initialized = false;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  String? _activeUserId;
  String? _pendingRoute;

  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  String get _platformName {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'unknown';
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) return;
    try {
      FirebaseMessaging.onBackgroundMessage(skaviaFcmBackgroundHandler);
      final messaging = FirebaseMessaging.instance;

      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        final notif = message.notification;
        final title =
            notif?.title ??
            message.data['title']?.toString() ??
            'SKAVIA Update';
        final body = notif?.body ?? message.data['body']?.toString() ?? '';
        if (body.isEmpty && title.isEmpty) return;
        final typeStr = (message.data['type'] ?? message.data['category'] ?? '')
            .toString()
            .toLowerCase();
        final soundType = notificationSoundFor(typeStr);
        unawaited(NotificationCenterController.instance.syncFromBackend());
        unawaited(
          NotificationService.instance.showNotification(
            id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
            title: title,
            body: body,
            isUrgent: soundType == NotificationSoundType.urgent,
            soundType: soundType,
            payload: _resolveTargetRoute(message),
          ),
        );
      });

      _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleMessageTap,
      );

      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        _handleMessageTap(initialMsg);
      }

      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        final uid = _activeUserId;
        if (uid != null && uid.isNotEmpty) {
          unawaited(_upsertToken(uid, newToken));
        }
      });
    } catch (e) {
      debugPrint('[FcmPushService initialize notice]: $e');
    }
  }

  String _resolveTargetRoute(RemoteMessage message) {
    final typeStr = (message.data['type'] ?? message.data['category'] ?? '')
        .toString()
        .toLowerCase();
    final route = NotificationLink.routeFor(
      typeStr,
      message.data['action_route']?.toString(),
    );
    if (route != null) return route;
    if (typeStr.contains('chat') || typeStr.contains('message')) {
      return AppRoutes.chatList;
    }
    // `booking_update` is a booking, not an app update.
    if (typeStr.contains('app_update') || typeStr.contains('release')) {
      return AppRoutes.appUpdate;
    }
    return AppRoutes.notificationCenter;
  }

  void _handleMessageTap(RemoteMessage message) {
    final route = _resolveTargetRoute(message);
    final nav = SkaviaApp.rootNavigatorKey.currentState;
    if (nav == null) {
      _pendingRoute = route;
      return;
    }
    nav.pushNamed(route);
  }

  Future<void> syncUserToken(String userId) async {
    if (userId.trim().isEmpty) return;
    _activeUserId = userId;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
      final token = await messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await _upsertToken(userId, token.trim());
      }
    } catch (e) {
      debugPrint('[FcmPushService syncUserToken notice]: $e');
    }
  }

  Future<void> _upsertToken(String userId, String token) async {
    final client = tryGetSupabaseClient();
    if (client == null || userId.isEmpty || token.isEmpty) return;
    try {
      await client.rpc(
        'register_fcm_token',
        params: {'p_token': token, 'p_platform': _platformName},
      );
    } catch (e) {
      try {
        await client.from(DatabaseTables.fcmTokens).upsert({
          'user_id': userId,
          'device_token': token,
          'platform': _platformName,
          'is_active': true,
          'last_used_at': DateTime.now().toIso8601String(),
        }, onConflict: 'device_token');
      } catch (fallbackErr) {
        debugPrint('[FcmPushService _upsertToken notice]: $e / $fallbackErr');
      }
    }
  }

  /// Stops push for the account that is leaving. Call it before signing out:
  /// afterwards the server refuses the update.
  Future<void> deactivateCurrentSession() async {
    final uid = _activeUserId;
    _activeUserId = null;
    if (uid == null || uid.isEmpty) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      final client = tryGetSupabaseClient();
      if (client != null && token != null && token.isNotEmpty) {
        try {
          await client
              .from(DatabaseTables.fcmTokens)
              .update({'is_active': false})
              .eq('user_id', uid)
              .eq('device_token', token);
        } catch (e) {
          debugPrint('[FcmPushService deactivate notice]: $e');
        }
      }
      // Retires the token itself, so the old account cannot reach this phone
      // even when the server could not be told.
      await messaging.deleteToken();
    } catch (e) {
      debugPrint('[FcmPushService deactivate notice]: $e');
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _onMessageSub?.cancel();
    _onOpenedSub?.cancel();
  }
}
