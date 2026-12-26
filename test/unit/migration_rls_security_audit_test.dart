import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/router/route_guards.dart';
import 'package:skavia/core/network/network_connectivity_service.dart';
import 'package:skavia/core/network/offline_sync_queue_manager.dart';
import 'package:skavia/core/network/offline_sync_replay_handler.dart';
import 'package:skavia/core/storage/local_cache_service.dart';
import 'package:skavia/features/notifications/presentation/controllers/notification_center_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await LocalCacheService.instance.init(prefs: prefs);
    OfflineSyncQueueManager.instance.clearQueue();
    NetworkConnectivityService.instance.setManualState(
      NetworkQualityState.online,
    );
  });

  group('Phase 5 — Offline Sync Queue, Fail-Closed Guards & Security Audit', () {
    test('OfflineSyncQueueManager queues, processes, and enforces max-retry backoff cleanly', () async {
      final queue = OfflineSyncQueueManager.instance;
      expect(queue.pendingCount, 0);

      final queued = queue.enqueue(
        operationType: 'post_requirement',
        payload: {'title': 'Fix AC unit'},
        customIdempotencyKey: 'idem-req-001',
        autoSync: false,
      );
      expect(queued.idempotencyKey, 'idem-req-001');
      expect(queue.pendingCount, 1);

      expect(queue.calculateBackoffDelayMs(0), 1000);
      expect(queue.calculateBackoffDelayMs(2), 4000);
      expect(queue.calculateBackoffDelayMs(10), 60000);

      final processed = await queue.processQueue(
        customHandler: (item) async => item.operationType == 'post_requirement',
      );
      expect(processed, 1);
      expect(queue.pendingCount, 0);
      expect(queue.allItems, isEmpty);

      queue.enqueue(
        operationType: 'submit_complaint',
        payload: {'description': 'Test failure'},
        autoSync: false,
      );
      for (int attempt = 1; attempt <= 5; attempt++) {
        await queue.processQueue(customHandler: (_) async => false);
      }
      expect(queue.allItems.single.status, SyncItemStatus.failed);
      expect(queue.allItems.single.retryCount, 5);
      expect(
        NetworkConnectivityService.instance.currentState,
        NetworkQualityState.syncFailed,
      );
    });

    test(
      'OfflineSyncReplayHandler fails closed when backend is uninitialized',
      () async {
        final item = SyncQueueItem(
          id: 'sync-1',
          idempotencyKey: 'idem-1',
          operationType: 'post_requirement',
          payload: {'title': 'Offline post'},
          createdAt: DateTime.now(),
        );
        final replayed = await OfflineSyncReplayHandler.replay(item);
        expect(replayed, isFalse);
      },
    );

    test(
      'RouteGuards and NotificationCenterController fail closed cleanly',
      () async {
        expect(await RouteGuards.hasAnyAdminRole(), isFalse);

        NotificationCenterController.instance.clearSession();
        expect(NotificationCenterController.instance.activeUserId, isNull);
        expect(NotificationCenterController.instance.notifications, isEmpty);
        expect(NotificationCenterController.instance.unreadCount, 0);
      },
    );

    test('Repository hygiene: zero raw auth.uid() in SQL schemas and zero service_role keys in lib/', () {
      final migrationsDir = Directory('supabase/migrations');
      expect(migrationsDir.existsSync(), isTrue);
      for (final entity in migrationsDir.listSync().whereType<File>()) {
        if (!entity.path.endsWith('.sql')) continue;
        final text = entity.readAsStringSync();
        expect(
          RegExp(r'auth\.uid\(\)').hasMatch(text),
          isFalse,
          reason:
              '${entity.path} must use public.skavia_uid() instead of auth.uid()',
        );
      }

      final libDir = Directory('lib');
      if (libDir.existsSync()) {
        for (final entity
            in libDir.listSync(recursive: true).whereType<File>()) {
          if (!entity.path.endsWith('.dart')) continue;
          final nonCommentText = entity
              .readAsLinesSync()
              .where((line) => !line.trimLeft().startsWith('//'))
              .join('\n');
          expect(
            nonCommentText.contains('SUPABASE_SERVICE_ROLE_KEY'),
            isFalse,
            reason:
                '${entity.path} must never reference SUPABASE_SERVICE_ROLE_KEY',
          );
          expect(
            nonCommentText.contains('SSLCOMMERZ_STORE_PASSWD'),
            isFalse,
            reason:
                '${entity.path} must never reference SSLCOMMERZ_STORE_PASSWD',
          );
        }
      }
    });
  });
}
