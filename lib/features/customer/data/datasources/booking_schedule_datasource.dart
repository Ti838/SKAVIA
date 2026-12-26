import '../../../../core/constants/database_tables.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/utils/uuid_util.dart';

/// A new time that one side has proposed and the other has not answered yet.
class RescheduleProposal {
  final String id;
  final DateTime proposedAt;
  final String? reason;
  final bool isMine;

  const RescheduleProposal({
    required this.id,
    required this.proposedAt,
    required this.isMine,
    this.reason,
  });
}

class BookingSchedule {
  final String status;
  final DateTime? scheduledAt;
  final RescheduleProposal? pending;

  const BookingSchedule({required this.status, this.scheduledAt, this.pending});

  /// The database applies the same rule.
  bool get canChange =>
      const {'Requested', 'AwaitingPayment', 'Accepted'}.contains(status);
}

/// Reads and changes the time of a booking. The database decides whether a
/// change applies at once or waits for the other person.
class BookingScheduleDataSource {
  const BookingScheduleDataSource();

  Future<BookingSchedule?> fetch(String bookingId) async {
    final client = tryGetSupabaseClient();
    if (client == null || !UuidUtil.isValidUuid(bookingId)) return null;
    final booking = await client
        .from(DatabaseTables.serviceRequests)
        .select('status, scheduled_at')
        .eq('service_request_id', bookingId)
        .maybeSingle();
    if (booking == null) return null;
    final row = await client
        .from('booking_reschedule_requests')
        .select('reschedule_id, requested_by, proposed_at, reason')
        .eq('service_request_id', bookingId)
        .eq('status', 'Pending')
        .maybeSingle();
    final proposedAt = DateTime.tryParse(row?['proposed_at']?.toString() ?? '');
    return BookingSchedule(
      status: booking['status']?.toString() ?? '',
      scheduledAt: DateTime.tryParse(booking['scheduled_at']?.toString() ?? '')
          ?.toLocal(),
      pending: row == null || proposedAt == null
          ? null
          : RescheduleProposal(
              id: row['reschedule_id'].toString(),
              proposedAt: proposedAt.toLocal(),
              reason: row['reason']?.toString(),
              isMine: row['requested_by']?.toString() == currentAppUserId(),
            ),
    );
  }

  /// Returns true when the new time applied at once, false when it now waits
  /// for the other person.
  Future<bool> propose(String bookingId, DateTime time) async {
    final result = await _call('request_booking_reschedule', {
      'p_service_request_id': bookingId,
      'p_proposed_at': time.toUtc().toIso8601String(),
    });
    return result['applied'] == true;
  }

  /// [action] is accept, decline or withdraw.
  Future<void> respond(String proposalId, String action) => _call(
    'respond_booking_reschedule',
    {'p_reschedule_id': proposalId, 'p_action': action},
  );

  Future<Map<String, dynamic>> _call(
    String function,
    Map<String, dynamic> params,
  ) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      throw const UserFacingException('Check your connection and try again.');
    }
    final raw = await client.rpc(function, params: params);
    final result = raw is Map ? Map<String, dynamic>.from(raw) : const {};
    if (result['success'] != true) {
      throw UserFacingException(
        result['error']?.toString() ?? 'Unexpected server response.',
      );
    }
    return Map<String, dynamic>.from(result);
  }
}
