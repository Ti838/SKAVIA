# SKAVIA v1.0.2+3 — Verification Report

- **Package ID:** `com.example.skavia` (`minSdk: 24`, `targetSdk: 36`)
- **Signing Certificate:** `CN=SKAVIA, OU=BITA STUDIO, O=SKAVIA, L=Dhaka, ST=Dhaka, C=BD` (`a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`, APK Signature Scheme v2 + v3 verified)
- **16KB Alignment:** `llvm-readelf` (`0x4000` / `0x10000` across all 12 `.so` files in `arm64-v8a`, `armeabi-v7a`, `x86_64`) and `zipalign -c -P 16 4` (`exit 0`).
- **Automated Tests:** Flutter analyze (`0` issues), Flutter tests (`266/266` passed), Web Vitest (`134/134` passed), Playwright E2E (`38/38` passed).
- **Physical Device Testing (`adb devices -l`):** **NOT TESTED** (`0` devices / `0` emulators connected in workstation environment). Must be sideload-tested on a physical Android phone before final Super Admin approval.