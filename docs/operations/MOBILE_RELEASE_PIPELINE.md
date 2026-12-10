# Android release workflow

## What is wired today

`.github/workflows/build-android-release.yml` builds a signed APK on `workflow_dispatch` or a pushed `v*.*.*` tag. It requires the GitHub Actions secrets `SKAVIA_KEYSTORE_BASE64`, `SKAVIA_KEYSTORE_PASSWORD`, `SKAVIA_KEY_ALIAS`, and `SKAVIA_KEY_PASSWORD`. A successful run creates a GitHub Release and uploads the APK. A normal push to `main` does not build an APK.

GitHub Actions run `48628525220` completed and created release `v1.0.8+2008`. The APK was checked: package `com.example.skavia`, version `1.0.8`, version code `2008`, APK SHA-256 `096ad12f051c793dd117f66c1dff2bed612ad493a045991e2c84d1e48975d5eb`, and signing-certificate SHA-256 `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`.

The Super Admin release registry controls the APK served by the website and the in-app update API. The GitHub workflow does not publish to that registry. The production registry still reports `1.0.6+7`. A Super Admin must import or upload `v1.0.8+2008`, review the APK metadata and signing certificate, then publish it to the intended channel. The current release screen does not start a GitHub build.

## Version-code upgrade gate

The checked-in `1.0.6` downloads were inspected locally with Android's APK analyzer and signer. They share package ID `com.example.skavia` and the same signing certificate. Their version codes are `7` for the universal APK, `1007` for ARMv7, and `2007` for ARM64. The GitHub Actions record for `1.0.7+8` is signed, but version code `8` is lower than `2007`; Android will reject it as an in-place update over the ARM64 split APK.

The compatible source version `1.0.8+2008` is now built and published on GitHub. It is higher than the checked-in release artifacts and preserves the existing package ID and signing key. Keep future direct-download builds universal and increase the version code monotonically. Do not publish the `1.0.7+8` artifact through Super Admin as an update for users who installed the `2007` APK.

The current website release record remains the previously published `1.0.6+7` until Super Admin publishes a newer compatible build. Changing `pubspec.yaml` does not create an APK or change the production release record.

## Release checklist

1. Commit the intended app source and version change to the GitHub default branch.
2. Run **Build SKAVIA Signed Android APK** from Actions, or push a matching version tag. Confirm the signing-secrets check passes and the run reports the expected package, version, build number, APK size, and SHA-256.
3. Download the built APK and submit it in Super Admin Release Management (or use the verified GitHub import flow, if enabled in that deployment).
4. Confirm the APK package ID remains `com.example.skavia`, the signing certificate matches the pinned production certificate, and version code is greater than the currently published code.
5. Publish to the intended channel. Confirm the public download metadata and app-update API report the new version before telling users to install it.

The current app ID is recorded here as evidence, not as a recommendation. A new Android application ID would be a separate migration and must be checked against the existing signing lineage and any Play Console listing.
