import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/admin/data/datasources/admin_remote_datasource.dart';

void main() {
  group('Phase 8 — Security, Data Integrity & Query Bounds', () {
    test('AdminRemoteDataSource blocks direct client verification and dispute writes', () async {
      final adminDs = AdminRemoteDataSource(client: null);

      expect(
        () => adminDs.reviewVerification('verif-1', true),
        throwsA(isA<UnsupportedError>()),
      );
      expect(
        () => adminDs.resolveDispute('disp-1', 'Refund Customer'),
        throwsA(isA<UnsupportedError>()),
      );

      final metrics = await adminDs.getPlatformMetrics();
      expect(metrics['totalUsers'], 0);
      expect(metrics['activeRequests'], 0);
      expect(metrics['totalVolume'], 0.0);
      expect(metrics['isLive'], false);
    });

    test('AdminRemoteDataSource uses exact counts and bounded queries', () {
      final src = File(
        'lib/features/admin/data/datasources/admin_remote_datasource.dart',
      ).readAsStringSync();

      expect(src.contains('CountOption.exact'), isTrue);
      expect(src.contains('.limit(500)'), isTrue);
      expect(src.contains('.limit(100)'), isTrue);
      expect(src.contains(".select('*')"), isFalse);
    });
  });
}
