import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/l10n/generated/app_localizations.dart';
import 'package:skavia/features/navigation/presentation/widgets/dashboard_bottom_nav_bar.dart';
import 'package:skavia/shared/enums/app_role_mode.dart';

void main() {
  testWidgets(
    'DashboardNavigationRail and DashboardBottomNavBar render all 5 role-aware tabs cleanly',
    (tester) async {
      int selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Row(
              children: [
                DashboardNavigationRail(
                  currentIndex: 1,
                  currentMode: AppRoleMode.worker,
                  extended: true,
                  onTabSelected: (i) => selected = i,
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
            bottomNavigationBar: DashboardBottomNavBar(
              currentIndex: 0,
              currentMode: AppRoleMode.customer,
              onTabSelected: (i) => selected = i,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(DashboardBottomNavBar), findsOneWidget);
      await tester.tap(find.text('Messages').first);
      await tester.pump();
      expect(selected, 2);
    },
  );
}
