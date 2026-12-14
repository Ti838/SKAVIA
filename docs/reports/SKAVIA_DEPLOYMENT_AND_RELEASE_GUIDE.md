# SKAVIA V1.0.0 — Deployment & Multi-Platform Release Guide

**Target Production Web:** Vercel (`https://skavia-bd.vercel.app`)  
**Target Production DB:** Supabase Cloud (`mfsrvtvgjrwrwapkmlxg`, Region `ap-northeast-1`)  
**Current Mobile Release:** Android `v1.0.0` (Build `#2016`, `pubspec.yaml: 1.0.0+1`)

---

## 1. Environment & Service Topology

| Component | Host / Service | Live Identifier / Config Source | Notes |
|---|---|---|---|
| **Public Web & 4 Admin Portals** | Vercel Serverless / Edge | `admin-web` (`https://skavia-bd.vercel.app`) | `/api/health`, `/download`, `/api/public/distribution` verified `200 OK` |
| **PostgreSQL & Storage** | Supabase Cloud | `mfsrvtvgjrwrwapkmlxg` (`ap-northeast-1`) | 38/38 migrations synced (`0 db lint` warnings); 5 Active Edge Functions |
| **Identity & FCM Push** | Firebase Project | `skavia-113a3` | Auth JWKS, Google Sign-In, FCM v1 Push, client media storage |
| **Release Artifacts CDN** | GitHub Releases + `app-releases` | Tag `v1.0.0` + `/api/public/releases/[releaseId]/download` | Universal APK + Signed Play AAB + SHA-256 checksums |

---

## 2. Automated CI/CD & Multi-Platform Pipelines (`.github/workflows/`)

<!-- DIAGRAM:CICD_PIPELINE -->

### 2.1 Continuous Integration (`ci.yml`)
Runs automatically on pushes and PRs to `main`:
1. `release-consistency`: Executes `node scripts/check-release-consistency.mjs` validating `pubspec.yaml` version syntax, `admin-web/package.json` version, `android/app/build.gradle.kts` package/SDK settings (`minSdk = 24`, `targetSdk = 36`), `CHANGELOG.md` entry alignment, workflow presence, and zero leaked server secrets in `.env.example`.
2. `admin-web-ci`: Runs `npm ci`, `npm run typecheck`, `npm run lint`, `npm test`, and `npm run build` in `admin-web/`.
3. `flutter-ci`: Runs `flutter pub get`, `flutter analyze --no-pub lib test`, and `flutter test --no-pub`.

### 2.2 Multi-Platform Build Workflows
| Platform Target | Workflow File | Trigger | Output Artifacts & Signing Gate |
|---|---|---|---|
| **Android APK + Play AAB** | `.github/workflows/build-android-release.yml` | Tags `v*.*.*` / `workflow_dispatch` | Decodes `SKAVIA_KEYSTORE_BASE64`, builds Universal ARM APK (`armeabi-v7a` + `arm64-v8a`) + Signed Play Store `.aab`, verifies both with `jarsigner -verify -strict`, computes SHA-256, publishes `skavia-latest.apk`, `skavia-v{v}.apk`, `SKAVIA-Android-Universal.apk`, `SKAVIA-Android-Release.aab`, `checksums-sha256.txt` |
| **iOS / iPadOS** | `.github/workflows/release-ios.yml` | Tags `ios-v*.*.*` / `workflow_dispatch` | Runs on `macos-latest`. Performs unsigned validation `.app` zip if Apple signing secrets are absent, or exports signed `.ipa` when `APPLE_BUILD_CERTIFICATE_BASE64`, `APPLE_BUILD_CERTIFICATE_PASSWORD`, and `APPLE_PROVISION_PROFILE_BASE64` are present |
| **Windows Desktop** | `.github/workflows/release-windows.yml` | Tags `win-v*.*.*` / `workflow_dispatch` | Runs on `windows-latest`, builds `flutter build windows --release`, compiles direct Inno Setup 6 installer `SKAVIA-Windows-x64-Setup.exe` (+ portable `SKAVIA-Windows-x64.zip` fallback) & SHA-256 checksums |
| **Linux Desktop** | `.github/workflows/release-linux.yml` | Tags `linux-v*.*.*` / `workflow_dispatch` | Runs on `ubuntu-latest`, builds `flutter build linux --release`, packages direct Debian installer `SKAVIA-Linux-x64.deb` with `.desktop` menu entry (+ `SKAVIA-Linux-x64.tar.gz` fallback) & SHA-256 checksums |
| **macOS Desktop** | `.github/workflows/release-macos.yml` | Tags `mac-v*.*.*` / `workflow_dispatch` | Runs on `macos-latest`, builds `flutter build macos --release`, packages `SKAVIA-macOS-Universal.zip` + SHA-256 checksum (notarization requires Apple Developer ID secrets) |

---

## 3. Verified Android Release Artifacts (`v1.0.0+1`)

- **Universal Signed Release APK (`skavia-latest.apk` / `skavia-v1.0.0.apk`):**
  - Size: `51,095,556` bytes
  - APK SHA-256: `208fcd4e97130807e39a76a10946552ee038b3bf7da1ea78e0d5ff4732d204bc`
  - Signing Certificate SHA-256: `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`
- **Signed Play Store Bundle (`app-release.aab`):**
  - Size: `73,815,920` bytes
  - AAB SHA-256: `c2723674083723d1d449fb5d385f87b6f9e57e45f7013f362f1d754e1836aadd` (`jarsigner -verify` confirmed `jar verified.`)
- **Verified Windows x64 Direct Installer (`SKAVIA-Windows-x64-Setup.exe`):**
  - Size: `15,188,316` bytes (portable backup `SKAVIA-Windows-x64.zip`: `19,397,448` bytes)
  - SHA-256 (`.exe`): `a05400ce5f68f577d425ab83937e508b172befcbc62cc1844c22221c3caff518`
- **Verified Linux x64 Direct Installer (`SKAVIA-Linux-x64.deb`):**
  - Size: `10,854,560` bytes (portable backup `SKAVIA-Linux-x64.tar.gz`: `13,311,586` bytes)
  - SHA-256 (`.deb`): `d7b2c6c58c3f256b7a87cece7dda7b50cb97ed91f9cdad47fffade0715dcc251`

---

## 4. Clean-Slate Verification & Backup Procedures

```powershell
# Export verified snapshot of Supabase tables + manifest SHA-256
node database/scripts/export-backup.mjs

# Verify clean-slate row invariants (1 Primary Super Admin, 0 fake rows, reference seeds intact)
node database/scripts/verify-clean-state.mjs

# Verify cross-platform metadata & secret separation consistency
node scripts/check-release-consistency.mjs
```

### Safe Rollback Procedure
- **Android OTA Rollback:** Inside Super Admin -> `/releases` -> select previous signed release -> click `Rollback` (requires Step-Up MFA + reason). Public download endpoints and mobile `app-update` checks switch atomically without web redeployment.
- **Admin Web Rollback:** Use Vercel Dashboard / CLI (`vercel rollback`) to revert cleanly to the previous immutable production deployment.
