import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/core/services/presence_service.dart';
import 'package:skavia/core/services/session_lifecycle_service.dart';
import 'package:skavia/shared/widgets/presence_status_badge.dart';

void main() {
  group('PresenceService & UserPresenceSnapshot', () {
    test('wireValue and fromWire roundtrip all presence states', () {
      for (final status in UserPresenceStatus.values) {
        expect(UserPresenceStatus.fromWire(status.wireValue), equals(status));
      }
      expect(
        UserPresenceStatus.fromWire('unknown'),
        equals(UserPresenceStatus.offline),
      );
    });

    test('expires stale online heartbeat after 90 seconds', () {
      final now = DateTime.utc(2026, 12, 23, 12, 0, 0);
      final fresh = UserPresenceSnapshot(
        userId: 'u1',
        status: UserPresenceStatus.online,
        lastSeenAt: now.subtract(const Duration(seconds: 30)),
      );
      expect(
        fresh.effectiveStatus(now: now),
        equals(UserPresenceStatus.online),
      );

      final stale = UserPresenceSnapshot(
        userId: 'u1',
        status: UserPresenceStatus.online,
        lastSeenAt: now.subtract(const Duration(seconds: 120)),
      );
      expect(
        stale.effectiveStatus(now: now),
        equals(UserPresenceStatus.offline),
      );
    });

    test('respects showOnlineStatus and showLastSeen privacy preferences', () {
      final now = DateTime.utc(2026, 12, 23, 12, 0, 0);
      final hiddenBoth = UserPresenceSnapshot(
        userId: 'u2',
        status: UserPresenceStatus.online,
        lastSeenAt: now.subtract(const Duration(seconds: 10)),
        showOnlineStatus: false,
        showLastSeen: false,
      );
      expect(
        hiddenBoth.effectiveStatus(now: now),
        equals(UserPresenceStatus.offline),
      );
      expect(hiddenBoth.formattedLastSeen(now: now), equals('Offline'));

      final hiddenOnlineOnly = UserPresenceSnapshot(
        userId: 'u2b',
        status: UserPresenceStatus.online,
        lastSeenAt: now.subtract(const Duration(minutes: 5)),
        showOnlineStatus: false,
        showLastSeen: true,
      );
      expect(
        hiddenOnlineOnly.effectiveStatus(now: now),
        equals(UserPresenceStatus.offline),
      );
      expect(
        hiddenOnlineOnly.formattedLastSeen(now: now),
        equals('Last seen 5m ago'),
      );
    });

    test('formats lastSeen across minutes, hours, days, and Bengali', () {
      final now = DateTime.utc(2026, 12, 23, 12, 0, 0);
      final justNow = UserPresenceSnapshot(
        userId: 'u4',
        status: UserPresenceStatus.offline,
        lastSeenAt: now.subtract(const Duration(seconds: 20)),
      );
      expect(justNow.formattedLastSeen(now: now), equals('Last seen just now'));

      final hoursAgo = UserPresenceSnapshot(
        userId: 'u4',
        status: UserPresenceStatus.offline,
        lastSeenAt: now.subtract(const Duration(hours: 3)),
      );
      expect(hoursAgo.formattedLastSeen(now: now), equals('Last seen 3h ago'));

      final daysAgo = UserPresenceSnapshot(
        userId: 'u4',
        status: UserPresenceStatus.offline,
        lastSeenAt: now.subtract(const Duration(days: 2)),
      );
      expect(daysAgo.formattedLastSeen(now: now), equals('Last seen 2d ago'));
      expect(UserPresenceStatus.busy.label(isBengali: true), equals('ব্যস্ত'));
      expect(UserPresenceStatus.doNotDisturb.label(), equals('Do Not Disturb'));
    });

    test('reference-counted watchUserPresence tracks watchers and clearOnLogout cleans up', () async {
      PresenceService.instance.watchUserPresence('ref_user_1');
      PresenceService.instance.watchUserPresence('ref_user_1');
      expect(
        PresenceService.instance.activeWatcherCount('ref_user_1'),
        equals(2),
      );

      PresenceService.instance.unwatchUserPresence('ref_user_1');
      expect(
        PresenceService.instance.activeWatcherCount('ref_user_1'),
        equals(1),
      );

      await PresenceService.instance.clearOnLogout();
      expect(
        PresenceService.instance.activeWatcherCount('ref_user_1'),
        equals(0),
      );
      expect(
        PresenceService.instance.ownStatusNotifier.value,
        equals(UserPresenceStatus.offline),
      );
    });

    testWidgets(
      'PresenceStatusBadge renders cleanly in light and dark themes',
      (tester) async {
        final snap = UserPresenceSnapshot(
          userId: 'u3',
          status: UserPresenceStatus.online,
          lastSeenAt: DateTime.now().toUtc(),
        );
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          await tester.pumpWidget(
            MaterialApp(
              themeMode: mode,
              theme: ThemeData.light(),
              darkTheme: ThemeData.dark(),
              home: Scaffold(body: PresenceStatusBadge(snapshot: snap)),
            ),
          );
          expect(find.text('Online'), findsOneWidget);
        }
      },
    );
  });

  group('SessionLifecycleService', () {
    test('transitions cleanly to unauthenticated on markUnauthenticated and dispose is safe', () async {
      SessionLifecycleService.instance.markUnauthenticated();
      expect(
        SessionLifecycleService.instance.state,
        equals(SessionLifecycleState.unauthenticated),
      );
      final token = await SessionLifecycleService.instance
          .getValidAccessToken();
      expect(token, isNull);
      await SessionLifecycleService.instance.dispose();
    });
  });
}
