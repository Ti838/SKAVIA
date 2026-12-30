import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database_tables.dart';
import '../../../../core/utils/booking_notes.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/utils/uuid_util.dart';

/// The three lists a person sees on the bookings screen.
enum BookingGroup {
  active(['Requested', 'AwaitingPayment', 'Accepted', 'In Progress']),
  completed(['Completed']),
  // The app writes "Cancelled" and the admin portal writes "Canceled".
  cancelled(['Cancelled', 'Canceled', 'Rejected']);

  final List<String> statuses;
  const BookingGroup(this.statuses);
}

/// One row of the bookings list, seen from the customer or the specialist side.
class BookingSummary {
  final String id;
  final String status;
  final String title;
  final String otherPartyName;
  final String? otherPartyAvatar;
  final String? otherPartyId;
  final String? workerProfileId;
  final String tradeTitle;
  final String location;
  final String notes;
  final double agreedPrice;
  final double hourlyRate;
  final DateTime? scheduledAt;
  final DateTime? createdAt;

  const BookingSummary({
    required this.id,
    required this.status,
    required this.title,
    required this.otherPartyName,
    this.otherPartyAvatar,
    this.otherPartyId,
    this.workerProfileId,
    this.tradeTitle = '',
    this.location = '',
    this.notes = '',
    this.agreedPrice = 0,
    this.hourlyRate = 0,
    this.scheduledAt,
    this.createdAt,
  });

  factory BookingSummary.fromRow(
    Map<String, dynamic> row, {
    required bool asWorker,
  }) {
    Map<String, dynamic> map(Object? value) =>
        value is Map ? Map<String, dynamic>.from(value) : const {};
    String text(Object? value) => value?.toString().trim() ?? '';
    String? textOrNull(Object? value) =>
        text(value).isEmpty ? null : text(value);
    DateTime? date(Object? value) => DateTime.tryParse(text(value))?.toLocal();

    final requirement = map(row['requirements']);
    final worker = map(row['worker_profiles']);
    final person = map(asWorker ? row['users'] : worker['users']);
    final trade = text(worker['title']);
    final title = text(requirement['title']);
    final booked = splitBookingNotes(row['service_notes']);
    final jobPlace = text(requirement['location']);

    return BookingSummary(
      id: text(row['service_request_id']),
      status: text(row['status']),
      title: title.isNotEmpty ? title : trade,
      otherPartyName:
          textOrNull(person['full_name']) ??
          (asWorker ? 'Client' : 'Specialist'),
      otherPartyAvatar: textOrNull(person['avatar_url']),
      otherPartyId: textOrNull(asWorker ? row['client_id'] : worker['user_id']),
      workerProfileId: textOrNull(row['worker_profile_id']),
      tradeTitle: trade,
      location: jobPlace.isNotEmpty ? jobPlace : booked.address,
      notes: booked.notes,
      agreedPrice: (row['agreed_price'] as num?)?.toDouble() ?? 0,
      hourlyRate: (worker['expected_rate'] as num?)?.toDouble() ?? 0,
      scheduledAt: date(row['scheduled_at']),
      createdAt: date(row['created_at']),
    );
  }

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [
      title,
      otherPartyName,
      tradeTitle,
      location,
      id,
    ].any((value) => value.toLowerCase().contains(q));
  }
}

/// Reads the signed-in person's own bookings. Row level security limits the
/// rows to bookings they are part of.
class BookingHistoryRepository {
  static const int pageSize = 20;

  final SupabaseClient? _injectedClient;

  const BookingHistoryRepository({SupabaseClient? client})
    : _injectedClient = client;

  static const _columns =
      'service_request_id, client_id, worker_profile_id, status, agreed_price, '
      'service_notes, scheduled_at, created_at, requirements(title, location), ';

  /// Whether the signed-in person is the specialist of this booking.
  Future<bool> isWorkerOf(String bookingId) async {
    final client = _injectedClient ?? tryGetSupabaseClient();
    final uid = currentAppUserId();
    if (client == null || uid == null || !UuidUtil.isValidUuid(bookingId)) {
      return false;
    }
    try {
      final row = await client
          .from(DatabaseTables.serviceRequests)
          .select('client_id')
          .eq('service_request_id', bookingId)
          .maybeSingle();
      return row != null && row['client_id']?.toString() != uid;
    } catch (_) {
      return false;
    }
  }

  Future<List<BookingSummary>> fetchPage({
    required String userId,
    required BookingGroup group,
    required bool asWorker,
    int offset = 0,
  }) async {
    final client = _injectedClient ?? tryGetSupabaseClient();
    if (client == null) {
      throw const UserFacingException('Check your connection and try again.');
    }

    final String ownerColumn;
    final String ownerValue;
    if (asWorker) {
      final profile = await client
          .from(DatabaseTables.workerProfiles)
          .select('worker_profile_id')
          .eq('user_id', userId)
          .maybeSingle();
      final id = profile?['worker_profile_id']?.toString();
      if (id == null) return const [];
      ownerColumn = 'worker_profile_id';
      ownerValue = id;
    } else {
      ownerColumn = 'client_id';
      ownerValue = userId;
    }

    final rows = await client
        .from(DatabaseTables.serviceRequests)
        .select(
          asWorker
              ? '$_columns worker_profiles(title), users!client_id(full_name, avatar_url)'
              : '$_columns worker_profiles(user_id, title, expected_rate, users(full_name, avatar_url))',
        )
        .eq(ownerColumn, ownerValue)
        .inFilter('status', group.statuses)
        .order('created_at', ascending: false)
        .order('service_request_id', ascending: false)
        .range(offset, offset + pageSize - 1);

    return [
      for (final row in rows) BookingSummary.fromRow(row, asWorker: asWorker),
    ];
  }
}
