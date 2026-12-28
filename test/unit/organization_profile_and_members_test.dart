import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/features/customer/data/datasources/organization_remote_datasource.dart';
import 'package:skavia/features/customer/presentation/widgets/business_dashboard_view.dart';
import 'package:skavia/features/customer/presentation/widgets/organization_profile_sheet.dart';
import 'package:skavia/features/navigation/data/models/dashboard_stats_models.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';

class _FakeOrgDataSource extends OrganizationRemoteDataSource {
  final OrganizationProfileRecord? record;
  _FakeOrgDataSource(this.record);

  @override
  Future<OrganizationProfileRecord?> fetchMyOrganization(String userId) async =>
      record;
}

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('Organization Profile & Members (FR-B05)', () {
    test('OrganizationRemoteDataSource fails closed when offline', () async {
      final ds = OrganizationRemoteDataSource();
      expect(await ds.fetchMyOrganization('user-1'), isNull);
      expect(
        await ds.saveOrganizationProfile(userId: 'user-1', name: 'Acme Org'),
        isFalse,
      );
    });

    testWidgets(
      'BusinessDashboardView shows Organization action only for Organization accounts',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            BusinessDashboardView(
              stats: const DashboardBusinessStats(
                customerType: 'Business Client',
                companyName: 'Solo Biz',
              ),
              currentLocationZone: 'Gulshan',
              onSelectServicesTab: () {},
              onOpenProjectsTab: () {},
            ),
          ),
        );
        expect(find.byIcon(Icons.apartment_rounded), findsNothing);

        await tester.pumpWidget(
          _wrap(
            BusinessDashboardView(
              stats: const DashboardBusinessStats(
                customerType: 'Organization',
                companyName: 'BRAC Tech',
              ),
              currentLocationZone: 'Mohakhali',
              onSelectServicesTab: () {},
              onOpenProjectsTab: () {},
            ),
          ),
        );
        expect(find.byIcon(Icons.apartment_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'OrganizationProfileSheet renders cleanly at 320dp in Light & Dark modes',
      (tester) async {
        const fakeRecord = OrganizationProfileRecord(
          organizationId: 'org-1',
          ownerUserId: 'owner-1',
          name: 'SKAVIA Partner Org',
          verificationStatus: 'Verified',
          members: [
            OrganizationMemberRecord(
              memberId: 'm-1',
              userId: 'owner-1',
              orgRole: 'Owner',
              status: 'Active',
              fullName: 'Tariq Islam',
              email: 'tariq@example.com',
            ),
            OrganizationMemberRecord(
              memberId: 'm-2',
              userId: 'admin-1',
              orgRole: 'Admin',
              status: 'Active',
              fullName: 'Nadia Rahman',
            ),
          ],
        );

        for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(
            _wrap(
              OrganizationProfileSheet(
                dataSource: _FakeOrgDataSource(fakeRecord),
                userIdOverride: 'owner-1',
              ),
              theme: theme,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Tariq Islam'), findsOneWidget);
          expect(find.text('Nadia Rahman'), findsOneWidget);
          expect(find.text('Owner · Active'), findsOneWidget);
          expect(find.text('Admin · Active'), findsOneWidget);
          expect(find.text('Save Organization'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
