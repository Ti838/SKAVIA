import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:skavia/app/theme/app_typography.dart';

/// Loads the bundled typefaces before any test, as the app does at launch, so
/// layout checks measure the real letters and never reach for the network.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await AppTypography.preload();
  await testMain();
}
