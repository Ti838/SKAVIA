import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/router/app_routes.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/services/app_language_service.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';
import 'package:skavia/core/utils/user_error_text.dart';
import 'package:skavia/features/customer/data/repositories/booking_history_repository.dart';
import 'package:skavia/features/customer/presentation/screens/my_bookings_screen.dart';
import 'package:skavia/features/notifications/data/notification_link.dart';
import 'package:skavia/features/profile/presentation/screens/change_password_screen.dart';
import 'package:skavia/shared/widgets/app_button.dart';

BookingSummary booking(
  String id,
  String status, {
  String title = 'AC repair',
}) => BookingSummary(
  id: id,
  status: status,
  title: title,
  otherPartyName: 'Rahim Uddin',
  workerProfileId: 'wp-1',
  tradeTitle: 'AC technician',
  location: 'House 12, Road 5, Dhanmondi, Dhaka',
  agreedPrice: 1500,
  hourlyRate: 400,
  scheduledAt: DateTime(2026, 12, 26, 15),
);

void main() {
  tearDown(() => AppLanguageService.localeNotifier.value = 'en');

  Future<List<RouteSettings>> pump(
    WidgetTester tester,
    Widget home, {
    double textScale = 1,
  }) async {
    final opened = <RouteSettings>[];
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.lightTheme,
        locale: Locale(AppLanguageService.localeNotifier.value),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
        onGenerateRoute: (settings) {
          opened.add(settings);
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const Scaffold(),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  test('reads a row from the customer and the specialist side', () {
    final row = {
      'service_request_id': 'sr-1',
      'client_id': 'client-1',
      'worker_profile_id': 'wp-1',
      'status': 'Completed',
      'agreed_price': 1200,
      'scheduled_at': 'not a date',
      'requirements': null,
      'worker_profiles': {
        'user_id': 'worker-1',
        'title': 'Electrician',
        'expected_rate': 350,
        'users': {'full_name': 'Karim'},
      },
      'users': {'full_name': 'Nadia'},
    };
    final asCustomer = BookingSummary.fromRow(row, asWorker: false);
    expect(asCustomer.otherPartyName, 'Karim');
    expect(asCustomer.otherPartyId, 'worker-1');
    expect(asCustomer.title, 'Electrician');
    expect(asCustomer.scheduledAt, isNull);
    final asWorker = BookingSummary.fromRow(row, asWorker: true);
    expect(asWorker.otherPartyName, 'Nadia');
    expect(asWorker.otherPartyId, 'client-1');
  });

  test('every booking status belongs to exactly one list', () {
    final all = BookingGroup.values.expand((g) => g.statuses).toList();
    expect(all.toSet().length, all.length);
    expect(
      all,
      containsAll([
        'Requested',
        'AwaitingPayment',
        'Accepted',
        'In Progress',
        'Completed',
        'Cancelled',
        'Canceled',
        'Rejected',
      ]),
    );
  });

  testWidgets('shows bookings, searches, and books again', (tester) async {
    final opened = await pump(
      tester,
      MyBookingsScreen(
        loader: (group, offset) async => switch (group) {
          BookingGroup.active => [
            booking('1', 'Requested'),
            booking('2', 'AwaitingPayment', title: 'Water pump'),
          ],
          BookingGroup.completed => [booking('3', 'Completed')],
          BookingGroup.cancelled => const [],
        },
      ),
    );
    expect(find.text('AC repair'), findsOneWidget);
    expect(find.text('Water pump'), findsOneWidget);
    expect(find.text('Awaiting payment'), findsOneWidget);
    expect(find.text('Book again'), findsNothing);

    await tester.enterText(find.byType(TextField), 'pump');
    await tester.pumpAndSettle();
    expect(find.text('AC repair'), findsNothing);
    expect(find.text('Water pump'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');

    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Book again'));
    await tester.pumpAndSettle();
    expect(opened.single.name, AppRoutes.bookingConfirmation);
    expect((opened.single.arguments! as Map)['workerProfileId'], 'wp-1');
  });

  testWidgets('an empty list says so and offers a next step', (tester) async {
    final opened = await pump(
      tester,
      MyBookingsScreen(loader: (_, _) async => const []),
    );
    expect(find.text('No active bookings'), findsOneWidget);
    await tester.tap(find.text('Browse services'));
    await tester.pumpAndSettle();
    expect(opened.single.name, AppRoutes.categoryCatalog);
  });

  testWidgets('a failed load can be retried', (tester) async {
    var calls = 0;
    await pump(
      tester,
      MyBookingsScreen(
        loader: (_, _) async {
          if (calls++ == 0) throw const UserFacingException('No connection');
          return [booking('1', 'Accepted')];
        },
      ),
    );
    expect(find.text('No connection'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('AC repair'), findsOneWidget);
  });

  testWidgets('older bookings load on request', (tester) async {
    const size = BookingHistoryRepository.pageSize;
    await pump(
      tester,
      MyBookingsScreen(
        loader: (group, offset) async => offset == 0
            ? [for (var i = 0; i < size; i++) booking('$i', 'Requested')]
            : [booking('old', 'Requested', title: 'Oldest one')],
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Load older'),
      400,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Load older'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Oldest one'),
      400,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Oldest one'), findsOneWidget);
    expect(find.text('Load older'), findsNothing);
  });

  for (final lang in ['en', 'bn']) {
    testWidgets('fits a small phone with large text ($lang)', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AppLanguageService.localeNotifier.value = lang;
      for (final asWorker in [false, true]) {
        await pump(
          tester,
          MyBookingsScreen(
            key: UniqueKey(),
            asWorker: asWorker,
            loader: (group, _) async => [booking('1', group.statuses.first)],
          ),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
      }
      await pump(tester, const ChangePasswordScreen(), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new password is checked before it is sent', (tester) async {
    await pump(tester, const ChangePasswordScreen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'old-password');
    await tester.enterText(fields.at(1), 'short');
    await tester.enterText(fields.at(2), 'different');
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('The two passwords do not match'), findsOneWidget);
  });

  test('database notifications lead somewhere', () {
    expect(
      NotificationLink.forType('booking_requested').route,
      AppRoutes.incomingRequests,
    );
    expect(NotificationLink.forType('booking_update').category, 'booking');
    expect(
      NotificationLink.forType('escrow_released').route,
      AppRoutes.workerEarnings,
    );
    expect(NotificationLink.forType('birthday').category, 'birthday');
  });
}
