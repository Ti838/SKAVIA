import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/constants/database_tables.dart';
import '../models/review_model.dart';

class ReviewRemoteDataSource {
  final SupabaseClient? _supabase;

  ReviewRemoteDataSource({SupabaseClient? supabaseClient})
    : _supabase = supabaseClient ?? tryGetSupabaseClient();

  /// Submits an authentic review and recalculates worker reputation metrics (SRS 3.1.M).
  Future<bool> submitReview({
    required String workerProfileId,
    required int rating,
    String? comment,
    String? serviceRequestId,
    String? projectId,
  }) async {
    final client = _supabase;
    if (client == null) {
      throw Exception(
        'Review submission requires an active backend connection.',
      );
    }

    try {
      final rpcRes = await client.rpc(
        'submit_worker_review',
        params: {
          'p_worker_profile_id': workerProfileId,
          'p_rating': rating,
          if (comment != null && comment.trim().isNotEmpty)
            'p_comment': comment.trim(),
          if (serviceRequestId != null && serviceRequestId.isNotEmpty)
            'p_service_request_id': serviceRequestId,
          if (projectId != null && projectId.isNotEmpty)
            'p_project_id': projectId,
        },
      );

      if (rpcRes is Map && rpcRes['success'] == true) {
        return true;
      }
      if (rpcRes is Map && rpcRes['error'] != null) {
        throw Exception(rpcRes['error'].toString());
      }
      throw Exception('The review service returned an invalid response.');
    } catch (e) {
      debugPrint('[ReviewRemoteDataSource submitReview Error]: $e');
      rethrow;
    }
  }

  /// Fetches real reviews for a specific worker profile.
  Future<List<ReviewModel>> getWorkerReviews(String workerProfileId) async {
    final client = _supabase;
    if (client == null) return [];

    try {
      final res = await client
          .from(DatabaseTables.reviews)
          .select('''
            review_id,
            worker_profile_id,
            service_request_id,
            project_id,
            client_id,
            rating,
            comment,
            created_at
          ''')
          .eq('worker_profile_id', workerProfileId)
          .order('created_at', ascending: false);

      final List<ReviewModel> reviews = [];

      for (final raw in (res as List)) {
        final map = Map<String, dynamic>.from(raw as Map);
        final clientId = map['client_id'] as String? ?? '';

        String clientName = 'Verified Client';
        String? clientAvatar;

        try {
          final userRes = await client
              .from(DatabaseTables.users)
              .select('full_name, avatar_url')
              .eq('user_id', clientId)
              .maybeSingle();

          if (userRes != null) {
            clientName = userRes['full_name'] as String? ?? 'Verified Client';
            clientAvatar = userRes['avatar_url'] as String?;
          }
        } catch (_) {}

        map['client_name'] = clientName;
        map['client_avatar'] = clientAvatar;

        reviews.add(ReviewModel.fromJson(map));
      }

      return reviews;
    } catch (e) {
      debugPrint('[ReviewRemoteDataSource getWorkerReviews Error]: $e');
      return [];
    }
  }

  /// Fetches reputation scorecard for a worker.
  Future<ReputationModel?> getWorkerReputation(String workerProfileId) async {
    final client = _supabase;
    if (client == null) return null;

    try {
      final res = await client
          .from(DatabaseTables.reputations)
          .select()
          .eq('worker_profile_id', workerProfileId)
          .maybeSingle();

      if (res != null) {
        return ReputationModel.fromJson(Map<String, dynamic>.from(res));
      }
    } catch (e) {
      debugPrint('[ReviewRemoteDataSource getWorkerReputation Error]: $e');
    }
    return null;
  }
}
