# Android Release Procedure

## What the repository workflow does

The workflow in .github/workflows/build-android-release.yml runs on manual dispatch or a pushed version tag matching v*.*.*. It resolves Flutter packages, uses Android signing secrets, builds a signed universal ARM32/ARM64 APK, calculates a SHA-256 checksum, creates a GitHub Release and uploads an artifact.

It does **not** submit an Android App Bundle to Google Play, create a Play rollout, deploy the web portal or apply backend migrations.

Required GitHub Actions secret names are SKAVIA_KEYSTORE_BASE64, SKAVIA_KEYSTORE_PASSWORD, SKAVIA_KEY_ALIAS and SKAVIA_KEY_PASSWORD. Keep their values in GitHub's secret store; never copy them to this document or repository.

## Release gates

1. Confirm the real Play Console application ID. Source currently declares com.example.skavia. If an app already exists in Play, preserve its application ID and signing lineage; do not change either until the existing listing and artifacts are checked.
2. Increment the version/build number in pubspec.yaml. Google Play requires a unique increasing version code.
3. Verify target SDK 36 in the final release artifact. Google currently requires API 36 or higher for new apps and updates from 31 August 2026.
4. Review permissions, data safety, privacy policy, account deletion route, content rating, store graphics, support contacts and release notes.
5. Run the signed release build, signature verification, install/upgrade checks, payment sandbox flow, App Lock behavior and supported-device smoke matrix.
6. Use the GitHub workflow to create an APK artifact. Separately upload the intended Android App Bundle in Play Console, submit the internal/closed track, review pre-launch results and obtain approval before production rollout.
7. Record commit, workflow run, artifact SHA-256, signing identity, Play track, rollout, review result and rollback plan.

## Local build

From a configured Flutter environment, resolve dependencies and build a release APK with the project's release signing configuration. Do not create a new key if an app already has a Play signing lineage; coordinate with the release owner.

## Current verification

No Android build or store submission for the current workspace revision was verified in this documentation update. Flutter resolved and locked local_auth 3.0.2, then stopped during Windows plugin setup because symlink support is disabled. Complete setup on Windows Developer Mode or a supported CI host, then build and verify the signed artifact before release.
