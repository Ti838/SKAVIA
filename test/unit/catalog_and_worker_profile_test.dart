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
import 'package:skavia/features/customer/data/datasources/catalog_remote_datasource.dart';
import 'package:skavia/features/customer/data/models/branch_model.dart';
import 'package:skavia/features/customer/data/models/category_model.dart';
import 'package:skavia/features/customer/data/models/service_model.dart';
import 'package:skavia/features/customer/data/models/specialist_search_result.dart';
import 'package:skavia/features/customer/presentation/controllers/catalog_controller.dart';
import 'package:skavia/features/customer/presentation/screens/category_catalog_screen.dart';
import 'package:skavia/features/customer/presentation/widgets/catalog_specialist_card.dart';
import 'package:skavia/features/worker/presentation/screens/availability_calendar_screen.dart';
import 'package:skavia/features/worker/presentation/screens/portfolio_management_screen.dart';
import 'package:skavia/features/worker/presentation/screens/worker_edit_profile_screen.dart';
import 'package:skavia/features/worker/presentation/screens/worker_profile_detail_screen.dart';
import 'package:skavia/features/worker/presentation/widgets/worker_skills_selector.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';

class _TestCatalogRemoteDataSource extends CatalogRemoteDataSource {
  @override
  Future<List<BranchModel>> getBranches() async => BranchModel.defaultBranches;

  @override
  Future<List<CategoryModel>> getCategories({String? branchId}) async {
    if (branchId == null || branchId.isEmpty || branchId == 'all') {
      return CategoryModel.defaultCategories;
    }
    return CategoryModel.defaultCategories
        .where((category) => category.branchId == branchId)
        .toList();
  }

  @override
  Future<List<ServiceModel>> getServices({
    String? categoryId,
    List<String>? allowedCategoryIds,
  }) async => const [];

  @override
  Future<List<SpecialistSearchResult>> searchSpecialists({
    String query = '',
    String? branchId,
    String? categoryId,
    String? workingArea,
    bool availableOnly = false,
    bool verifiedOnly = false,
    double minRating = 0.0,
    double? maxRate,
    int limit = 25,
  }) async => const [];
}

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

  group('Phase 2 — 8-Branch Catalog & Multi-Filter Search', () {
    test('defaultBranches exposes all 8 canonical SKAVIA branch codes', () {
      final codes = BranchModel.defaultBranches.map((b) => b.code).toSet();
      final ids = BranchModel.defaultBranches.map((b) => b.branchId).toSet();

      expect(BranchModel.defaultBranches.length, 8);
      expect(codes, {
        'HOME',
        'TECH',
        'AGRI',
        'LOGI',
        'DIGI',
        'BIZ',
        'CONS',
        'EVNT',
      });
      expect(ids.length, 8);
    });

    test('defaultCategories preserves 8 categories with branch mapping', () {
      expect(CategoryModel.defaultCategories.length, 8);
      for (final cat in CategoryModel.defaultCategories) {
        expect(cat.branchId, isNotNull);
        expect(cat.branchId, isNotEmpty);
        expect(cat.branchCode, isNotNull);
        expect(cat.branchCode, isNotEmpty);
      }
    });

    test(
      'CatalogController toggles viewMode, branch, and multi-filters cleanly',
      () async {
        final controller = CatalogController(
          dataSource: _TestCatalogRemoteDataSource(),
        );
        await controller.initCatalog();

        expect(controller.branches.length, 8);
        expect(controller.categories.length, 8);
        // The source has no service, so the workers are shown.
        expect(controller.viewMode, CatalogViewMode.specialists);
        expect(controller.hasActiveFilter, isFalse);

        await controller.setViewMode(CatalogViewMode.specialists);
        expect(controller.viewMode, CatalogViewMode.specialists);

        final techBranch = controller.branches.firstWhere(
          (b) => b.code == 'TECH',
        );
        await controller.filterByBranch(techBranch.branchId);
        expect(controller.selectedBranchId, techBranch.branchId);
        expect(controller.hasActiveFilter, isTrue);

        await controller.toggleAvailableOnly();
        await controller.toggleVerifiedOnly();
        await controller.toggleMinRatingFilter();
        await controller.toggleMaxRateFilter();
        await controller.setWorkingAreaFilter('Dhaka');

        expect(controller.availableOnly, isTrue);
        expect(controller.verifiedOnly, isTrue);
        expect(controller.minRating, greaterThan(0));
        expect(controller.maxRate, isNotNull);
        expect(controller.workingAreaFilter, 'Dhaka');

        controller.resetFilters();
        expect(controller.selectedBranchId, 'all');
        expect(controller.selectedCategoryId, 'all');
        expect(controller.availableOnly, isFalse);
        expect(controller.verifiedOnly, isFalse);
        expect(controller.minRating, 0.0);
        expect(controller.maxRate, isNull);
        expect(controller.workingAreaFilter, isNull);
        expect(controller.hasActiveFilter, isFalse);

        controller.dispose();
      },
    );
  });

  group('Phase 2 — Responsive 320dp + 2.0x TextScale Light & Dark Audits', () {
    testWidgets(
      'CategoryCatalogScreen switches to Specialists without overflow',
      (tester) async {
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            wrapScreen(const CategoryCatalogScreen(), mode),
          );
          await tester.pumpAndSettle();

          final specialistsTab = find.text('Specialists');
          expect(specialistsTab, findsOneWidget);
          await tester.ensureVisible(specialistsTab);
          await tester.pumpAndSettle();
          await tester.tap(specialistsTab);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );

    testWidgets(
      'CatalogSpecialistCard & WorkerSkillsSelector render cleanly in Light & Dark',
      (tester) async {
        const sampleSpecialist = SpecialistSearchResult(
          workerProfileId: 'wp-sample-1',
          userId: 'u-sample-1',
          fullName: 'Mahmudul Hasan Senior Electrical Specialist',
          title: 'Industrial 3-Phase & Solar Inverter Technician',
          workingArea: 'Gulshan, Banani, Dhanmondi, Dhaka',
          branchCode: 'TECH',
          expectedRate: 850,
          ratingAverage: 4.9,
          totalReviews: 42,
          experienceYears: 8,
          isVerified: true,
          isAvailable: true,
          skills: [
            '3-Phase Wiring',
            'Distribution Board',
            'Solar Hybrid',
            'Earthing',
          ],
        );

        String? toggledId;
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          toggledId = null;
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            wrapScreen(
              Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      CatalogSpecialistCard(
                        specialist: sampleSpecialist,
                        onTap: () {},
                      ),
                      const SizedBox(height: 12),
                      WorkerSkillsSelector(
                        availableSkills: const [
                          {'skill_id': 'sk-1', 'name': '3-Phase Wiring'},
                          {'skill_id': 'sk-2', 'name': 'Solar Hybrid'},
                        ],
                        selectedSkillIds: const {'sk-1'},
                        onToggleSkill: (id) => toggledId = id,
                      ),
                    ],
                  ),
                ),
              ),
              mode,
            ),
          );
          await tester.pumpAndSettle();

          final chipFinder = find.text('Solar Hybrid').last;
          await tester.ensureVisible(chipFinder);
          await tester.pumpAndSettle();
          await tester.tap(chipFinder);
          await tester.pump();
          expect(toggledId, 'sk-2');
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );

    testWidgets(
      'Worker Edit, Portfolio, Availability & Public Profile pass 320dp Light & Dark',
      (tester) async {
        final screens = [
          const WorkerEditProfileScreen(),
          const PortfolioManagementScreen(),
          const AvailabilityCalendarScreen(),
          const WorkerProfileDetailScreen(
            workerProfileId: 'wp_demo_1',
            name: 'Kamrul Islam',
            title: 'Master HVAC & Cooling Technician',
            rating: 4.85,
            reviewsCount: 31,
            experience: '7 years',
            location: 'Banani, Dhaka',
            hourlyRate: '৳ 750/hr',
            skills: ['Split AC Service', 'VRF Diagnostics', 'Chiller Line'],
            isVerified: true,
          ),
        ];

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;

          for (final screen in screens) {
            await tester.pumpWidget(wrapScreen(screen, mode));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });
}
