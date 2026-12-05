import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/constants/app_constants.dart';
import 'package:skavia/core/constants/database_tables.dart';
import 'package:skavia/features/app_update/data/models/app_release_model.dart';
import 'package:skavia/features/billing/presentation/screens/checkout_escrow_screen.dart';
import 'package:skavia/features/matching/domain/services/matching_scoring_engine.dart';

void main() {
  group('Stage F — Matching Scoring, Branding & Checkout Parity Tests', () {
    test(
      'MatchingScoringEngine ranks specialists with real required_skills overlap higher',
      () {
        final rawWorkers = <Map<String, dynamic>>[
          {
            'worker_profile_id': 'wp-mismatch',
            'user_id': 'u-mismatch',
            'full_name': 'Painter Worker',
            'location': 'Gulshan, Dhaka',
            'expected_rate': 1000.0,
            'rating_average': 4.8,
            'total_reviews': 12,
            'completed_jobs': 20,
            'years_experience': 6,
            'verification_status': 'Verified',
            'skills': ['Interior Wall Painting', 'Putty Polishing'],
          },
          {
            'worker_profile_id': 'wp-match',
            'user_id': 'u-match',
            'full_name': 'Electrical Specialist',
            'location': 'Gulshan, Dhaka',
            'expected_rate': 1000.0,
            'rating_average': 4.8,
            'total_reviews': 12,
            'completed_jobs': 20,
            'years_experience': 6,
            'verification_status': 'Verified',
            'skills': ['Circuit Breaker Installation', '3-Phase Wiring'],
          },
        ];

        final ranked = MatchingScoringEngine.rankCandidates(
          requirementId: 'req-123',
          requirementZone: 'Gulshan, Dhaka',
          clientBudget: 1500.0,
          rawWorkers: rawWorkers,
          requiredSkills: const ['Circuit Breaker Installation'],
        );

        expect(ranked, hasLength(2));
        expect(ranked.first.workerProfileId, 'wp-match');
        expect(ranked.first.skillScore, greaterThan(ranked.last.skillScore));
        expect(ranked.first.matchScore, greaterThan(ranked.last.matchScore));
      },
    );

    test(
      'AppConstants & AppUpdateSupportInfo honor 15% commission & honest defaults',
      () {
        expect(AppConstants.defaultPlatformFeePercent, 0.15);
        expect(AppConstants.supportHelpline, isEmpty);
        expect(AppConstants.supportEmail, 'timonbiswas33@gmail.com');

        const supportDefaults = AppUpdateSupportInfo();
        expect(supportDefaults.helpline, isEmpty);
        expect(supportDefaults.supportEmail, 'timonbiswas33@gmail.com');
      },
    );

    test('DatabaseTables includes Stage C-F completeness tables', () {
      expect(DatabaseTables.requirementAnalyses, 'requirement_analyses');
      expect(DatabaseTables.fileMetadata, 'file_metadata');
      expect(DatabaseTables.fcmTokens, 'fcm_tokens');
    });

    testWidgets(
      'CheckoutEscrowScreen renders cleanly without overflow in Light & Dark 320dp',
      (tester) async {
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(2.0),
              ),
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: mode,
                home: const CheckoutEscrowScreen(
                  title: 'AC Servicing & Filter Deep Clean',
                  amount: 1500.0,
                  projectId: 'proj-001',
                  milestoneId: 'ms-001',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
