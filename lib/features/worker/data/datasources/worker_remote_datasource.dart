import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/supabase_guard.dart';
import '../models/worker_profile_model.dart';

class WorkerRemoteDataSource {
  final SupabaseClient? _injectedClient;

  WorkerRemoteDataSource({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient? get _safeClient => _injectedClient ?? tryGetSupabaseClient();

  Future<WorkerProfileModel?> getWorkerProfile(String userId) async {
    final client = _safeClient;
    if (client == null) return null;
    try {
      final res = await client
          .from('worker_profiles')
          .select(
            'worker_profile_id, user_id, branch_id, category_id, title, bio, '
            'location, working_area, expected_rate, years_experience, '
            'verification_status, rating_average, total_reviews, completed_jobs, '
            'is_available, created_at, updated_at',
          )
          .eq('user_id', userId)
          .maybeSingle();

      if (res != null) {
        return WorkerProfileModel.fromJson(res);
      }
      return null;
    } catch (e) {
      debugPrint('[WorkerRemoteDataSource] getWorkerProfile notice: $e');
      return null;
    }
  }

  Future<bool> updateAvailability(
    String workerProfileId,
    bool isAvailable,
  ) async {
    final client = _safeClient;
    if (client == null) {
      throw StateError('Worker status service is unavailable.');
    }
    await client
        .from('worker_profiles')
        .update({'is_available': isAvailable})
        .eq('worker_profile_id', workerProfileId);
    return true;
  }

  Future<List<Map<String, dynamic>>> getIncomingRequests(
    String workerProfileId,
  ) async {
    final client = _safeClient;
    if (client == null) return [];
    try {
      final res = await client
          .from('service_requests')
          .select('*')
          .eq('worker_profile_id', workerProfileId)
          .eq('status', 'Requested')
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      debugPrint('[WorkerRemoteDataSource] getIncomingRequests notice: $e');
      return [];
    }
  }

  /// Server-verified booking state transition via `transition_service_request_status`.
  Future<Map<String, dynamic>> transitionBookingStatus({
    required String serviceRequestId,
    required String newStatus,
    String? reason,
  }) async {
    final client = _safeClient;
    if (client == null) {
      return const {
        'success': false,
        'error': 'Offline: active connection required to update booking.',
      };
    }
    try {
      final raw = await client.rpc(
        'transition_service_request_status',
        params: {
          'p_service_request_id': serviceRequestId,
          'p_new_status': newStatus,
          if (reason != null && reason.trim().isNotEmpty)
            'p_reason': reason.trim(),
        },
      );
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return const {
        'success': false,
        'error': 'Invalid booking transition response.',
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Tells the customer the specialist set out, without starting the work.
  Future<Map<String, dynamic>> markOnTheWay(String serviceRequestId) async {
    final client = _safeClient;
    if (client == null) {
      return const {
        'success': false,
        'error': 'Offline: active connection required to update booking.',
      };
    }
    try {
      final raw = await client.rpc(
        'mark_booking_on_the_way',
        params: {'p_service_request_id': serviceRequestId},
      );
      return raw is Map
          ? Map<String, dynamic>.from(raw)
          : const {'success': false};
    } on PostgrestException catch (e) {
      // A server without this function: the step is kept on this device.
      if (e.code == 'PGRST202') return const {'success': true};
      return {'success': false, 'error': e.message};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<void> updateRequestStatus(
    String serviceRequestId,
    String status, {
    String? reason,
  }) async {
    final res = await transitionBookingStatus(
      serviceRequestId: serviceRequestId,
      newStatus: status,
      reason: reason,
    );
    if (res['success'] != true) {
      throw StateError(
        res['error']?.toString() ?? 'Booking transition failed.',
      );
    }
  }

  Future<double> getTotalEarnings(String workerProfileId) async {
    final client = _safeClient;
    if (client == null) return 0.0;
    try {
      final res = await client
          .from('worker_earnings')
          .select('amount')
          .eq('worker_profile_id', workerProfileId);

      double sum = 0.0;
      for (final row in res) {
        sum += (row['amount'] as num?)?.toDouble() ?? 0.0;
      }
      return sum;
    } catch (e) {
      debugPrint('[WorkerRemoteDataSource] getTotalEarnings notice: $e');
      return 0.0;
    }
  }

  /// Authoritative wallet summary via `get_worker_wallet_summary` RPC.
  Future<Map<String, dynamic>> getWalletSummary() async {
    final client = _safeClient;
    if (client == null) {
      return const {'success': false, 'error': 'Supabase not initialized'};
    }
    final raw = await client.rpc('get_worker_wallet_summary');
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    return const {'success': false, 'error': 'Invalid wallet response'};
  }

  /// Submits an atomic worker payout request via `request_worker_payout` RPC.
  Future<Map<String, dynamic>> requestPayout({
    required double amount,
    required String channel,
    required String destinationAccount,
  }) async {
    final client = _safeClient;
    if (client == null) {
      return const {'success': false, 'error': 'Supabase not initialized'};
    }
    final raw = await client.rpc(
      'request_worker_payout',
      params: {
        'p_amount': amount,
        'p_channel': channel,
        'p_destination_account': destinationAccount,
      },
    );
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    return const {'success': false, 'error': 'Invalid payout response'};
  }
}
