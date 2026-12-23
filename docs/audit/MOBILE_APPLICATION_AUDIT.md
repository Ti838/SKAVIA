# SKAVIA — Mobile Application Audit (Phase 0)
- **Build & Static Analysis:** `flutter analyze --no-pub lib test` passes with 0 issues; `flutter test --no-pub` passes 251/251 tests.
- **Roles:** Customer, Worker, Business, Team Leader implemented with role-specific navigation (`main_scaffold_screen.dart`), offline sync queue, FCM push, raster radar map tiles, PDF invoice generator, and OTA update verification.
- **External Release Gates:** Android package ID is `com.example.skavia` (must be confirmed before Play Console upload); iOS/macOS signed builds require Apple Developer certs & macOS runner secrets.
