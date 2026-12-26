import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/navigation/presentation/screens/main_scaffold_screen.dart';
import 'package:skavia/features/navigation/presentation/widgets/dashboard_bottom_nav_bar.dart';
import 'package:skavia/shared/motion/sakuga_checkbox.dart';
import 'package:skavia/shared/motion/sakuga_physics.dart';
import 'package:skavia/shared/motion/sakuga_pressable.dart';
import 'package:skavia/shared/motion/sakuga_progress.dart';
import 'package:skavia/shared/motion/sakuga_rating.dart';
import 'package:skavia/shared/motion/sakuga_toggle.dart';
import 'package:skavia/shared/widgets/app_button.dart';
import 'package:skavia/shared/widgets/app_text_field.dart';

void main() {
  group('SKAVIA Sakuga Motion Components', () {
    testWidgets(
      'SakugaPressable & AppButton fire onPressed and respect disabled',
      (tester) async {
        int taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  AppButton(text: 'Confirm Booking', onPressed: () => taps++),
                  const AppButton(text: 'Disabled Action', onPressed: null),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.text('Confirm Booking'));
        await tester.pumpAndSettle();
        expect(taps, 1);

        await tester.tap(find.text('Disabled Action'));
        await tester.pumpAndSettle();
        expect(taps, 1);
      },
    );

    testWidgets('SakugaToggle and SakugaCheckbox update state', (
      tester,
    ) async {
      bool toggled = false;
      bool checked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  SakugaToggle(
                    value: toggled,
                    semanticLabel: 'Alerts',
                    onChanged: (v) => setState(() => toggled = v),
                  ),
                  SakugaCheckbox(
                    value: checked,
                    semanticLabel: 'Accept Terms',
                    onChanged: (v) => setState(() => checked = v),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(SakugaToggle));
      await tester.pumpAndSettle();
      expect(toggled, isTrue);

      await tester.tap(find.byType(SakugaCheckbox));
      await tester.pumpAndSettle();
      expect(checked, isTrue);
    });

    testWidgets(
      'SakugaProgress and SakugaRating work',
      (tester) async {
        int rating = 3;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => Column(
                  children: [
                    const SakugaProgress(
                      value: 0.75,
                      label: 'Profile Completion',
                    ),
                    SakugaRating(
                      rating: rating,
                      onChanged: (r) => setState(() => rating = r),
                    ),
                    const AppTextField(
                      label: 'Full Name',
                      hint: 'Enter your name',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('75%'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
        await tester.pumpAndSettle();
        expect(rating, 5);

        await tester.enterText(find.byType(TextFormField), 'Rahim');
        await tester.pumpAndSettle();
        expect(find.text('Rahim'), findsOneWidget);
      },
    );

    testWidgets(
      'SakugaMotion respects MediaQuery disableAnimations (reduced motion)',
      (tester) async {
        bool reducedDetected = false;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Builder(
                builder: (context) {
                  reducedDetected = SakugaMotion.isReduced(context);
                  return SakugaPressable(
                    onTap: () {},
                    child: const Text('Reduced Motion Safe'),
                  );
                },
              ),
            ),
          ),
        );

        expect(reducedDetected, isTrue);
        await tester.tap(find.text('Reduced Motion Safe'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'DashboardBottomNavBar and AppButton fire on first realistic tap (held across animation frames)',
      (tester) async {
        int selectedTab = 0;
        int buttonTaps = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Center(
                  child: AppButton(
                    text: 'Continue',
                    onPressed: () => buttonTaps++,
                  ),
                ),
                bottomNavigationBar: DashboardBottomNavBar(
                  currentIndex: selectedTab,
                  currentMode: AppRoleMode.customer,
                  onTabSelected: (index) => setState(() => selectedTab = index),
                ),
              ),
            ),
          ),
        );

        // Simulate a realistic human tap (~80ms press duration across multiple frames)
        // on the Services bottom nav tab.
        final servicesCenter = tester.getCenter(find.text('Services'));
        final navGesture = await tester.startGesture(servicesCenter);
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 60));
        await navGesture.up();
        await tester.pumpAndSettle();

        expect(selectedTab, 1);

        // Simulate a realistic human tap on AppButton as well.
        final buttonCenter = tester.getCenter(find.text('Continue'));
        final btnGesture = await tester.startGesture(buttonCenter);
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 60));
        await btnGesture.up();
        await tester.pumpAndSettle();

        expect(buttonTaps, 1);
      },
    );
  });
}
