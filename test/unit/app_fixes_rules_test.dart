import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/router/app_routes.dart';
import 'package:skavia/features/authentication/presentation/screens/role_selection_screen.dart';
import 'package:skavia/features/billing/data/datasources/transaction_history_datasource.dart';
import 'package:skavia/features/customer/domain/requirement_post_rules.dart';
import 'package:skavia/features/notifications/data/notification_link.dart';
import 'package:skavia/features/worker/domain/active_job_state.dart';

void main() {
  group('active job', () {
    test('an accepted booking is not started just because of the cache', () {
      expect(
        activeJobPhase(status: 'Accepted', onTheWay: false, cachedPhase: 2),
        1,
      );
      expect(activeJobPhase(status: 'Accepted', onTheWay: false), 0);
      expect(activeJobPhase(status: 'Accepted', onTheWay: true), 1);
      expect(activeJobPhase(status: 'In Progress', onTheWay: true), 2);
      expect(activeJobPhase(status: 'Completed', onTheWay: false), 3);
    });

    test('the specialist keeps 85 percent', () {
      expect(workerShare(1000), closeTo(850, 0.001));
    });
  });

  test('a new proposal opens the customer\'s own posts', () {
    expect(
      NotificationLink.routeFor('job_bid', '/live-job-feed'),
      AppRoutes.myRequirements,
    );
    expect(
      NotificationLink.routeFor('refund_issued', null),
      AppRoutes.transactionHistory,
    );
    expect(NotificationLink.routeFor('booking_update', ''), isNull);
  });

  test('post markers are kept out of the text people read', () {
    final parts = RequirementPostRules.splitDescription(
      '[img]https://example.com/a.jpg[/img]\nFix the fan',
    );
    expect(parts.text, 'Fix the fan');
    expect(parts.mediaUrl, 'https://example.com/a.jpg');
    expect(parts.marker, '[img]https://example.com/a.jpg[/img]');
    expect(RequirementPostRules.splitDescription('Plain').text, 'Plain');
    expect(RequirementPostRules.displayTitle('[Update] New shop'), 'New shop');
  });

  test('onboarding keeps the name already on the account', () {
    expect(onboardingFullName(storedName: 'Rina', providerName: 'r'), isNull);
    expect(
      onboardingFullName(storedName: 'SKAVIA User', providerName: 'Rina'),
      'Rina',
    );
    expect(onboardingFullName(), isNull);
  });

  test('cash jobs appear in history once, with no client surcharge', () {
    final entries = TransactionHistoryRemoteDataSource.cashEntries(
      [
        {
          'service_request_id': 'aaaaaaaa-1',
          'client_id': 'me',
          'agreed_price': 1000,
        },
        {'service_request_id': 'bbbbbbbb-2', 'client_id': 'me'},
      ],
      userId: 'me',
      settledBookingIds: {'bbbbbbbb-2'},
    );
    expect(entries, hasLength(1));
    expect(entries.single.totalAmount, 1000);
    expect(entries.single.platformFee, closeTo(150, 0.001));
    expect(entries.single.paymentMethod, 'Cash');
  });
}
