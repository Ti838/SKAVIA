import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/features/authentication/presentation/screens/onboarding_screen.dart';
import 'package:skavia/features/profile/presentation/screens/nid_verification_screen.dart';

Widget _wrap320(Widget child, ThemeMode mode) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: mode,
    home: MediaQuery(
      data: const MediaQueryData(
        size: Size(320, 568),
        textScaler: TextScaler.linear(2.0),
      ),
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'OnboardingScreen & NidVerificationScreen render without overflow at 320x568 2.0x (${mode.name})',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrap320(const OnboardingScreen(), mode));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_wrap320(const NidVerificationScreen(), mode));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
