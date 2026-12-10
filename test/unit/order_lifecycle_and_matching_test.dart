import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/router/app_router.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/network/network_connectivity_service.dart';
import 'package:skavia/core/services/app_language_service.dart';
import 'package:skavia/core/services/app_theme_service.dart';
import 'package:skavia/core/services/sound_haptic_preferences.dart';
import 'package:skavia/core/storage/local_cache_service.dart';
import 'package:skavia/features/customer/data/datasources/customer_remote_datasource.dart';
import 'package:skavia/features/customer/domain/entities/requirement_entity.dart';
import 'package:skavia/features/customer/presentation/screens/booking_timeline_screen.dart';
import 'package:skavia/features/customer/presentation/screens/post_requirement_screen.dart';
import 'package:skavia/features/customer/presentation/widgets/candidate_match_card.dart';
import 'package:skavia/features/customer/presentation/widgets/my_requirements_sheet.dart';
import 'package:skavia/features/matching/domain/entities/match_result_entity.dart';
import 'package:skavia/features/matching/domain/services/matching_scoring_engine.dart';
import 'package:skavia/features/worker/data/datasources/worker_remote_datasource.dart';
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

  group('Phase 3 — Requirement Entity, Experience Matching & Fail-Closed RPCs', () {
    test(
      'RequirementEntity copyWith preserves attachments, urgency and dates',
      () {
        final now = DateTime(2026, 12, 4);
        final req = RequirementEntity(
          requirementId: 'req-123',
          clientId: 'client-1',
          title: '3-Phase DB Replacement',
          description: 'Replace faulty MCCB panel in Banani',
          categoryId: 'cat_electrical',
          location: 'Banani, Dhaka',
          budget: 4500,
          urgency: 'High',
          requiredDate: now,
          createdAt: now,
          attachmentUrls: const ['https://example.com/panel.jpg'],
        );

        final updated = req.copyWith(
          budget: 5200,
          attachmentUrls: const [
            'https://example.com/panel.jpg',
            'https://example.com/diagram.jpg',
          ],
        );

        expect(updated.budget, 5200);
        expect(updated.urgency, 'High');
        expect(updated.attachmentUrls.length, 2);
      },
    );

    test(
      'MatchingScoringEngine honors Experience weight and breaks ties cleanly',
      () {
        final juniorScore = MatchingScoringEngine.evaluateExperienceScore(
          yearsExperience: 1,
          completedJobs: 2,
        );
        final seniorScore = MatchingScoringEngine.evaluateExperienceScore(
          yearsExperience: 10,
          completedJobs: 30,
        );
        expect(seniorScore, 100.0);
        expect(juniorScore, lessThan(seniorScore));

        // 5-factor formula: (100*0.35)+(80*0.25)+(80*0.15)+(100*0.15)+(50*0.10) = 35+20+12+15+5 = 87.0
        final blended = MatchingScoringEngine.calculateTotalScore(
          skillScore: 100,
          locationScore: 80,
          ratingScore: 80,
          rateScore: 100,
          experienceScore: 50,
        );
        expect(blended, 87.0);

        final ranked = MatchingScoringEngine.rankCandidates(
          requirementId: 'req-exp-1',
          requirementZone: 'Gulshan, Dhaka',
          clientBudget: 1000,
          rawWorkers: [
            {
              'worker_profile_id': 'w-junior',
              'full_name': 'Junior Specialist',
              'location': 'Gulshan, Dhaka',
              'expected_rate': 900.0,
              'rating_average': 4.8,
              'total_reviews': 5,
              'completed_jobs': 3,
              'years_experience': 1,
              'verification_status': 'Verified',
            },
            {
              'worker_profile_id': 'w-senior',
              'full_name': 'Senior Specialist',
              'location': 'Gulshan, Dhaka',
              'expected_rate': 900.0,
              'rating_average': 4.8,
              'total_reviews': 5,
              'completed_jobs': 28,
              'years_experience': 9,
              'verification_status': 'Verified',
            },
          ],
        );

        expect(ranked.first.workerName, 'Senior Specialist');
        expect(ranked.first.yearsExperience, 9);
        expect(
          ranked.first.experienceScore,
          greaterThan(ranked.last.experienceScore),
        );
        expect(ranked.first.matchScore, greaterThan(ranked.last.matchScore));
      },
    );

    test(
      'Booking transition and refund RPC wrappers fail closed when offline',
      () async {
        final workerRemote = WorkerRemoteDataSource();
        final customerRemote = CustomerRemoteDataSource();

        final workerRes = await workerRemote.transitionBookingStatus(
          serviceRequestId: '00000000-0000-4000-8000-000000000001',
          newStatus: 'Accepted',
        );
        final custCancelRes = await customerRemote.transitionBookingStatus(
          serviceRequestId: '00000000-0000-4000-8000-000000000001',
          newStatus: 'Cancelled',
          reason: 'Schedule changed',
        );
        final refundRes = await customerRemote.requestBookingRefund(
          serviceRequestId: '00000000-0000-4000-8000-000000000001',
          reason: 'Cancelled before arrival',
        );

        expect(workerRes['success'], isFalse);
        expect(custCancelRes['success'], isFalse);
        expect(refundRes['success'], isFalse);
      },
    );
  });

  group('Phase 3 — 320dp + 2.0x TextScale Light & Dark Audits', () {
    testWidgets(
      'PostRequirementScreen (Edit Mode), CandidateMatchCard & MyRequirementsSheet render without overflow',
      (tester) async {
        final editReq = RequirementEntity(
          requirementId: 'req-edit-1',
          clientId: 'client-1',
          title: 'Replace Main Breaker Box',
          description:
              'Need heavy-duty breaker replacement and earthing check.',
          categoryId: 'cat_electrical',
          location: 'Gulshan, Dhaka',
          budget: 3500,
          urgency: 'High',
          createdAt: DateTime(2026, 12, 4),
          attachmentUrls: const ['https://example.com/board.jpg'],
        );

        const matchCandidate = MatchResultEntity(
          matchId: 'm-1',
          requirementId: 'req-edit-1',
          workerProfileId: 'wp-1',
          matchScore: 93.5,
          rankPosition: 1,
          skillScore: 95,
          distanceScore: 100,
          ratingScore: 96,
          rateScore: 100,
          experienceScore: 88,
          workerName: 'Tariqul Islam Master Electrician',
          tradeTitle: 'Industrial & Residential Electrical',
          location: 'Gulshan, Dhaka',
          hourlyRate: 700,
          rating: 4.8,
          completedJobs: 24,
          yearsExperience: 8,
          isVerified: true,
        );

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            wrapScreen(
              PostRequirementScreen(existingRequirement: editReq),
              mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Save Changes'), findsOneWidget);
          expect(find.text('Saved Photo 1'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            wrapScreen(
              Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const CandidateMatchCard(
                        candidate: matchCandidate,
                        requirementTitle: 'Replace Main Breaker Box',
                        requirementZone: 'Gulshan, Dhaka',
                      ),
                    ],
                  ),
                ),
              ),
              mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('Experience'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            wrapScreen(
              const Scaffold(body: MyRequirementsSheet(clientId: 'client-1')),
              mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.textContaining('Could not load your requirements'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );

    testWidgets(
      'BookingTimelineScreen opens CancelBookingSheet and confirms cancellation cleanly',
      (tester) async {
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            wrapScreen(
              BookingTimelineScreen(
                key: ValueKey(mode),
                requestId: 'sample-booking-1',
                jobTitle: 'Switchboard Maintenance',
                workerName: 'Habib Rahman',
                tradeTitle: 'Electrical Specialist',
                scheduledSlot: 'Today, 04:00 PM',
                totalPrice: 1200,
                jobOtp: '4829',
                address: 'Banani Road 11, Dhaka',
              ),
              mode,
            ),
          );
          await tester.pumpAndSettle();

          final cancelBtn = find.text('Cancel Booking');
          await tester.ensureVisible(cancelBtn);
          await tester.pumpAndSettle();
          await tester.tap(cancelBtn);
          await tester.pumpAndSettle();

          expect(find.text('Cancel Booking & Refund'), findsOneWidget);
          final confirmBtn = find.text('Confirm Cancellation');
          await tester.ensureVisible(confirmBtn);
          await tester.pumpAndSettle();
          await tester.tap(confirmBtn);
          await tester.pumpAndSettle();

          expect(find.text('Booking Cancelled'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });
}
