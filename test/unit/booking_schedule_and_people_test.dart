import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/router/app_routes.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/services/app_language_service.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';
import 'package:skavia/core/utils/user_error_text.dart';
import 'package:skavia/features/chat/data/datasources/user_blocks_datasource.dart';
import 'package:skavia/features/customer/data/datasources/booking_schedule_datasource.dart';
import 'package:skavia/features/customer/data/datasources/saved_workers_datasource.dart';
import 'package:skavia/features/customer/presentation/screens/saved_workers_screen.dart';
import 'package:skavia/features/customer/presentation/widgets/booking_schedule_card.dart';
import 'package:skavia/features/profile/presentation/screens/blocked_users_screen.dart';

class _Schedule extends BookingScheduleDataSource {
  BookingSchedule schedule;
  Object? error;
  final calls = <String>[];

  _Schedule(this.schedule);

  @override
  Future<BookingSchedule?> fetch(String bookingId) async => schedule;

  @override
  Future<bool> propose(String bookingId, DateTime time) async {
    if (error != null) throw error!;
    calls.add('propose');
    return false;
  }

  @override
  Future<void> respond(String proposalId, String action) async {
    if (error != null) throw error!;
    calls.add('$proposalId:$action');
    schedule = BookingSchedule(
      status: schedule.status,
      scheduledAt: schedule.scheduledAt,
    );
  }
}

class _Saved extends SavedWorkersDataSource {
  final ids = {'a', 'b'};

  @override
  Future<void> setSaved(String id, bool saved) async =>
      saved ? ids.add(id) : ids.remove(id);

  @override
  Future<List<SavedWorker>> fetchAll() async => [
    for (final id in ids)
      SavedWorker(
        workerProfileId: id,
        name: 'Worker $id',
        title: 'Senior air conditioning technician',
        area: 'Gulshan, Banani & Baridhara',
        hourlyRate: 450,
      ),
  ];
}

class _Blocks extends UserBlocksDataSource {
  final people = [const BlockedUser(id: 'x', name: 'Karim')];

  @override
  Future<void> setBlocked(String id, bool blocked) async =>
      people.removeWhere((p) => p.id == id);

  @override
  Future<List<BlockedUser>> fetchAll() async => List.of(people);
}

void main() {
  tearDown(() => AppLanguageService.localeNotifier.value = 'en');

  final at = DateTime(2026, 12, 28, 10);
  RescheduleProposal proposal({required bool mine}) => RescheduleProposal(
    id: 'p1',
    proposedAt: DateTime(2026, 12, 30, 15),
    isMine: mine,
  );

  Future<List<RouteSettings>> pump(
    WidgetTester tester,
    Widget home, {
    double scale = 1,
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
              .copyWith(textScaler: TextScaler.linear(scale)),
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

  Widget card(_Schedule source) => Scaffold(
    body: SingleChildScrollView(
      child: BookingScheduleCard(bookingId: 'b', dataSource: source),
    ),
  );

  testWidgets('the other person can accept a proposed time', (tester) async {
    final source = _Schedule(
      BookingSchedule(
        status: 'Accepted',
        scheduledAt: at,
        pending: proposal(mine: false),
      ),
    );
    await pump(tester, card(source));
    expect(find.text('Mon, 28 Dec, 10:00 AM'), findsOneWidget);
    expect(find.text('Change time'), findsNothing);
    expect(find.text('Withdraw'), findsNothing);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(source.calls, ['p1:accept']);
    expect(find.text('Change time'), findsOneWidget);
  });

  testWidgets('the person who asked can only withdraw', (tester) async {
    final source = _Schedule(
      BookingSchedule(
        status: 'Accepted',
        scheduledAt: at,
        pending: proposal(mine: true),
      ),
    );
    await pump(tester, card(source));
    expect(find.text('Accept'), findsNothing);
    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();
    expect(source.calls, ['p1:withdraw']);
  });

  testWidgets('the time is fixed once work has started', (tester) async {
    for (final status in ['In Progress', 'Completed', 'Cancelled']) {
      await pump(
        tester,
        card(_Schedule(BookingSchedule(status: status, scheduledAt: at))),
      );
      expect(find.text('Change time'), findsNothing);
    }
  });

  testWidgets('a refusal from the server is explained in Bengali', (
    tester,
  ) async {
    AppLanguageService.localeNotifier.value = 'bn';
    final source = _Schedule(
      BookingSchedule(status: 'Accepted', pending: proposal(mine: false)),
    )..error = const UserFacingException('The proposed time has passed.');
    await pump(tester, card(source));
    await tester.tap(find.text('রাজি আছি'));
    await tester.pumpAndSettle();
    expect(find.text('চাওয়া সময়টি পার হয়ে গেছে।'), findsOneWidget);
  });

  testWidgets('saved specialists open, are removed and come back', (
    tester,
  ) async {
    final source = _Saved();
    final opened = await pump(tester, SavedWorkersScreen(dataSource: source));
    await tester.tap(find.byTooltip('Remove from saved').first);
    await tester.pumpAndSettle();
    expect(source.ids, {'b'});
    expect(find.text('Worker a'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(source.ids, {'a', 'b'});
    await tester.tap(find.text('Worker b'));
    await tester.pumpAndSettle();
    expect(opened.single.name, AppRoutes.workerProfile);
    // The profile reads the price back out of this text.
    expect((opened.single.arguments! as Map)['hourlyRate'], contains('450'));
  });

  testWidgets('a blocked person can be unblocked', (tester) async {
    await pump(tester, BlockedUsersScreen(dataSource: _Blocks()));
    expect(find.text('Karim'), findsOneWidget);
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(find.text('No one is blocked'), findsOneWidget);
  });

  for (final lang in ['en', 'bn']) {
    testWidgets('everything fits a small phone with large text ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AppLanguageService.localeNotifier.value = lang;
      for (final screen in <Widget>[
        SavedWorkersScreen(dataSource: _Saved()),
        BlockedUsersScreen(dataSource: _Blocks()),
        for (final mine in [true, false])
          card(
            _Schedule(
              BookingSchedule(
                status: 'Accepted',
                scheduledAt: at,
                pending: proposal(mine: mine),
              ),
            ),
          ),
      ]) {
        await pump(tester, screen, scale: 2);
        expect(tester.takeException(), isNull, reason: '$screen');
      }
    });
  }
}
