# SKAVIA — Device & Browser Compatibility Report

**Audit Date:** 2026-12-23

## 1. Web Browser & Viewport Matrix (Playwright Verified)
Executed `npx playwright test --workers=2` (`22/22` passed in `58.1s`) against `next start -p 3001`:

| Target | Viewports Tested | Scope Verified | Status |
|---|---|---|---|
| **Desktop Chrome** | `360x800`, `768x1024`, `1440x900`, `1920x1080` | `/`, `/our-branches`, `/pricing`, `/branches/agri..evnt`, `/download`, `/login`, `/super-admin-login`, `/company-admin-login`, `/branch-manager-login`, `/staff-login`, `/refund-policy`, `/community-guidelines`, `/services-catalog?branch=AGRI`, dark theme toggle, 0 horizontal overflow | PASS |
| **Mobile Chrome (`Pixel 5`)** | `360x800`, `768x1024`, `1440x900`, `1920x1080` | Same full route, auth-isolation, theme, and zero-overflow matrix | PASS |
| **Safari / Firefox / Physical iOS Safari** | — | Not executed in this Windows environment | NOT TESTED |

## 2. Mobile & Desktop App Platform Compatibility

| Platform | Configuration / Evidence | Status |
|---|---|---|
| **Android** | `android/app/build.gradle.kts`: `minSdk = 24`, `targetSdk = 36`, `applicationId = "com.example.skavia"`, ProGuard/minify/shrink enabled, V1/V2/V3 signing config. `flutter analyze` (`0` issues), `flutter test` (`251/251` passed including 320dp + 2.0x text scale light/dark widget audits). Physical Android device test not performed here. | PASS (Code/Widget) / NOT TESTED (Physical Device) / BLOCKED (Play Store `com.example.skavia` decision) |
| **iOS** | `ios/Runner/Info.plist`: Privacy keys (`NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription`, `NSFaceIDUsageDescription`), orientations configured. Signed `.ipa` build requires macOS + Apple Developer certs. | PASS (Config) / BLOCKED (Apple Signing & macOS Runner) / NOT TESTED (Physical Device) |
