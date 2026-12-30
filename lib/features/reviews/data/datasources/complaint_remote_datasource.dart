import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/network_connectivity_service.dart';
import '../../../../core/network/offline_sync_queue_manager.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../core/utils/user_error_text.dart';

class ComplaintRemoteDataSource {
  final SupabaseClient? _supabase;

  ComplaintRemoteDataSource({SupabaseClient? supabase})
    : _supabase = supabase ?? tryGetSupabaseClient();

  String resolveUserId() {
    return currentAppUserId() ?? '';
  }

  List<Map<String, dynamic>> getCachedComplaints(String userId) {
    if (userId.isEmpty) return const [];
    final cached = LocalCacheService.instance.get('skavia_complaints_$userId');
    if (cached is List) {
      return cached
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }
    return const [];
  }

  Future<List<Map<String, dynamic>>> fetchComplaints(String userId) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) {
      return getCachedComplaints(userId);
    }

    try {
      final rows = await client
          .from(DatabaseTables.complaints)
          .select(
            'complaint_id, filed_by, service_request_id, project_id, category, description, status, created_at',
          )
          .eq('filed_by', userId)
          .order('created_at', ascending: false)
          .limit(20);
      final list = (rows as List)
          .whereType<Map>()
          .map((r) => Map<String, dynamic>.from(r))
          .toList();
      LocalCacheService.instance.put('skavia_complaints_$userId', list);
      return list;
    } catch (_) {
      return getCachedComplaints(userId);
    }
  }

  /// Submits a complaint to Supabase; returns structured status so real
  /// backend failures are surfaced instead of misreporting offline success.
  Future<({bool submittedOnline, bool queuedOffline, String? error})>
  submitComplaintDetailed({
    required String userId,
    required Map<String, dynamic> payload,
  }) async {
    if (userId.isEmpty) {
      return (
        submittedOnline: false,
        queuedOffline: false,
        error: 'Please sign in before submitting a complaint.',
      );
    }

    final client = _supabase;
    final isOffline =
        NetworkConnectivityService.instance.currentState ==
        NetworkQualityState.offline;

    if (client != null && !isOffline) {
      try {
        await client.from(DatabaseTables.complaints).insert(payload);
        final existing = getCachedComplaints(userId);
        LocalCacheService.instance.put('skavia_complaints_$userId', [
          payload,
          ...existing,
        ]);
        return (submittedOnline: true, queuedOffline: false, error: null);
      } catch (e) {
        return (
          submittedOnline: false,
          queuedOffline: false,
          error: 'Could not submit complaint. ${userErrorText(e)}',
        );
      }
    }

    if (isOffline) {
      OfflineSyncQueueManager.instance.enqueue(
        operationType: 'submit_complaint',
        payload: payload,
      );
      final existing = getCachedComplaints(userId);
      LocalCacheService.instance.put('skavia_complaints_$userId', [
        payload,
        ...existing,
      ]);
      return (submittedOnline: false, queuedOffline: true, error: null);
    }

    return (
      submittedOnline: false,
      queuedOffline: false,
      error: 'Active database connection unavailable. Please try again later.',
    );
  }

  Future<bool> submitComplaint({
    required String userId,
    required Map<String, dynamic> payload,
  }) async {
    final res = await submitComplaintDetailed(userId: userId, payload: payload);
    return res.submittedOnline;
  }

  /// Fetches tracked 6-stage support tickets (`support_tickets` + public replies).
  Future<List<Map<String, dynamic>>> fetchSupportTickets(String userId) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) return const [];
    try {
      final rows = await client
          .from(DatabaseTables.supportTickets)
          .select(
            'ticket_id, ticket_number, requester_role, category, priority, subject, description, status, reopened_count, created_at, updated_at, '
            'ticket_messages(sender_id, body, is_internal_note, created_at)',
          )
          .eq('requester_id', userId)
          .order('created_at', ascending: false)
          .limit(30);
      return (rows as List)
          .whereType<Map>()
          .map((r) => Map<String, dynamic>.from(r))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// The newest reply somebody else wrote on [ticket], or null.
  static String? latestReply(Map<String, dynamic> ticket, String userId) {
    final rows = ticket['ticket_messages'];
    if (rows is! List) return null;
    final replies =
        rows
            .whereType<Map>()
            .where(
              (m) => m['is_internal_note'] != true && m['sender_id'] != userId,
            )
            .toList()
          ..sort(
            (a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'),
          );
    final body = replies.isEmpty ? '' : '${replies.last['body'] ?? ''}'.trim();
    return body.isEmpty ? null : body;
  }

  /// Creates a genuine 6-stage support ticket in `OPEN` state.
  Future<({Map<String, dynamic>? ticket, String? error})> createSupportTicket({
    required String userId,
    required String requesterRole,
    required String category,
    required String priority,
    required String subject,
    required String description,
    String? serviceRequestId,
    String? projectId,
  }) async {
    if (userId.isEmpty) {
      return (
        ticket: null,
        error: 'Please sign in before opening a support ticket.',
      );
    }
    final client = _supabase;
    if (client == null) {
      return (ticket: null, error: 'Active database connection unavailable.');
    }
    try {
      final inserted = await client
          .from(DatabaseTables.supportTickets)
          .insert({
            'requester_id': userId,
            'requester_role': requesterRole,
            'category': category,
            'priority': priority,
            'subject': subject.trim(),
            'description': description.trim(),
            'service_request_id': ?serviceRequestId,
            'project_id': ?projectId,
          })
          .select(
            'ticket_id, ticket_number, category, priority, subject, description, status, created_at',
          )
          .single();
      final map = Map<String, dynamic>.from(inserted as Map);
      await client.from(DatabaseTables.ticketMessages).insert({
        'ticket_id': map['ticket_id'],
        'sender_id': userId,
        'sender_role': requesterRole,
        'is_internal_note': false,
        'body': description.trim(),
      });
      return (ticket: map, error: null);
    } catch (e) {
      return (
        ticket: null,
        error: 'Could not create support ticket. ${userErrorText(e)}',
      );
    }
  }

  /// Reopens an eligible RESOLVED/CLOSED support ticket.
  Future<String?> reopenSupportTicket({
    required String userId,
    required String ticketId,
    required String requesterRole,
    required String reason,
  }) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) {
      return 'Authentication and network required.';
    }
    try {
      await client
          .from(DatabaseTables.supportTickets)
          .update({'status': 'OPEN'})
          .eq('ticket_id', ticketId)
          .eq('requester_id', userId);
      await client.from(DatabaseTables.ticketMessages).insert({
        'ticket_id': ticketId,
        'sender_id': userId,
        'sender_role': requesterRole,
        'is_internal_note': false,
        'body': '[Reopened] ${reason.trim()}',
      });
      return null;
    } catch (e) {
      return 'Could not reopen ticket. ${userErrorText(e)}';
    }
  }
}
