import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../network/network_connectivity_service.dart';
import '../utils/supabase_guard.dart';

/// User online/offline presence states, intentionally separate from
/// Worker professional job availability (`is_available`).
enum UserPresenceStatus {
  online,
  away,
  busy,
  doNotDisturb,
  offline;

  String get wireValue {
    switch (this) {
      case UserPresenceStatus.online:
        return 'online';
      case UserPresenceStatus.away:
        return 'away';
      case UserPresenceStatus.busy:
        return 'busy';
      case UserPresenceStatus.doNotDisturb:
        return 'do_not_disturb';
      case UserPresenceStatus.offline:
        return 'offline';
    }
  }

  static UserPresenceStatus fromWire(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'online':
        return UserPresenceStatus.online;
      case 'away':
        return UserPresenceStatus.away;
      case 'busy':
        return UserPresenceStatus.busy;
      case 'do_not_disturb':
        return UserPresenceStatus.doNotDisturb;
      case 'offline':
      default:
        return UserPresenceStatus.offline;
    }
  }

  String label({bool isBengali = false}) {
    switch (this) {
      case UserPresenceStatus.online:
        return isBengali ? 'অনলাইন' : 'Online';
      case UserPresenceStatus.away:
        return isBengali ? 'অনুপস্থিত' : 'Away';
      case UserPresenceStatus.busy:
        return isBengali ? 'ব্যস্ত' : 'Busy';
      case UserPresenceStatus.doNotDisturb:
        return isBengali ? 'বিরক্ত করবেন না' : 'Do Not Disturb';
      case UserPresenceStatus.offline:
        return isBengali ? 'অফলাইন' : 'Offline';
    }
  }
}

class UserPresenceSnapshot {
  final String userId;
  final UserPresenceStatus status;
  final DateTime? lastSeenAt;
  final bool showOnlineStatus;
  final bool showLastSeen;

  const UserPresenceSnapshot({
    required this.userId,
    required this.status,
    this.lastSeenAt,
    this.showOnlineStatus = true,
    this.showLastSeen = true,
  });

  static const Duration staleThreshold = Duration(seconds: 90);

  /// Evaluates true effective status, preventing stale online indicators
  /// when heartbeats expire (> 90s) or privacy hides online status.
  UserPresenceStatus effectiveStatus({DateTime? now}) {
    if (!showOnlineStatus) return UserPresenceStatus.offline;
    if (status == UserPresenceStatus.offline) return UserPresenceStatus.offline;
    if (lastSeenAt != null) {
      final ref = now ?? DateTime.now().toUtc();
      if (ref.difference(lastSeenAt!.toUtc()) > staleThreshold) {
        return UserPresenceStatus.offline;
      }
    }
    return status;
  }

  String formattedLastSeen({bool isBengali = false, DateTime? now}) {
    final eff = effectiveStatus(now: now);
    if (eff != UserPresenceStatus.offline) {
      return eff.label(isBengali: isBengali);
    }
    if (!showLastSeen || lastSeenAt == null) {
      return isBengali ? 'অফলাইন' : 'Offline';
    }
    final diff = (now ?? DateTime.now().toUtc()).difference(
      lastSeenAt!.toUtc(),
    );
    if (diff.inMinutes < 1) {
      return isBengali ? 'এইমাত্র সক্রিয় ছিলেন' : 'Last seen just now';
    }
    if (diff.inMinutes < 60) {
      return isBengali
          ? '${diff.inMinutes} মিনিট আগে সক্রিয়'
          : 'Last seen ${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return isBengali
          ? '${diff.inHours} ঘণ্টা আগে সক্রিয়'
          : 'Last seen ${diff.inHours}h ago';
    }
    return isBengali
        ? '${diff.inDays} দিন আগে সক্রিয়'
        : 'Last seen ${diff.inDays}d ago';
  }
}

/// Real-time multi-device presence, heartbeat & Supabase Realtime watcher
/// for Customer, Worker, Business, and Team Leader sessions.
class PresenceService {
  PresenceService._internal();
  static final PresenceService instance = PresenceService._internal();

  static const String _prefShowOnline = 'skavia_presence_show_online';
  static const String _prefShowLastSeen = 'skavia_presence_show_last_seen';
  static const String _prefDeviceId = 'skavia_presence_device_id';

  final ValueNotifier<UserPresenceStatus> ownStatusNotifier =
      ValueNotifier<UserPresenceStatus>(UserPresenceStatus.offline);

  bool _showOnlineStatus = true;
  bool _showLastSeen = true;
  String _deviceId = 'default';
  Timer? _heartbeatTimer;
  Timer? _recheckTimer;
  final Map<String, UserPresenceSnapshot> _cache = {};
  final Map<String, StreamController<UserPresenceSnapshot?>> _controllers = {};
  final Map<String, RealtimeChannel> _channels = {};
  final Map<String, int> _refCounts = {};

  bool get showOnlineStatus => _showOnlineStatus;
  bool get showLastSeen => _showLastSeen;
  String get deviceId => _deviceId;
  UserPresenceSnapshot? getCachedPresence(String userId) =>
      _cache[userId.trim()];
  int activeWatcherCount(String userId) => _refCounts[userId.trim()] ?? 0;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _showOnlineStatus = prefs.getBool(_prefShowOnline) ?? true;
      _showLastSeen = prefs.getBool(_prefShowLastSeen) ?? true;
      final savedId = prefs.getString(_prefDeviceId);
      if (savedId != null && savedId.isNotEmpty) {
        _deviceId = savedId;
      } else {
        final rand = Random().nextInt(1 << 30).toRadixString(36);
        _deviceId = 'dev_${DateTime.now().millisecondsSinceEpoch}_$rand';
        await prefs.setString(_prefDeviceId, _deviceId);
      }
    } catch (_) {}
  }

  Future<void> setPrivacyPreferences({
    bool? showOnlineStatus,
    bool? showLastSeen,
  }) async {
    if (showOnlineStatus != null) _showOnlineStatus = showOnlineStatus;
    if (showLastSeen != null) _showLastSeen = showLastSeen;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefShowOnline, _showOnlineStatus);
      await prefs.setBool(_prefShowLastSeen, _showLastSeen);
    } catch (_) {}
    await updateOwnPresence(ownStatusNotifier.value);
  }

  void startHeartbeat() {
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      uid = null;
    }
    if (uid == null || uid.isEmpty) return;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 35), (_) {
      if (ownStatusNotifier.value != UserPresenceStatus.offline &&
          NetworkConnectivityService.instance.currentState !=
              NetworkQualityState.offline) {
        unawaited(updateOwnPresence(ownStatusNotifier.value));
      }
    });
  }

  void stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  Future<void> updateOwnPresence(UserPresenceStatus status) async {
    ownStatusNotifier.value = status;
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      uid = null;
    }
    final client = tryGetSupabaseClient();
    if (uid == null || uid.isEmpty || client == null) return;
    if (NetworkConnectivityService.instance.currentState ==
        NetworkQualityState.offline) {
      return;
    }

    try {
      await client.rpc(
        'upsert_user_presence',
        params: {
          'p_status': status.wireValue,
          'p_show_online_status': _showOnlineStatus,
          'p_show_last_seen': _showLastSeen,
          'p_device_id': _deviceId,
        },
      );
    } catch (e) {
      debugPrint('[PresenceService] updateOwnPresence notice: $e');
    }
  }

  Future<void> clearOnLogout() async {
    stopHeartbeat();
    await updateOwnPresence(UserPresenceStatus.offline);
    ownStatusNotifier.value = UserPresenceStatus.offline;
    await disposeAllWatchers();
  }

  Future<void> disposeAllWatchers() async {
    for (final ch in _channels.values) {
      try {
        await ch.unsubscribe();
      } catch (_) {}
    }
    _channels.clear();
    _refCounts.clear();
    _recheckTimer?.cancel();
    _recheckTimer = null;
    for (final ctrl in _controllers.values) {
      await ctrl.close();
    }
    _controllers.clear();
  }

  Future<UserPresenceSnapshot?> fetchUserPresence(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty) return null;
    final client = tryGetSupabaseClient();
    if (client == null) return _cache[trimmed];

    try {
      final res = await client.rpc(
        'get_user_presence',
        params: {
          'p_user_ids': [trimmed],
        },
      );
      if (res is List && res.isNotEmpty) {
        final row = Map<String, dynamic>.from(res.first as Map);
        final rawStatus = row['effective_status']?.toString();
        final snap = UserPresenceSnapshot(
          userId: trimmed,
          status: rawStatus == 'hidden'
              ? UserPresenceStatus.offline
              : UserPresenceStatus.fromWire(rawStatus),
          lastSeenAt: row['last_seen_at'] != null
              ? DateTime.tryParse(row['last_seen_at'].toString())
              : null,
          showOnlineStatus: row['show_online_status'] as bool? ?? true,
          showLastSeen: row['show_last_seen'] as bool? ?? true,
        );
        _cache[trimmed] = snap;
        _controllers[trimmed]?.add(snap);
        return snap;
      }
    } catch (e) {
      debugPrint('[PresenceService] fetchUserPresence notice: $e');
    }
    return _cache[trimmed];
  }

  /// Subscribes to live presence updates for [userId] with reference counting
  /// to prevent duplicate Realtime channels.
  Stream<UserPresenceSnapshot?> watchUserPresence(String userId) {
    final trimmed = userId.trim();
    _refCounts[trimmed] = (_refCounts[trimmed] ?? 0) + 1;
    final ctrl = _controllers.putIfAbsent(
      trimmed,
      () => StreamController<UserPresenceSnapshot?>.broadcast(),
    );

    if (trimmed.isNotEmpty && _cache.containsKey(trimmed)) {
      Future.microtask(() {
        if (!ctrl.isClosed) ctrl.add(_cache[trimmed]);
      });
    }

    if (trimmed.isNotEmpty && !_channels.containsKey(trimmed)) {
      unawaited(fetchUserPresence(trimmed));
      final client = tryGetSupabaseClient();
      if (client != null) {
        try {
          final ch = client
              .channel('presence:$trimmed')
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'user_presence',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'user_id',
                  value: trimmed,
                ),
                callback: (_) => unawaited(fetchUserPresence(trimmed)),
              )
              .subscribe();
          _channels[trimmed] = ch;
        } catch (e) {
          debugPrint('[PresenceService] Realtime subscribe notice: $e');
        }
      }
    }
    _recheckTimer ??= Timer.periodic(recheckInterval, (_) => _recheck());
    return ctrl.stream;
  }

  /// A closed app or a lost connection announces nothing, so without this the
  /// other person would keep looking online.
  static const Duration recheckInterval = Duration(seconds: 45);

  void _recheck() {
    if (_refCounts.isEmpty) {
      _recheckTimer?.cancel();
      _recheckTimer = null;
      return;
    }
    for (final userId in _refCounts.keys.toList()) {
      if (userId.isNotEmpty) unawaited(fetchUserPresence(userId));
    }
  }

  void unwatchUserPresence(String userId) {
    final trimmed = userId.trim();
    final count = (_refCounts[trimmed] ?? 0) - 1;
    if (count > 0) {
      _refCounts[trimmed] = count;
      return;
    }
    _refCounts.remove(trimmed);
    if (_refCounts.isEmpty) {
      _recheckTimer?.cancel();
      _recheckTimer = null;
    }
    final ch = _channels.remove(trimmed);
    if (ch != null) {
      unawaited(ch.unsubscribe());
    }
    final ctrl = _controllers.remove(trimmed);
    if (ctrl != null && !ctrl.isClosed) {
      unawaited(ctrl.close());
    }
  }
}
