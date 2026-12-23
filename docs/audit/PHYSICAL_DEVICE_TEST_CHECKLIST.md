# SKAVIA — Physical Device & Compatibility Testing Matrix

**Version:** `1.0.1+2` (App) / `1.0.1` (Web)  
**Note:** Physical mobile/tablet hardware and Android emulator tests below are **NOT TESTED** in this workstation environment (`adb devices`: 0, `flutter emulators`: none) and must be executed on real hardware before commercial launch.

## 1. Android Compatibility Matrix

| Category | Required Checks | Automated / Build Status | Physical Device Status |
|---|---|---|---|
| Android 7–9 (API 24–28) | Installation, launch, runtime permissions | Build/Manifest (`minSdk=24`) | **Not tested** |
| Android 10–12 (API 29–32) | Auth, scoped storage, background/network lifecycle | Build/Manifest (`API 24–36`) | **Not tested** |
| Android 13 (API 33) | `POST_NOTIFICATIONS` & media permissions | Build/Manifest verified | **Not tested** |
| Android 14 (API 34) | Photo picker & foreground service permissions | Build/Manifest verified | **Not tested** |
| Android 15 (API 35) | Behavior changes & 16KB ELF `PT_LOAD` alignment | **Verified** (`llvm-readelf` `0x4000`/`0x10000`) | **Not tested** |
| Android 16+ (API 36+) | `targetSdk=36` compatibility | **Verified** (`aapt2` `targetSdkVersion=36`) | **Not tested** |
| ARM64 (`arm64-v8a`) | Universal & ARM64 APK install & launch | **Verified** in `app-release.apk` | **Not tested** |
| ARM32 (`armeabi-v7a`) | ARM32 APK install & launch | **Verified** in `app-release.apk` | **Not tested** |
| x86_64 | Emulator / ChromeOS x86_64 launch | **Verified** in `app-release.apk` | **Not tested** |
| Small phones (`320px`) | Responsive layouts, `2.0x` text scaling, zero overflow | **Passed** (`flutter test` 266/266) | **Not tested** |
| Large phones (`390–430px`) | Responsive layouts & keyboards | **Passed** (`flutter test` + Web Playwright) | **Not tested** |
| Tablets (`768px+`) | Adaptive layouts & orientation | **Passed** (`flutter test` `768x1024`) | **Not tested** |
| Foldables | Expanded & compact layouts | LayoutBuilder/MediaQuery responsive | **Not tested** |
| Landscape (`800x360`) | Layout & scrolling without overflow | **Passed** (`flutter test` `800x360`) | **Not tested** |
| Light / Dark / System | Theme consistency & persistence | **Passed** (`flutter test` + Web Playwright) | **Not tested** |
| Accessibility | Larger font (`2.0x`) & contrast | **Passed** (`flutter test` `2.0x` scale) | **Not tested** |

## 2. Manual Physical Android Sideload & Functional Checklist
```powershell
adb install -r d:\SKAVIA\build\app\outputs\flutter-apk\app-release.apk
adb shell am start -n com.example.skavia/com.example.skavia.MainActivity
adb logcat -s flutter AndroidRuntime:E
```
- [ ] Fresh install from signed release APK (`app-release.apk`, `74,201,170` bytes)
- [ ] Email OTP & Google Sign-In registration + login
- [ ] Kill & reopen app -> session persists without forced logout
- [ ] Airplane mode -> offline banner appears; restore network -> sync queue replays
- [ ] Customer: Post requirement -> AI match -> Booking -> Chat -> Quote negotiation -> Sandbox checkout -> Arrival OTP -> Review
- [ ] Worker: Toggle availability -> Accept request -> Propose quote -> Enter 4-digit arrival OTP -> Request payout
- [ ] Business & Team Leader: Create team -> Assign task -> Milestone tracking
- [ ] Light / Dark / System theme persistence across cold restart
- [ ] Camera/gallery upload, GPS location permission, FCM push notification tap deep-link