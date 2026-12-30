import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/router/app_routes.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/utils/booking_notes.dart';
import 'package:skavia/features/customer/data/repositories/booking_history_repository.dart';
import 'package:skavia/features/notifications/data/notification_link.dart';
import 'package:skavia/features/reviews/data/datasources/complaint_remote_datasource.dart';
import 'package:skavia/features/worker/presentation/widgets/incoming_request_card.dart';

void main() {
  test('a direct booking shows the address the customer typed', () {
    final both = splitBookingNotes('Addr:House 1, Mirpur | Notes:Fan broken');
    expect(both.address, 'House 1, Mirpur');
    expect(both.notes, 'Fan broken');
    expect(splitBookingNotes('Addr:House 1').address, 'House 1');
    expect(splitBookingNotes('Accepted Bid for AC').address, '');

    final booking = BookingSummary.fromRow(const {
      'service_request_id': 's1',
      'service_notes': 'Addr:House 1, Mirpur | Notes:Fan broken',
    }, asWorker: true);
    expect(booking.location, 'House 1, Mirpur');
    expect(booking.notes, 'Fan broken');
  });

  test('no stored notification type is a dead tap', () {
    for (final type in const [
      'booking_quote',
      'job_completed',
      'quote_accepted',
    ]) {
      expect(NotificationLink.forType(type).category, 'booking', reason: type);
    }
    final routes = {
      'project_update': AppRoutes.projectDashboard,
      'support_ticket_update': AppRoutes.submitComplaint,
      'complaint_update': AppRoutes.submitComplaint,
      'verification_update': AppRoutes.nidVerification,
      'bid_declined': AppRoutes.liveJobFeed,
      'payout_disbursed': AppRoutes.workerEarnings,
      'commission_received': AppRoutes.workerEarnings,
      'payment_received': AppRoutes.workerEarnings,
    };
    for (final entry in routes.entries) {
      expect(
        NotificationLink.forType(entry.key).route,
        entry.value,
        reason: entry.key,
      );
    }
  });

  test('a ticket shows the newest reply from SKAVIA', () {
    final reply = ComplaintRemoteDataSource.latestReply(const {
      'ticket_messages': [
        {'sender_id': 'me', 'body': 'help', 'created_at': '1'},
        {'sender_id': 'staff', 'body': 'second', 'created_at': '3'},
        {'sender_id': 'staff', 'body': 'first', 'created_at': '2'},
        {
          'sender_id': 'staff',
          'body': 'private',
          'is_internal_note': true,
          'created_at': '4',
        },
      ],
    }, 'me');
    expect(reply, 'second');
    expect(ComplaintRemoteDataSource.latestReply(const {}, 'me'), isNull);
  });

  testWidgets('a specialist can give up a job that waits for payment', (
    tester,
  ) async {
    var cancelled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequestCard(
              request: const {'status': 'AwaitingPayment'},
              onAccept: () {},
              onDecline: () {},
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Cancel this job'));
    expect(cancelled, isTrue);
    expect(find.text('Accept Job'), findsNothing);
  });
}
