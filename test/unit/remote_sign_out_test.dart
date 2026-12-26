import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/core/storage/secure_storage_service.dart';
import 'package:skavia/features/profile/data/datasources/profile_session_datasource.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A tiny stand-in for the `user_sessions` table and `revoke_own_session`.
class _FakeSessions {
  final rows = <Map<String, dynamic>>[];
  bool online = true;

  bool _matches(Map<String, dynamic> row, Map<String, String> query) =>
      query.entries.every((entry) {
        final value = row[entry.key]?.toString();
        if (entry.value.startsWith('eq.')) {
          return value == entry.value.substring(3);
        }
        if (entry.value.startsWith('neq.')) {
          return value != entry.value.substring(4);
        }
        return true;
      });

  Future<http.Response> handle(http.Request request) async {
    if (!online) throw http.ClientException('offline');
    http.Response json(Object? body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
      request: request,
    );
    if (request.url.path.endsWith('/rpc/revoke_own_session')) {
      final id = (jsonDecode(request.body) as Map)['p_session_id'];
      final hit = rows.where((r) => r['session_id'] == id && !r['is_revoked']);
      final found = hit.isNotEmpty;
      for (final row in hit.toList()) {
        row['is_revoked'] = true;
      }
      return json(found);
    }
    final matching = rows
        .where((r) => _matches(r, request.url.queryParameters))
        .toList();
    if (request.method == 'POST') {
      final row = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      // The database gives every row its own session_id.
      row['session_id'] = 'session-of-${row['id']}';
      rows.add(row);
      final wantsObject =
          request.headers['Accept']?.contains('pgrst.object') ?? false;
      return json(wantsObject ? row : [row]);
    }
    if (request.method == 'PATCH') {
      for (final row in matching) {
        row.addAll(Map<String, dynamic>.from(jsonDecode(request.body) as Map));
      }
    }
    return json(matching);
  }
}

void main() {
  late _FakeSessions server;
  late ProfileSessionDataSource device;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SecureStorageService().init(
      prefs: await SharedPreferences.getInstance(),
    );
    await SecureStorageService().delete(key: 'skavia_own_session');
    server = _FakeSessions();
    device = ProfileSessionDataSource(
      supabase: SupabaseClient(
        'https://example.supabase.co',
        'key',
        httpClient: MockClient(server.handle),
      ),
    );
  });

  Map<String, dynamic> otherPhone(String id) => {
    'id': id,
    'session_id': 'session-of-$id',
    'user_id': 'u1',
    'device_id': 'phone-$id',
    'is_revoked': false,
    'last_active_at': '2026-12-26T10:00:00Z',
  };

  test('a signed-in device stays signed in', () async {
    await device.registerCurrentSession('u1');
    expect(server.rows, hasLength(1));
    expect(await device.isSignedOutRemotely('u1'), isFalse);
  });

  test('a device notices that it was signed out from another one', () async {
    await device.registerCurrentSession('u1');
    server.rows.single['is_revoked'] = true;
    expect(await device.isSignedOutRemotely('u1'), isTrue);
  });

  test('signing in again after that works and is not undone', () async {
    await device.registerCurrentSession('u1');
    server.rows.single['is_revoked'] = true;
    await device.isSignedOutRemotely('u1');

    await device.registerCurrentSession('u1');
    expect(await device.isSignedOutRemotely('u1'), isFalse);
    expect(server.rows.first['is_revoked'], isTrue);
    expect(await device.getUserSessions('u1'), hasLength(1));
  });

  test('having no connection never signs anyone out', () async {
    await device.registerCurrentSession('u1');
    server.rows.single['is_revoked'] = true;
    server.online = false;
    expect(await device.isSignedOutRemotely('u1'), isFalse);
  });

  test('one device can be signed out, and only that one', () async {
    server.rows.addAll([otherPhone('a'), otherPhone('b')]);
    expect(await device.revokeSession('a', 'u1'), isTrue);
    expect(server.rows.map((r) => r['is_revoked']), [true, false]);
  });

  test('signing out the others keeps this device', () async {
    await device.registerCurrentSession('u1');
    server.rows.addAll([otherPhone('a'), otherPhone('b')]);
    final here = await device.getOrCreateDeviceId();
    expect(await device.revokeOtherSessions('u1', here), isTrue);
    expect(server.rows.map((r) => r['is_revoked']), [false, true, true]);
    expect(await device.isSignedOutRemotely('u1'), isFalse);
  });

  test('it does not claim success when nothing was signed out', () async {
    expect(await device.revokeSession('missing', 'u1'), isFalse);
    server.rows.add(otherPhone('a'));
    server.online = false;
    expect(await device.revokeOtherSessions('u1', 'here'), isFalse);
  });
}
