import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../../domain/entities/requirement_entity.dart';
import '../../domain/requirement_post_rules.dart';

class CustomerRemoteDataSource {
  final SupabaseClient? _injectedClient;
  final RemoteStorageDataSource? storage;

  CustomerRemoteDataSource({SupabaseClient? client, this.storage})
    : _injectedClient = client;

  SupabaseClient? get _client => _injectedClient ?? tryGetSupabaseClient();

  RemoteStorageDataSource get _effectiveStorage =>
      storage ?? RemoteStorageDataSource(supabaseClient: _client);

  Future<List<RequirementEntity>> getCustomerRequirements(
    String clientId,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Requirements require an active backend connection.');
    }
    if (clientId.isEmpty) {
      throw ArgumentError.value(clientId, 'clientId', 'must not be empty');
    }
    try {
      final res = await client
          .from(DatabaseTables.requirements)
          .select('*')
          .eq('submitted_by', clientId)
          // Worker updates share this table but are not client requests.
          .not('title', 'like', RequirementPostRules.updateTitlePattern)
          .order('created_at', ascending: false);

      return (res as List).map((row) {
        final rawAttachments = row['attachment_urls'];
        final attachments = rawAttachments is List
            ? rawAttachments
                  .map((e) => e?.toString() ?? '')
                  .where((e) => e.isNotEmpty)
                  .toList()
            : const <String>[];
        return RequirementEntity(
          requirementId: row['requirement_id']?.toString() ?? '',
          clientId: row['submitted_by']?.toString() ?? clientId,
          title: row['title']?.toString() ?? 'Requirement',
          description: row['description']?.toString() ?? '',
          categoryId: row['category_id']?.toString() ?? '',
          location: row['location']?.toString() ?? 'Location not provided',
          budget: (row['budget'] as num?)?.toDouble() ?? 0.0,
          status: row['status']?.toString() ?? 'Open',
          urgency: row['urgency']?.toString() ?? 'Medium',
          requiredDate: row['required_date'] != null
              ? DateTime.tryParse(row['required_date'].toString())
              : null,
          isComplexProject:
              row['requirement_type']?.toString().toLowerCase() == 'complex',
          createdAt: row['created_at'] != null
              ? DateTime.parse(row['created_at'])
              : DateTime.now(),
          attachmentUrls: attachments,
        );
      }).toList();
    } catch (e) {
      debugPrint(
        '[CustomerRemoteDataSource] getCustomerRequirements error: $e',
      );
      rethrow;
    }
  }

  /// Uploads a requirement photo/document to `StorageBuckets.projectFiles`.
  Future<String> uploadRequirementAttachment({required File file}) async {
    final fileName =
        'req_${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    final uploadRes = await _effectiveStorage.uploadFileDetailed(
      file: file,
      path: 'requirements/$fileName',
      bucket: StorageBuckets.projectFiles,
    );
    if (!uploadRes.isSuccess) {
      throw StateError(
        uploadRes.errorMessage ?? 'Requirement attachment upload failed.',
      );
    }
    return uploadRes.url!;
  }

  Future<String> createRequirement(
    RequirementEntity req, {
    List<String> requiredSkills = const [],
    Map<String, dynamic>? analysisData,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase client is not initialized.');
    }

    final resolvedCategoryUuid = await CategoryResolver.resolveCategoryUuid(
      client,
      req.categoryId,
    );
    final insertData = <String, dynamic>{
      'submitted_by': req.clientId,
      'title': req.title,
      'description': req.description,
      'category_id': ?resolvedCategoryUuid,
      'requirement_type': CategoryResolver.normalizeRequirementType(
        req.isComplexProject ? 'Complex' : 'Simple',
      ),
      'urgency': req.urgency,
      'location': req.location,
      if (req.requiredDate != null)
        'required_date': req.requiredDate!.toIso8601String().split('T').first,
      'budget': req.budget,
      'status': req.status,
      if (req.attachmentUrls.isNotEmpty) 'attachment_urls': req.attachmentUrls,
    };

    final res = await client
        .from(DatabaseTables.requirements)
        .insert(insertData)
        .select('requirement_id')
        .single();
    final createdId = res['requirement_id']?.toString();
    if (createdId == null || createdId.isEmpty) {
      throw StateError('Database did not return a requirement_id.');
    }

    await _persistRequirementIntelligence(
      client: client,
      requirementId: createdId,
      req: req,
      requiredSkills: requiredSkills,
      analysisData: analysisData,
    );
    return createdId;
  }

  Future<void> _persistRequirementIntelligence({
    required SupabaseClient client,
    required String requirementId,
    required RequirementEntity req,
    required List<String> requiredSkills,
    Map<String, dynamic>? analysisData,
  }) async {
    final skillNames = <String>{
      ...requiredSkills.map((e) => e.trim()).where((e) => e.isNotEmpty),
      if (analysisData?['skills'] is List)
        ...(analysisData!['skills'] as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty),
    }.toList();

    if (skillNames.isNotEmpty) {
      try {
        final catalog = await client
            .from(DatabaseTables.skills)
            .select('skill_id, name');
        final matchedSkillIds = <String>{};
        for (final row in (catalog as List)) {
          final sid = row['skill_id']?.toString() ?? '';
          final sname = (row['name']?.toString() ?? '').toLowerCase();
          if (sid.isEmpty || sname.isEmpty) continue;
          final matched = skillNames.any((target) {
            final t = target.toLowerCase();
            return sname == t || sname.contains(t) || t.contains(sname);
          });
          if (matched) matchedSkillIds.add(sid);
        }
        if (matchedSkillIds.isNotEmpty) {
          await client
              .from(DatabaseTables.requirementSkills)
              .upsert(
                matchedSkillIds
                    .map(
                      (sid) => {
                        'requirement_id': requirementId,
                        'skill_id': sid,
                      },
                    )
                    .toList(),
                onConflict: 'requirement_id,skill_id',
              );
        }
      } catch (e) {
        debugPrint('[CustomerRemoteDataSource] requirement_skills notice: $e');
      }
    }

    if (analysisData != null) {
      try {
        await client.from(DatabaseTables.requirementAnalyses).insert({
          'requirement_id': requirementId,
          'user_id': req.clientId,
          'category_name': analysisData['category_name']?.toString(),
          'candidate_skills': skillNames,
          'clarifying_questions': analysisData['clarifying_questions'] is List
              ? analysisData['clarifying_questions']
              : const <dynamic>[],
          'requirement_type': CategoryResolver.normalizeRequirementType(
            analysisData['requirement_type']?.toString() ??
                (req.isComplexProject ? 'Complex' : 'Simple'),
          ),
          'urgency': analysisData['urgency']?.toString() ?? req.urgency,
          'extracted_location':
              analysisData['extracted_location']?.toString() ?? req.location,
          'estimated_budget':
              (analysisData['budget_estimate'] as num?)?.toDouble() ??
              req.budget,
          'provider':
              analysisData['provider']?.toString() ?? 'local_rule_fallback',
          'is_ai_assisted': analysisData['is_ai_assisted'] == true,
        });
      } catch (e) {
        debugPrint(
          '[CustomerRemoteDataSource] requirement_analyses notice: $e',
        );
      }
    }
  }

  /// Updates an existing 'Open' requirement owned by `req.clientId`.
  Future<void> updateRequirement(RequirementEntity req) async {
    final client = _client;
    if (client == null || req.requirementId.isEmpty) {
      throw StateError('Active backend connection required to edit.');
    }

    final resolvedCategoryUuid = await CategoryResolver.resolveCategoryUuid(
      client,
      req.categoryId,
    );
    final updated = await client
        .from(DatabaseTables.requirements)
        .update({
          'title': req.title,
          'description': req.description,
          'category_id': ?resolvedCategoryUuid,
          'requirement_type': CategoryResolver.normalizeRequirementType(
            req.isComplexProject ? 'Complex' : 'Simple',
          ),
          'urgency': req.urgency,
          'location': req.location,
          'required_date': req.requiredDate?.toIso8601String().split('T').first,
          'budget': req.budget,
          'attachment_urls': req.attachmentUrls,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('requirement_id', req.requirementId)
        .eq('submitted_by', req.clientId)
        .eq('status', 'Open')
        .select('requirement_id')
        .maybeSingle();
    if (updated == null) {
      throw StateError(
        'This requirement is no longer open or cannot be edited.',
      );
    }
  }

  /// Cancels an 'Open' requirement owned by `clientId`.
  Future<void> cancelRequirement({
    required String requirementId,
    required String clientId,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Active backend connection required to cancel.');
    }
    if (requirementId.isEmpty || clientId.isEmpty) {
      throw ArgumentError('Requirement and client identifiers are required.');
    }
    final updated = await client
        .from(DatabaseTables.requirements)
        .update({
          'status': 'Cancelled',
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('requirement_id', requirementId)
        .eq('submitted_by', clientId)
        .eq('status', 'Open')
        .select('requirement_id')
        .maybeSingle();
    if (updated == null) {
      throw StateError(
        'This requirement is no longer open or cannot be cancelled.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getActiveBookings(String clientId) async {
    final client = _client;
    if (client == null) return [];
    try {
      final res = await client
          .from(DatabaseTables.serviceRequests)
          .select(
            '*, worker_profiles(worker_profile_id, user_id, branch_id, category_id, '
            'title, bio, location, working_area, expected_rate, years_experience, '
            'verification_status, rating_average, total_reviews, completed_jobs, '
            'is_available, created_at, updated_at)',
          )
          .eq('client_id', clientId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      debugPrint('[CustomerRemoteDataSource] getActiveBookings notice: $e');
      return [];
    }
  }

  /// Server-verified booking status transition via `transition_service_request_status`.
  Future<Map<String, dynamic>> transitionBookingStatus({
    required String serviceRequestId,
    required String newStatus,
    String? reason,
  }) async {
    final client = _client;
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
      return const {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Files an idempotent customer refund request via `request_booking_refund`.
  Future<Map<String, dynamic>> requestBookingRefund({
    required String serviceRequestId,
    required String reason,
  }) async {
    final client = _client;
    if (client == null) {
      return const {
        'success': false,
        'error': 'Offline: active connection required to submit refund.',
      };
    }
    try {
      final raw = await client.rpc(
        'request_booking_refund',
        params: {
          'p_service_request_id': serviceRequestId,
          'p_reason': reason.trim(),
        },
      );
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return const {'success': false, 'error': 'Unexpected refund response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Checks latest refund request status linked to a service request's payment.
  Future<Map<String, dynamic>?> getRefundStatusForBooking(
    String serviceRequestId,
  ) async {
    final client = _client;
    if (client == null || serviceRequestId.isEmpty) return null;
    try {
      final payRow = await client
          .from(DatabaseTables.payments)
          .select('payment_id, total_amount, status, gateway_name')
          .eq('service_request_id', serviceRequestId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (payRow == null) return null;
      final paymentId = payRow['payment_id']?.toString();
      if (paymentId == null) return null;

      final refundRow = await client
          .from('refund_requests')
          .select('refund_id, refund_amount, status, reason, created_at')
          .eq('payment_id', paymentId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (refundRow != null) {
        return {
          ...Map<String, dynamic>.from(refundRow),
          'payment_status': payRow['status'],
          'gateway_name': payRow['gateway_name'],
        };
      }
      return {
        'payment_id': paymentId,
        'payment_status': payRow['status'],
        'gateway_name': payRow['gateway_name'],
        'refund_amount': payRow['total_amount'],
      };
    } catch (_) {
      return null;
    }
  }

  /// Creates a turnkey/team project in `public.projects` and provisions its initial workspace team.
  Future<String> createProject({
    required String clientId,
    required String title,
    required double totalBudget,
    String? description,
    DateTime? deadline,
    String? requirementId,
    String? branchId,
    String? organizationId,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Active backend connection required to create project.');
    }

    final rpcResult = await client.rpc(
      'create_project_with_team',
      params: {
        'p_title': title.trim(),
        if (description != null && description.trim().isNotEmpty)
          'p_description': description.trim(),
        if (branchId != null && UuidUtil.isValidUuid(branchId))
          'p_branch_id': branchId,
        'p_budget': totalBudget,
        if (deadline != null)
          'p_deadline': deadline.toIso8601String().split('T').first,
        if (requirementId != null && UuidUtil.isValidUuid(requirementId))
          'p_requirement_id': requirementId,
        if (organizationId != null && UuidUtil.isValidUuid(organizationId))
          'p_organization_id': organizationId,
        'p_team_name': '${title.trim()} Team',
      },
    );

    if (rpcResult is Map && rpcResult['success'] == false) {
      throw StateError(
        rpcResult['error']?.toString() ?? 'Could not create project.',
      );
    }

    final projectId =
        (rpcResult is Map ? rpcResult['project_id'] : null)?.toString() ?? '';
    if (projectId.isEmpty) {
      throw StateError('Database did not return a project_id.');
    }

    return projectId;
  }

  /// Fetches specialist bids submitted against a client's requirement (`post_bids`).
  Future<List<Map<String, dynamic>>> fetchRequirementBids(
    String requirementId,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Proposals require an active backend connection.');
    }
    if (!UuidUtil.isValidUuid(requirementId)) {
      throw ArgumentError.value(
        requirementId,
        'requirementId',
        'must be a UUID',
      );
    }
    try {
      final res = await client
          .from('post_bids')
          .select(
            'bid_id, requirement_id, worker_profile_id, proposed_price, '
            'estimated_arrival, message, status, service_request_id, created_at, '
            'worker_profiles(title, rating_average, verification_status, users(full_name))',
          )
          .eq('requirement_id', requirementId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('[CustomerRemoteDataSource] fetchRequirementBids error: $e');
      rethrow;
    }
  }

  /// Accepts a specialist bid via `accept_requirement_bid` RPC and spawns a `service_requests` dispatch.
  Future<Map<String, dynamic>> acceptRequirementBid(String bidId) async {
    final client = _client;
    if (client == null) {
      return const {
        'success': false,
        'error': 'Offline: active connection required to hire from bids.',
      };
    }
    try {
      final raw = await client.rpc(
        'accept_requirement_bid',
        params: {'p_bid_id': bidId},
      );
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return const {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }
}
