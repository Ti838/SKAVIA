import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/network_connectivity_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../models/user_session_model.dart';

/// Handles device ID persistence, session registration, listing, and revocation.
class ProfileSessionDataSource {
  final SupabaseClient? supabase;

  ProfileSessionDataSource({this.supabase});

  static const String _sessionsCachePrefix = 'user_sessions_cache_';
  static const String _deviceIdStorageKey = 'skavia_device_id';

  /// `userId|rowId` of the session this device signed in with.
  static const String _ownSessionStorageKey = 'skavia_own_session';

  Future<String> getOrCreateDeviceId() async {
    final storage = SecureStorageService();
    final existing = await storage.read(key: _deviceIdStorageKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = UuidUtil.generateUuidV4();
    await storage.write(key: _deviceIdStorageKey, value: created);
    return created;
  }

  Future<UserSessionModel> _buildCurrentDeviceSession(
    String userId,
    String deviceId,
  ) async {
    String version = '1.0.0+1';
    try {
      final info = await PackageInfo.fromPlatform();
      version = '${info.version}+${info.buildNumber}';
    } catch (_) {}

    final os = kIsWeb ? 'web' : Platform.operatingSystem;
    final devName = kIsWeb
        ? 'SKAVIA Web Browser'
        : 'SKAVIA ${os[0].toUpperCase()}${os.substring(1)} Device';

    return UserSessionModel(
      id: UuidUtil.generateUuidV4(),
      userId: userId,
      deviceId: deviceId,
      deviceName: devName,
      deviceOs: os,
      appVersion: version,
      lastActiveAt: DateTime.now(),
      isRevoked: false,
      isCurrentDevice: true,
    );
  }

  Future<UserSessionModel> registerCurrentSession(String userId) async {
    final deviceId = await getOrCreateDeviceId();
    final current = await _buildCurrentDeviceSession(userId, deviceId);

    try {
      final client = supabase;
      if (client != null &&
          NetworkConnectivityService.instance.currentState !=
              NetworkQualityState.offline) {
        final existing = await client
            .from(DatabaseTables.userSessions)
            .select()
            .eq('user_id', userId)
            .eq('device_id', deviceId)
            // A signed-out session stays signed out; a new sign-in gets a new one.
            .eq('is_revoked', false)
            .order('last_active_at', ascending: false)
            .limit(1)
            .maybeSingle();

        if (existing != null) {
          await client
              .from(DatabaseTables.userSessions)
              .update({
                'device_name': current.deviceName,
                'device_os': current.deviceOs,
                'app_version': current.appVersion,
                'last_active_at': DateTime.now().toIso8601String(),
              })
              .eq('id', existing['id'].toString());
          await _rememberOwnSession(userId, existing['id'].toString());
          return UserSessionModel.fromJson(
            Map<String, dynamic>.from(existing),
            currentDeviceId: deviceId,
          ).copyWith(lastActiveAt: DateTime.now(), isRevoked: false);
        } else {
          final inserted = await client
              .from(DatabaseTables.userSessions)
              .insert(current.toJson())
              .select()
              .maybeSingle();
          if (inserted != null) {
            await _rememberOwnSession(userId, inserted['id'].toString());
            return UserSessionModel.fromJson(
              Map<String, dynamic>.from(inserted),
              currentDeviceId: deviceId,
            );
          }
        }
      }
    } catch (_) {}

    return current;
  }

  Future<void> _rememberOwnSession(String userId, String rowId) =>
      SecureStorageService().write(
        key: _ownSessionStorageKey,
        value: '$userId|$rowId',
      );

  /// True when this device was signed out from another one. Anything uncertain,
  /// such as no connection, counts as still signed in.
  Future<bool> isSignedOutRemotely(String userId) async {
    final client = supabase;
    if (client == null || userId.isEmpty || userId == 'guest') return false;
    try {
      final saved = await SecureStorageService().read(
        key: _ownSessionStorageKey,
      );
      if (saved == null || !saved.startsWith('$userId|')) {
        await registerCurrentSession(userId);
        return false;
      }
      final row = await client
          .from(DatabaseTables.userSessions)
          .select('is_revoked')
          .eq('id', saved.substring(userId.length + 1))
          .maybeSingle();
      if (row == null) {
        await registerCurrentSession(userId);
        return false;
      }
      if (row['is_revoked'] != true) return false;
      await SecureStorageService().delete(key: _ownSessionStorageKey);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<UserSessionModel>> getUserSessions(String userId) async {
    if (userId.isEmpty || userId == 'guest') {
      return const [];
    }
    final deviceId = await getOrCreateDeviceId();
    final cacheKey = '$_sessionsCachePrefix$userId';

    try {
      final client = supabase;
      if (client != null &&
          NetworkConnectivityService.instance.currentState !=
              NetworkQualityState.offline) {
        final rows = await client
            .from(DatabaseTables.userSessions)
            .select()
            .eq('user_id', userId)
            .eq('is_revoked', false)
            .order('last_active_at', ascending: false);

        final sessions = (rows as List)
            .whereType<Map>()
            .map(
              (r) => UserSessionModel.fromJson(
                Map<String, dynamic>.from(r),
                currentDeviceId: deviceId,
              ),
            )
            .toList();

        if (!sessions.any((s) => s.deviceId == deviceId)) {
          final registered = await registerCurrentSession(userId);
          sessions.insert(0, registered);
        }

        LocalCacheService.instance.put(
          cacheKey,
          sessions.map((s) => s.toJson()).toList(),
          ttl: const Duration(days: 7),
        );
        return sessions;
      }
    } catch (_) {}

    final cached = LocalCacheService.instance.get(cacheKey);
    if (cached is List && cached.isNotEmpty) {
      return cached
          .whereType<Map>()
          .map(
            (r) => UserSessionModel.fromJson(
              Map<String, dynamic>.from(r),
              currentDeviceId: deviceId,
            ),
          )
          .toList();
    }

    return const [];
  }

  Future<bool> revokeSession(String rowId, String userId) async {
    final client = supabase;
    if (client == null) return false;
    try {
      final row = await client
          .from(DatabaseTables.userSessions)
          .select('session_id')
          .eq('id', rowId)
          .eq('user_id', userId)
          .maybeSingle();
      return await _signOut(client, row?['session_id']);
    } catch (_) {
      return false;
    }
  }

  Future<bool> revokeOtherSessions(
    String userId,
    String currentDeviceId,
  ) async {
    final client = supabase;
    if (client == null) return false;
    try {
      final rows = await client
          .from(DatabaseTables.userSessions)
          .select('session_id')
          .eq('user_id', userId)
          .eq('is_revoked', false)
          .neq('device_id', currentDeviceId);
      final results = await Future.wait([
        for (final row in rows) _signOut(client, row['session_id']),
      ]);
      return results.every((done) => done);
    } catch (_) {
      return false;
    }
  }

  /// The server function looks sessions up by `session_id`, not by row id, and
  /// answers false when it signed nothing out.
  Future<bool> _signOut(SupabaseClient client, Object? sessionId) async {
    if (sessionId == null) return false;
    return await client.rpc(
          'revoke_own_session',
          params: {'p_session_id': sessionId.toString()},
        ) ==
        true;
  }
}
