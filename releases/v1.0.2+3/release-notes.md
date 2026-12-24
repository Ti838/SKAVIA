## SKAVIA Official Android Production Release v1.0.2 (Build #3)

- **Universal Android Support:** Signed Universal APK (`arm64-v8a`, `armeabi-v7a`, `x86_64`), API 24–36, 16KB page-size aligned (`PT_LOAD` & `zipalign -P 16`).
- **Multi-Device Real-Time Presence & Session Stability:** Per-device heartbeat (`35s`), stale-session expiry (`90s`), privacy controls, and single-flight token refresh.
- **UI/UX & Accessibility Polish:** Fixed `320dp` `2.0x` textScale and `800x360` landscape overflows on `OnboardingScreen`, plus responsive tablet/dark/light theme verification.
- **Fee & Gateway Policy:** Preserves `15%` SKAVIA / `85%` Worker / `0%` Client surcharge (SSLCommerz running in sandbox mode until live merchant activation).