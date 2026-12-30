import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/router/app_routes.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/features/notifications/data/notification_link.dart';
import 'package:skavia/features/organization/data/datasources/organization_remote_datasource.dart';
import 'package:skavia/features/customer/presentation/widgets/business_dashboard_view.dart';
import 'package:skavia/features/organization/presentation/widgets/organization_profile_sheet.dart';
import 'package:skavia/features/navigation/data/models/dashboard_stats_models.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';

class _FakeOrgDataSource extends OrganizationRemoteDataSource {
  final OrganizationProfileRecord? record;
  final List<OrganizationInvitationRecord> outgoing;
  final OrganizationFinancialSummary finance;

  _FakeOrgDataSource(
    this.record, {
    this.outgoing = const [],
    this.finance = const OrganizationFinancialSummary(),
  });

  @override
  Future<OrganizationProfileRecord?> fetchMyOrganization(String userId) async =>
      record;

  @override
  Future<List<OrganizationInvitationRecord>> fetchOrgInvitations(
    String organizationId,
  ) async => outgoing;

  @override
  Future<List<OrganizationInvitationRecord>>
  fetchMyPendingInvitations() async => const [];

  @override
  Future<OrganizationFinancialSummary> fetchFinancialSummary(
    String organizationId,
  ) async => finance;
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
  group('Organization End-to-End System (FR-B05)', () {
    test('OrganizationRemoteDataSource fails closed when offline', () async {
      final ds = OrganizationRemoteDataSource();
      expect(await ds.fetchMyOrganization('user-1'), isNull);
      expect(
        await ds.saveOrganizationProfile(userId: 'user-1', name: 'Acme Org'),
        isFalse,
      );
      expect(
        (await ds.inviteMember(
          organizationId: 'org-1',
          email: 'a@b.com',
          orgRole: 'Member',
        ))['success'],
        isFalse,
      );
      expect(
        (await ds.respondToInvitation(
          invitationId: 'inv-1',
          action: 'accept',
        ))['success'],
        isFalse,
      );
      expect(
        (await ds.changeMemberRole(
          organizationId: 'org-1',
          memberId: 'm-1',
          newRole: 'Manager',
        ))['success'],
        isFalse,
      );
      expect(
        (await ds.removeMember(
          organizationId: 'org-1',
          memberId: 'm-1',
        ))['success'],
        isFalse,
      );
      expect(
        (await ds.transferOwnership(
          organizationId: 'org-1',
          newOwnerUserId: 'u-2',
        ))['success'],
        isFalse,
      );
      expect((await ds.fetchFinancialSummary('org-1')).authorized, isFalse);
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
        expect(find.byIcon(Icons.apartment_rounded), findsNWidgets(2));
      },
    );

    testWidgets(
      'OrganizationProfileSheet renders Profile, Members/Invites & Reports cleanly at 320dp',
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
        const fakeFinance = OrganizationFinancialSummary(
          authorized: true,
          projectCount: 3,
          totalBudget: 150000,
          paidTotal: 100000,
          skaviaFeeTotal: 15000,
          workerPoolTotal: 85000,
        );
        const fakeOutgoing = [
          OrganizationInvitationRecord(
            invitationId: 'inv-1',
            organizationId: 'org-1',
            inviteeEmail: 'new.manager@example.com',
            orgRole: 'Manager',
            status: 'Pending',
          ),
        ];

        for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
          tester.view.physicalSize = const Size(320, 720);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(
            _wrap(
              OrganizationProfileSheet(
                key: ValueKey(theme.brightness),
                dataSource: _FakeOrgDataSource(
                  fakeRecord,
                  outgoing: fakeOutgoing,
                  finance: fakeFinance,
                ),
                userIdOverride: 'owner-1',
              ),
              theme: theme,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Save Organization'), findsOneWidget);

          // Switch to Members tab
          await tester.tap(find.text('Members (2)'));
          await tester.pumpAndSettle();
          expect(find.text('Tariq Islam'), findsOneWidget);
          expect(find.text('Nadia Rahman'), findsOneWidget);
          expect(find.text('new.manager@example.com'), findsOneWidget);
          expect(find.text('Send Invitation'), findsOneWidget);

          // Switch to Reports tab (authorized for Owner)
          await tester.tap(find.text('Reports'));
          await tester.pumpAndSettle();
          expect(find.text('Organization Financial Summary'), findsOneWidget);
          expect(find.text('৳ 85000'), findsOneWidget);
          expect(find.text('৳ 15000'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('organization notifications open the organization workspace', () {
      for (final type in [
        'organization_invitation',
        'organization_membership',
      ]) {
        expect(
          NotificationLink.forType(type).route,
          AppRoutes.organizationWorkspace,
        );
      }
    });

    testWidgets('invitation view never offers to create an organization', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          OrganizationProfileSheet(
            dataSource: _FakeOrgDataSource(null),
            userIdOverride: 'user-9',
            canCreate: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Save Organization'), findsNothing);
      expect(
        find.text('You have no organization or pending invitation.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'OrganizationProfileSheet hides Owner Save & Reports from unauthorized Member',
      (tester) async {
        const fakeRecord = OrganizationProfileRecord(
          organizationId: 'org-1',
          ownerUserId: 'owner-1',
          name: 'SKAVIA Partner Org',
          members: [
            OrganizationMemberRecord(
              memberId: 'm-3',
              userId: 'member-1',
              orgRole: 'Member',
              status: 'Active',
              fullName: 'Member User',
            ),
          ],
        );

        await tester.pumpWidget(
          _wrap(
            OrganizationProfileSheet(
              dataSource: _FakeOrgDataSource(fakeRecord),
              userIdOverride: 'member-1',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Save Organization'), findsNothing);
        expect(find.text('Reports'), findsNothing);
        await tester.tap(find.text('Members (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Send Invitation'), findsNothing);
      },
    );
  });
}
