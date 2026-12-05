import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/constants/database_tables.dart';

class AdminRemoteDataSource {
  final SupabaseClient? _client;

  AdminRemoteDataSource({SupabaseClient? client})
    : _client = client ?? tryGetSupabaseClient();

  Future<Map<String, dynamic>> getPlatformMetrics() async {
    final client = _client;
    if (client == null) {
      return {
        'totalUsers': 0,
        'activeRequests': 0,
        'totalVolume': 0.0,
        'isLive': false,
      };
    }

    try {
      final Future<int> totalUsersFuture = client
          .from(DatabaseTables.users)
          .count(CountOption.exact);
      final Future<int> activeRequestsFuture = client
          .from(DatabaseTables.serviceRequests)
          .count(CountOption.exact);
      final Future<List<Map<String, dynamic>>> paymentsFuture = client
          .from(DatabaseTables.payments)
          .select('total_amount')
          .order('created_at', ascending: false)
          .limit(500);

      final results = await Future.wait<dynamic>([
        totalUsersFuture,
        activeRequestsFuture,
        paymentsFuture,
      ]);

      final totalUsers = results[0] as int;
      final activeRequests = results[1] as int;
      final paymentsRes = results[2] as List<Map<String, dynamic>>;

      double totalVolume = 0.0;
      for (final p in paymentsRes) {
        totalVolume += (p['total_amount'] as num?)?.toDouble() ?? 0.0;
      }

      return {
        'totalUsers': totalUsers,
        'activeRequests': activeRequests,
        'totalVolume': totalVolume,
        'isLive': true,
      };
    } catch (e) {
      debugPrint('[AdminRemoteDataSource] getPlatformMetrics notice: $e');
      return {
        'totalUsers': 0,
        'activeRequests': 0,
        'totalVolume': 0.0,
        'isLive': false,
      };
    }
  }

  Future<List<Map<String, dynamic>>> getPendingVerifications() async {
    final client = _client;
    if (client == null) return [];

    try {
      final res = await client
          .from(DatabaseTables.verifications)
          .select(
            'verification_id, worker_profile_id, document_type, document_number, document_file_url, status, review_notes, created_at',
          )
          .eq('status', 'Pending')
          .order('created_at', ascending: false)
          .limit(100);

      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('[AdminRemoteDataSource] getPendingVerifications notice: $e');
      return [];
    }
  }

  Future<void> reviewVerification(
    String verificationId,
    bool isApproved,
  ) async {
    throw UnsupportedError(
      'Direct verification mutation from mobile client is disabled. Use SKAVIA Admin Web with Step-Up MFA.',
    );
  }

  Future<List<Map<String, dynamic>>> getOpenDisputes() async {
    final client = _client;
    if (client == null) return [];

    try {
      final res = await client
          .from(DatabaseTables.disputes)
          .select('dispute_id, complaint_id, status, resolution, created_at')
          .eq('status', 'Investigating')
          .order('created_at', ascending: false)
          .limit(100);

      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('[AdminRemoteDataSource] getOpenDisputes notice: $e');
      return [];
    }
  }

  Future<void> resolveDispute(String disputeId, String resolution) async {
    throw UnsupportedError(
      'Direct dispute mutation from mobile client is disabled. Use SKAVIA Admin Web with Step-Up MFA.',
    );
  }
}
