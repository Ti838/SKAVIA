# Android release workflow

> **Historical snapshot:** The artifact details below describe `1.0.12`. The production stable release is `1.0.15+2015`; current source targets candidate `1.0.16+2016`. See [End-to-End Production Review](../reports/SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.md) for current evidence and remaining release gates.

## Historical verified artifact

- Version: `1.0.12+2012`
- GitHub Release: [v1.0.12](https://github.com/Ti838/SKAVIA/releases/tag/v1.0.12)
- Build: [GitHub Actions run 48742574755](https://github.com/Ti838/SKAVIA/actions/runs/48742574755) — successful signed universal APK build for 32-bit and 64-bit ARM.
- Package ID: `com.example.skavia`
- APK size: `50,980,699` bytes
- APK SHA-256: `8d4e8e1348c585ca89754208d6e7a5e9fe4d63c75ba8148edad2c73baa22fea8`
- Direct download: [skavia-latest.apk](https://github.com/Ti838/SKAVIA/releases/download/v1.0.12/skavia-latest.apk)

The workflow verifies that its four Android signing secrets exist, uses the configured shared keystore, builds the release APK, records its SHA-256, and uploads it to GitHub Releases. Do not put secret values in this repository or this document.

Tag `v1.0.11` did not produce a release: its build failed because the landing-page map preview still called the removed tile builder. That widget was migrated in `v1.0.12`, and the complete signed build then passed.

## Website and in-app distribution

The GitHub Release and the customer download/update feed are separate systems. On 11 December 2026, the production app-update API returned HTTP 200 but still reported `1.0.6+7` as its latest published stable release. The new GitHub APK is not customer-facing through the website or in-app update flow until Super Admin Release Management imports, validates, and publishes it.

Use the Admin release panel's detected GitHub build for `v1.0.12+2012`, then:

1. Inspect the APK metadata and confirm package ID `com.example.skavia`, version `1.0.12`, and build `2012`.
2. Confirm the signing certificate matches the production-pinned certificate before publishing. The current published record reports fingerprint `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`; the release inspector must verify the new APK itself.
3. Review the checksum and release notes, choose the intended channel, and publish.
4. Recheck the public app-update API and website download metadata. They must report `1.0.12+2012` and the verified APK checksum before telling users to install.

If certificate, package ID, or version-code validation fails, stop and resolve it before publication. A mismatched signing certificate prevents Android in-place upgrades. Keep version codes monotonically increasing; the source version code `2012` is above the previously checked ARM64 code `2007`.

## How a new Android release is built

`.github/workflows/build-android-release.yml` runs on a pushed `v*.*.*` tag or manual workflow dispatch. A successful run creates a GitHub Release and stores a backup artifact. A normal push to `main` does not create an APK. The GitHub workflow does not publish to Super Admin, deploy Supabase migrations or functions, submit to Google Play, or create an iOS release.

1. Review and commit the app source and synchronized version/build metadata.
2. Push the matching version tag and wait for the signing, build, checksum, and upload steps to pass.
3. Validate the actual APK in Super Admin, including package ID, version code, checksum, and pinned signing certificate.
4. Publish to the intended channel, then verify the public update API and website metadata.
5. Install and exercise the build on a physical Android device before broad rollout.

The app ID remains `com.example.skavia`. Confirm it against the existing Play Console listing before any store upload; changing it would create a separate app identity.
