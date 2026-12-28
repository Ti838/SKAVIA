import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/core/constants/app_constants.dart';
import 'package:skavia/core/storage/local_cache_service.dart';
import 'package:skavia/features/navigation/data/models/dashboard_stats_models.dart';
import 'package:skavia/features/navigation/data/repositories/dashboard_repository.dart';
import 'package:skavia/features/navigation/presentation/widgets/role_switch_bottom_sheet.dart';
import 'package:skavia/shared/enums/app_role_mode.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalCacheService.instance.init();
  });

  group('Phase 2A — Organization vs Business active_mode persistence', () {
    test('1. Business Client switches to Worker and returns to business', () {
      const roles = AuthorizedRoleSummary(
        hasCustomer: true,
        hasEnterprise: true,
        hasWorker: true,
        customerType: 'Business Client',
      );
      expect(roles.persistenceModeFor(AppRoleMode.worker), 'worker');
      expect(roles.persistenceModeFor(AppRoleMode.enterprise), 'business');
    });

    test('2 & 3. Organization switches to Worker and returns to organization without becoming business', () {
      const roles = AuthorizedRoleSummary(
        hasCustomer: true,
        hasEnterprise: true,
        hasWorker: true,
        customerType: 'Organization',
      );
      expect(roles.persistenceModeFor(AppRoleMode.worker), 'worker');
      final enterpriseMode = roles.persistenceModeFor(AppRoleMode.enterprise);
      expect(enterpriseMode, 'organization');
      expect(enterpriseMode, isNot('business'));

      // Even if AuthorizedRoleSummary.customerType is null before load completes,
      // fallbackCustomerType preserves organization.
      const unhydratedRoles = AuthorizedRoleSummary(
        hasCustomer: true,
        hasEnterprise: true,
        hasWorker: true,
      );
      expect(
        unhydratedRoles.persistenceModeFor(
          AppRoleMode.enterprise,
          fallbackCustomerType: 'Organization',
        ),
        'organization',
      );
    });

    test('4 & 5. Individual Customer and Worker mode persistence remain unaffected', () {
      const roles = AuthorizedRoleSummary(
        hasCustomer: true,
        hasEnterprise: false,
        hasWorker: true,
        customerType: 'Individual',
      );
      expect(roles.persistenceModeFor(AppRoleMode.customer), 'customer');
      expect(roles.persistenceModeFor(AppRoleMode.worker), 'worker');
    });

    test('6. DashboardRepository.updateActiveMode persists organization and restart resolves AppRoleMode', () async {
      final repo = DashboardRepository();
      const uid = 'org-user-123';

      await repo.updateActiveMode(uid, 'worker');
      expect(
        LocalCacheService.instance.get('${AppConstants.userModeStorageKey}_$uid'),
        'worker',
      );

      await repo.updateActiveMode(uid, 'organization');
      final persisted = LocalCacheService.instance
          .get('${AppConstants.userModeStorageKey}_$uid')
          ?.toString();
      expect(persisted, 'organization');
      expect(
        AuthorizedRoleSummary.resolveAppRoleMode(persisted),
        AppRoleMode.enterprise,
      );
      expect(
        AuthorizedRoleSummary.resolveAppRoleMode('business'),
        AppRoleMode.enterprise,
      );
      expect(
        AuthorizedRoleSummary.resolveAppRoleMode('enterprise'),
        AppRoleMode.enterprise,
      );
      expect(
        AuthorizedRoleSummary.resolveAppRoleMode('worker'),
        AppRoleMode.worker,
      );
      expect(
        AuthorizedRoleSummary.resolveAppRoleMode('customer'),
        AppRoleMode.customer,
      );
      expect(
        AuthorizedRoleSummary.resolveAppRoleMode('client'),
        AppRoleMode.customer,
      );
    });

    testWidgets('7. Unauthorized mode switching remains blocked and routes to setup', (tester) async {
      AppRoleMode? switchedTo;
      AppRoleMode? setupRequestedFor;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoleSwitchBottomSheet(
              currentMode: AppRoleMode.customer,
              authorizedModes: const {AppRoleMode.customer},
              onRoleSelected: (m) => switchedTo = m,
              onSetupRole: (m) => setupRequestedFor = m,
            ),
          ),
        ),
      );

      // Tap the Specialist / Worker card when worker is NOT authorized
      await tester.tap(find.byIcon(Icons.handyman_outlined));
      await tester.pump();

      expect(switchedTo, isNull);
      expect(setupRequestedFor, AppRoleMode.worker);
    });
  });
}
