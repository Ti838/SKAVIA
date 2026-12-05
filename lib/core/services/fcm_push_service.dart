import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../app/app.dart';
import '../../app/router/app_routes.dart';
import '../constants/database_tables.dart';
import '../utils/supabase_guard.dart';
import 'notification_service.dart';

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

  String get _platformName {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'unknown';
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      FirebaseMessaging.onBackgroundMessage(skaviaFcmBackgroundHandler);
      final messaging = FirebaseMessaging.instance;

      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        final notif = message.notification;
        final title =
            notif?.title ?? message.data['title']?.toString() ?? 'SKAVIA Update';
        final body = notif?.body ?? message.data['body']?.toString() ?? '';
        if (body.isEmpty && title.isEmpty) return;
        final typeStr = message.data['type']?.toString() ?? '';
        final soundType = typeStr == 'chat_message'
            ? NotificationSoundType.message
            : NotificationSoundType.general;
        unawaited(
          NotificationService.instance.showNotification(
            id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
            title: title,
            body: body,
            soundType: soundType,
            payload: message.data['action_route']?.toString(),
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

  void _handleMessageTap(RemoteMessage message) {
    final route = message.data['action_route']?.toString();
    if (route != null && route.isNotEmpty) {
      SkaviaApp.rootNavigatorKey.currentState?.pushNamed(route);
      return;
    }
    final typeStr = message.data['type']?.toString();
    if (typeStr == 'chat_message') {
      SkaviaApp.rootNavigatorKey.currentState?.pushNamed(AppRoutes.chatList);
    }
  }

  Future<void> syncUserToken(String userId) async {
    if (userId.trim().isEmpty) return;
    _activeUserId = userId;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        await messaging.requestPermission();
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
      await client.from(DatabaseTables.fcmTokens).upsert({
        'user_id': userId,
        'device_token': token,
        'platform': _platformName,
        'is_active': true,
        'last_used_at': DateTime.now().toIso8601String(),
      }, onConflict: 'device_token');
    } catch (e) {
      debugPrint('[FcmPushService _upsertToken notice]: $e');
    }
  }

  Future<void> deactivateCurrentSession() async {
    final uid = _activeUserId;
    _activeUserId = null;
    if (uid == null || uid.isEmpty) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      final client = tryGetSupabaseClient();
      if (client != null && token != null && token.isNotEmpty) {
        await client
            .from(DatabaseTables.fcmTokens)
            .update({'is_active': false})
            .eq('user_id', uid)
            .eq('device_token', token);
      }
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
