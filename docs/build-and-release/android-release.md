# Android release

## Files

`X.Y.Z` is the version from `pubspec.yaml`.

| File | For |
| --- | --- |
| `SKAVIA-vX.Y.Z-universal-release.apk` | Any Android phone. Used by the website and the in-app update |
| `SKAVIA-vX.Y.Z-arm64-release.apk` | Current 64-bit phones. Smaller |
| `SKAVIA-vX.Y.Z-armeabi-v7a-release.apk` | Older 32-bit phones. Smaller |
| `SKAVIA-vX.Y.Z-x86_64-release.apk` | Emulators and some Chromebooks |
| `SKAVIA-vX.Y.Z-release.aab` | Google Play |
| `SKAVIA-vX.Y.Z-checksums.txt` | SHA-256 of every file |

> **Give people the universal APK only.** Flutter adds 1000, 2000 or 4000 to the build number of the smaller APKs. For build 9 they become 1009, 2009 and 4009. A phone with one of them sees no in-app update, and Android refuses to install the universal APK over it.

Build numbers start at 2021, because an arm64 APK was published as build 2017. Keep counting up from the number in `pubspec.yaml`.

Releases up to 1.0.5 use older names such as `SKAVIA-Android-Universal.apk`.

## Make a release

1. Set the version in `pubspec.yaml` and describe it in `CHANGELOG.md`. Write `docs/release-notes/X.Y.Z.md` for the people who use the app: a few short lines in English and Bengali, without technical terms.
2. Run `node scripts/check-release-consistency.mjs` and the tests.
3. Merge to `main`.
4. On GitHub, open **Actions → Build SKAVIA Signed Android APK & AAB → Run workflow**. Leave **publish** off for a trial build.
5. Check the files (below).
6. Run it again with **publish** on, or push the tag `vX.Y.Z`.
7. In the portal open **App releases → Publish Latest Release**. People are offered the update only after this step.

## Check the files

```powershell
apksigner verify --verbose --print-certs SKAVIA-vX.Y.Z-universal-release.apk
zipalign -c -P 16 -v 4 SKAVIA-vX.Y.Z-universal-release.apk
Get-FileHash SKAVIA-vX.Y.Z-universal-release.apk -Algorithm SHA256
```

The certificate SHA-256 must be:

```text
a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1
```

Install the APK over the previous version on a real phone before publishing.

## Signing

For a local build, copy `android/key.properties.example` to `android/key.properties` and point it at the key file. Both are ignored by Git.

GitHub uses these repository secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. The older `SKAVIA_KEYSTORE_*` and `SKAVIA_KEY_*` names also work.

> Keep a private copy of the key file and its passwords in two places. If the key is lost, installed apps can never be updated again.

## Phones without Google services

Google sign-in and push notifications do not work there. Email sign-in and the rest of the app do.
