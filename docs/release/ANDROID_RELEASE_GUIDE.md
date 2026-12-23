# SKAVIA — Android Universal Release & Super Admin Control Guide

**Package ID:** `com.example.skavia`  
**Current Version:** `1.0.1+2` (`versionName: 1.0.1`, `versionCode: 2`)  
**Policy:** Zero-Budget (uses free GitHub repository, GitHub Actions, existing Vercel/Supabase/Firebase tiers, and existing SKAVIA signing keystore).

---

## 1. Android OS Compatibility Matrix

| Android Version | API Level | Status | Key Runtime Notes |
|---|---|---|---|
| Android 7.0 – 7.1 Nougat | 24 – 25 | Supported (build/manifest) | Minimum SDK = `24` (`android/app/build.gradle.kts`). Core library desugaring enabled. |
| Android 8.0 – 9.0 Oreo / Pie | 26 – 28 | Supported (build/manifest) | Notification channels, legacy storage scoped cleanly (`maxSdkVersion=28` write). |
| Android 10 – 12L | 29 – 32 | Supported (build/manifest) | Scoped storage, foreground location, `READ_EXTERNAL_STORAGE` `maxSdkVersion=32`. |
| Android 13 Tiramisu | 33 | Supported (build/manifest) | Runtime `POST_NOTIFICATIONS` and granular `READ_MEDIA_IMAGES` / `READ_MEDIA_VIDEO`. |
| Android 14 Upside Down Cake | 34 | Supported (build/manifest) | Photo picker & restricted background/foreground checks handled via Flutter plugins. |
| Android 15 Vanilla Ice Cream | 35 | Supported (verified ELF alignment) | **16KB memory page-size compliant** (`llvm-readelf` verified `0x4000` / `0x10000` `PT_LOAD` alignment on all `.so` libs). |
| Android 16+ | 36+ | Supported (`targetSdkVersion = 36`) | Compiled & targeted against Android 16 / API 36. |

> **Manufacturer Note:** Huawei devices without Google Mobile Services (GMS) cannot receive FCM push tokens or Google Sign-In; Email/Password and Email OTP authentication remain available gracefully.

---

## 2. CPU Architectures & Native Libraries
- **`arm64-v8a`** (modern 64-bit phones/tablets)
- **`armeabi-v7a`** (legacy 32-bit Android phones)
- **`x86_64`** (Android emulators & ChromeOS x86_64)
- All native libraries (`libapp.so`, `libflutter.so`, `libdartjni.so`, `libdatastore_shared_counter.so`) are verified `>= 16KB` (`0x4000` / `0x10000`) aligned.

---

## 3. Release Signing & GitHub Secrets
Never commit `.jks` keystores or passwords to Git. Configure either `ANDROID_KEYSTORE_*` or `SKAVIA_KEYSTORE_*` in **GitHub Repository → Settings → Secrets and variables → Actions**:
- `ANDROID_KEYSTORE_BASE64` (base64-encoded release `.jks`)
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Existing verified certificate:
- **DN:** `CN=SKAVIA, OU=BITA STUDIO, O=SKAVIA, L=Dhaka, ST=Dhaka, C=BD`
- **SHA-256 Digest:** `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`

---

## 4. GitHub Actions Build & Verification Workflow
Workflow: `.github/workflows/build-android-release.yml`
1. Open **GitHub → Actions → Build SKAVIA Signed Android APK & AAB → Run workflow**.
2. Leave `publish_github_release` as `false` for artifact-only review (or set `true` only when ready to create/update the public GitHub Release asset URL).
3. Download the uploaded artifact bundle containing:
   - `SKAVIA-Android-Universal.apk`
   - `SKAVIA-Android-arm64-v8a.apk`, `SKAVIA-Android-armeabi-v7a.apk`, `SKAVIA-Android-x86_64.apk`
   - `SKAVIA-Android-Release.aab`
   - `checksums-sha256.txt` & `release-metadata.json`

Verify locally before publishing:
```powershell
apksigner verify --verbose --print-certs SKAVIA-Android-Universal.apk
Get-FileHash SKAVIA-Android-Universal.apk -Algorithm SHA256
```

---

## 5. Super Admin Release Registration & In-App Update Procedure
1. Log in to **SKAVIA Super Admin** (`/login` → `/releases`).
2. Open **Publish Release**, select `android`, enter `versionName`, `versionCode`, release notes, minimum supported version, SHA-256 checksum, and the permanent public APK download URL (e.g., GitHub Release asset URL—never use temporary GitHub Actions artifact links).
3. Choose **Optional** or **Mandatory** update, review, and click **Approve & Publish** (restricted strictly to Super Admin with RBAC + Step-Up MFA).
4. Existing SKAVIA mobile users (`AppUpdateService`) detect the published release from the public distribution endpoint, compare `versionCode`, verify the downloaded APK SHA-256 checksum, and hand off to Android's package installer with user consent.
5. **Rollback:** From `/releases` in Super Admin, suspend the faulty release or re-promote the previous verified release; unpublished drafts are never served to users.