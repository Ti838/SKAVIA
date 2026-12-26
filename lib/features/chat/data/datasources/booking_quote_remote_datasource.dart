import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database_tables.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../models/booking_quote_model.dart';

class BookingQuoteRemoteDataSource {
  final SupabaseClient? _injectedClient;

  BookingQuoteRemoteDataSource({SupabaseClient? client})
    : _injectedClient = client;

  SupabaseClient? get _client => _injectedClient ?? tryGetSupabaseClient();

  Future<BookingNegotiationSummary?> getBookingSummary(
    String serviceRequestId,
  ) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(serviceRequestId)) return null;
    final row = await client
        .from(DatabaseTables.serviceRequests)
        .select(
          'service_request_id, client_id, worker_profile_id, branch_id, '
          'status, payment_status, negotiation_status, estimated_price, '
          'agreed_price, agreed_price_accepted_at, accepted_quote_id, '
          'scheduled_at, service_notes, '
          'worker_profiles(user_id), branches(branch_name:name)',
        )
        .eq('service_request_id', serviceRequestId)
        .maybeSingle();
    if (row == null) return null;
    return BookingNegotiationSummary.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<BookingQuoteModel>> getQuotesForBooking(
    String serviceRequestId,
  ) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(serviceRequestId)) {
      return const [];
    }
    final res = await client
        .from(DatabaseTables.bookingQuotes)
        .select()
        .eq('service_request_id', serviceRequestId)
        .order('created_at', ascending: true);
    return (res as List)
        .whereType<Map>()
        .map((r) => BookingQuoteModel.fromJson(Map<String, dynamic>.from(r)))
        .toList();
  }

  Stream<List<BookingQuoteModel>> watchQuotesForBooking(
    String serviceRequestId,
  ) {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(serviceRequestId)) {
      return Stream.value(const []);
    }
    return client
        .from(DatabaseTables.bookingQuotes)
        .stream(primaryKey: ['quote_id'])
        .eq('service_request_id', serviceRequestId)
        .order('created_at', ascending: true)
        .map(
          (rows) => rows
              .map(
                (r) => BookingQuoteModel.fromJson(Map<String, dynamic>.from(r)),
              )
              .toList(),
        );
  }

  Future<Map<String, dynamic>> submitQuote({
    required String serviceRequestId,
    required double amountBdt,
    String? breakdown,
    String? terms,
    String? conversationId,
    String? idempotencyKey,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Backend connection required to submit a price quote.');
    }
    final raw = await client.rpc(
      'submit_booking_quote',
      params: {
        'p_service_request_id': serviceRequestId,
        'p_amount_bdt': amountBdt,
        if (breakdown != null && breakdown.trim().isNotEmpty)
          'p_breakdown': breakdown.trim(),
        if (terms != null && terms.trim().isNotEmpty) 'p_terms': terms.trim(),
        if (conversationId != null && UuidUtil.isValidUuid(conversationId))
          'p_conversation_id': conversationId,
        if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
          'p_idempotency_key': idempotencyKey.trim(),
      },
    );
    final res = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    if (res['success'] != true) {
      throw StateError(
        res['error']?.toString() ?? 'Could not submit price proposal.',
      );
    }
    return res;
  }

  Future<Map<String, dynamic>> respondToQuote({
    required String quoteId,
    required String decision, // 'accept' | 'reject'
    String? reason,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Backend connection required to respond to quote.');
    }
    final raw = await client.rpc(
      'respond_to_booking_quote',
      params: {
        'p_quote_id': quoteId,
        'p_decision': decision,
        if (reason != null && reason.trim().isNotEmpty)
          'p_reason': reason.trim(),
      },
    );
    final res = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    if (res['success'] != true) {
      throw StateError(
        res['error']?.toString() ?? 'Could not process quote response.',
      );
    }
    return res;
  }
}
