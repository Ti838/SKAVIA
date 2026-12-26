import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/features/authentication/presentation/screens/onboarding_screen.dart';
import 'package:skavia/features/billing/presentation/screens/checkout_escrow_screen.dart';
import 'package:skavia/features/chat/presentation/screens/chat_list_screen.dart';
import 'package:skavia/features/customer/presentation/screens/category_catalog_screen.dart';
import 'package:skavia/features/profile/presentation/screens/settings_screen.dart';
import 'package:skavia/features/worker/presentation/screens/worker_earnings_screen.dart';

Widget _wrapViewport(Widget child, Size size, ThemeMode mode) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: mode,
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: const TextScaler.linear(1.2),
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

  final viewports = <String, Size>{
    'tablet-768x1024': const Size(768, 1024),
    'small-tablet-600x960': const Size(600, 960),
    'desktop-1280x800': const Size(1280, 800),
    'landscape-800x360': const Size(800, 360),
  };

  for (final entry in viewports.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'Representative screens render cleanly on ${entry.key} (${mode.name})',
        (tester) async {
          tester.view.physicalSize = entry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final widgets = <Widget>[
            const OnboardingScreen(),
            const CategoryCatalogScreen(),
            const ChatListScreen(),
            const WorkerEarningsScreen(),
            const CheckoutEscrowScreen(
              title: 'AC Servicing',
              amount: 2000,
              specialistName: 'Test Specialist',
            ),
            const SettingsScreen(),
          ];

          for (final w in widgets) {
            await tester.pumpWidget(_wrapViewport(w, entry.value, mode));
            await tester.pump(const Duration(milliseconds: 150));
            expect(
              tester.takeException(),
              isNull,
              reason: "Overflow on ${w.runtimeType}",
            );
          }
        },
      );
    }
  }
}
