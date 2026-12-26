# GitHub Actions

| Workflow | Starts on | Does |
| --- | --- | --- |
| `ci.yml` | Push to `main`, pull request to `main` | Release check, web type check, lint, tests and build, app analysis and tests |
| `build-android-release.yml` | Tag `vX.Y.Z`, or by hand | Tests, builds and signs the APKs and AAB, checks signatures, writes checksums |
| `release-windows.yml` | Tag, or by hand | Installer and zip |
| `release-linux.yml` | Tag, or by hand | deb and tar.gz |
| `release-macos.yml` | Tag, or by hand | dmg and zip |
| `release-ios.yml` | Tag, or by hand | Test build, or a signed build when Apple secrets exist |

## Run a build by hand

- **channel:** `stable`, `beta` or `internal`. The last two make pre-releases with tags such as `v1.0.6-beta.10`.
- **publish_github_release:** off keeps the files on the workflow run for checking. On creates or updates the public release.

Pushing a version tag publishes. Do not push a tag to try something out.

## Secrets

Android signing secrets are listed in [Android release](android-release.md#signing). The website is not deployed from here; Vercel does that.
