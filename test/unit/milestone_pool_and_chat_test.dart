import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/router/app_router.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/network/network_connectivity_service.dart';
import 'package:skavia/core/services/app_language_service.dart';
import 'package:skavia/core/services/app_theme_service.dart';
import 'package:skavia/core/services/sound_haptic_preferences.dart';
import 'package:skavia/core/storage/local_cache_service.dart';
import 'package:skavia/features/chat/data/models/chat_message_model.dart';
import 'package:skavia/features/chat/presentation/widgets/chat_input_bar.dart';
import 'package:skavia/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:skavia/features/team_project/data/datasources/project_remote_datasource.dart';
import 'package:skavia/features/team_project/presentation/widgets/project_tasks_tab_view.dart';
import 'package:skavia/features/team_project/presentation/widgets/team_member_tile.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppThemeService.init(prefs: prefs);
    await AppLanguageService.init(prefs: prefs);
    await SoundHapticPreferences.instance.init(prefs: prefs);
    await LocalCacheService.instance.init(prefs: prefs);
    AppThemeService.setThemeMode(ThemeMode.light);
    AppLanguageService.setLanguage('en');
    NetworkConnectivityService.instance.setManualState(
      NetworkQualityState.online,
    );
  });

  Widget wrapScreen(
    Widget screen,
    ThemeMode mode, {
    Size size = const Size(320, 568),
    double textScale = 2.0,
  }) {
    return MaterialApp(
      key: ValueKey(mode),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateRoute: AppRouter.onGenerateRoute,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: screen,
      ),
    );
  }

  group('Phase 4 — Milestone 15%/85% Split & Offline Safety', () {
    test(
      'computeMilestoneSplit enforces 15% SKAVIA commission and 85% pool',
      () {
        final split = ProjectRemoteDataSource.computeMilestoneSplit(20000);
        expect(split['gross_amount'], 20000.0);
        expect(split['skavia_commission'], 3000.0);
        expect(split['worker_pool_amount'], 17000.0);
        expect(
          split['skavia_commission']! + split['worker_pool_amount']!,
          20000.0,
        );
      },
    );

    test(
      'approveAndReleaseMilestone fails closed when Supabase is offline',
      () async {
        final ds = ProjectRemoteDataSource();
        final res = await ds.approveAndReleaseMilestone(
          '00000000-0000-4000-8000-000000000001',
        );
        expect(res['success'], isFalse);
        expect(res['error'], isNotNull);
      },
    );
  });

  group('Phase 4 — 320dp + 2.0x TextScale Light & Dark Audits', () {
    testWidgets(
      'Milestones tab actions & TeamMemberTile pool share render without overflow',
      (tester) async {
        String? approvedId;
        String? fundedId;

        final milestones = [
          {
            'milestone_id': 'ms-1',
            'sequence_no': 1,
            'title': 'Electrical Conduit & Main Panel',
            'gross_amount': 10000,
            'skavia_commission': 1500,
            'worker_pool_amount': 8500,
            'status': 'EscrowHeld',
          },
          {
            'milestone_id': 'ms-2',
            'sequence_no': 2,
            'title': 'Final Load Testing & Signoff',
            'gross_amount': 10000,
            'skavia_commission': 1500,
            'worker_pool_amount': 8500,
            'status': 'Pending',
          },
        ];

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          approvedId = null;
          fundedId = null;
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            wrapScreen(
              const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(12),
                  child: TeamMemberTile(
                    member: {
                      'name': 'Ariful Islam Senior Tech',
                      'role': 'Team Lead Electrical',
                      'isLeader': true,
                      'allocationType': 'PERCENTAGE',
                      'allocationValue': 60,
                    },
                  ),
                ),
              ),
              mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('60% pool'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            wrapScreen(
              Scaffold(
                body: SafeArea(
                  child: ProjectTasksTabView(
                    tasks: const [],
                    milestones: milestones,
                    selectedTaskFilter: 2,
                    onFilterChanged: (_) {},
                    onToggleTaskStatus: (_) {},
                    onAddTask: () {},
                    onFundMilestoneItem: (m) =>
                        fundedId = m['milestone_id']?.toString(),
                    onApproveMilestone: (id) => approvedId = id,
                    onAddMilestone: () {},
                  ),
                ),
              ),
              mode,
            ),
          );
          await tester.pumpAndSettle();

          final approveBtn = find.text('Approve & Release');
          expect(approveBtn, findsOneWidget);
          await tester.ensureVisible(approveBtn);
          await tester.pumpAndSettle();
          await tester.tap(approveBtn);
          await tester.pump();
          expect(approvedId, 'ms-1');

          final scrollable = find.byType(Scrollable).last;
          await tester.scrollUntilVisible(
            find.text('Fund Escrow'),
            120,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Fund Escrow'));
          await tester.pump();
          expect(fundedId, 'ms-2');

          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );

    testWidgets(
      'ChatInputBar attach button and ChatMessageBubble attachment render cleanly',
      (tester) async {
        final ctrl = TextEditingController();
        addTearDown(ctrl.dispose);
        var attached = false;

        final msg = ChatMessageModel(
          messageId: 'm-1',
          conversationId: 'c-1',
          senderId: 'u-1',
          messageText: 'Site wiring panel photo attached',
          attachmentUrl: 'https://example.com/nonexistent-test-image.jpg',
          isRead: true,
          createdAt: DateTime(2026, 12, 4, 15, 30),
        );

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          attached = false;
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            wrapScreen(
              Scaffold(
                body: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          ChatMessageBubble(
                            message: msg,
                            isMe: true,
                            timeFormat: DateFormat('hh:mm a'),
                          ),
                        ],
                      ),
                    ),
                    ChatInputBar(
                      controller: ctrl,
                      isSending: false,
                      onSend: () {},
                      onAttach: () => attached = true,
                    ),
                  ],
                ),
              ),
              mode,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byTooltip('Attach Photo'));
          await tester.pump();
          expect(attached, isTrue);
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });
}
