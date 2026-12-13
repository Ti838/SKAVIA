# SKAVIA End-to-End Production Review

**Review date:** 13 December 2026

**Environment:** Production Vercel project and linked Supabase project `mfsrvtvgjrwrwapkmlxg`

**Decision:** Web checks pass. Android `1.0.15+2015` is published as the stable, mandatory production release. iOS is not published. Payment transactions and several operational launch gates remain unverified, so this is not a full customer-launch approval.

## Scope and evidence

This review covers the current web and Flutter source, Android release candidate metadata, Supabase migration history, and public production endpoints. It did not read or change customer records, retrieve secret values, run payment transactions, or mutate production release records.

| Area | Verified evidence | Status |
|---|---|---|
| Admin Web source | ESLint, TypeScript typecheck, 109 Vitest tests, and optimized Next.js build pass; build generated 94 routes. | Source checks pass. |
| Browser journeys | Playwright passed all 12 desktop/mobile executions covering public pages, role-specific sign-in, portal branding, activation failure states, protected routes, and mobile overflow. | Local browser E2E passes. |
| Production web/API | `/api/health`, `/api/public/distribution`, and Android `/api/public/app-update` returned HTTP 200; health reports database `ok`. | Public endpoints reachable. Authenticated business transactions were not performed. |
| Android source | `flutter analyze` reports no issues; all 232 Flutter tests pass. The source includes post-1.0.14 scoped profile-read changes. | Static and automated checks pass. |
| Android release | GitHub Actions built signed universal APK `1.0.15+2015`, package `com.example.skavia`, min SDK 24, target SDK 36. GitHub/Supabase SHA-256: `0a821985bc6d904c20d96d460e161e67db75fb4776157991685b6ad220beeaa4`. Signer SHA-256: `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`, matching the production pin. | GitHub release and production registry published. |
| Current Android distribution | Public distribution and update endpoints report stable/mandatory `1.0.15+2015`. Build `2014` receives a mandatory update; build `2015` reports up to date. The live production APK download matches the registered checksum. | Physical-device runtime testing remains required. |
| Supabase migrations | Local and remote history match through `20261212000009_reversible_archive_controls.sql`. | Current migration set is applied. |
| iOS distribution | Public distribution reports `published=false` and no App Store URL. No signed iOS build or store record was verified. | Not launch-ready for iOS. |
| Device testing | No Android phone or emulator was connected to this workstation. | Sign-in persistence, update installation, push, maps, and device permissions remain unverified on hardware. |
| Payments and operations | No SSLCommerz checkout, callback, refund, restore drill, or alert-routing exercise was run. | External operational gates remain open. |

## Changes and checks completed

- Updated portal E2E assertions to match the explicit Super Admin portal label and verify BITA STUDIO footer branding.
- Kept the public website focused on company/service information and app downloads; retired customer, worker, business, and team-leader web workspaces. Legacy user-workspace URLs now redirect to `/download`; operational user activity remains in Flutter.
- Prepared Android source version/build `1.0.16+2016`; the published production version remains `1.0.15+2015` until the new APK is validated and published.
- Built the signed universal APK candidate at `build/app/outputs/flutter-apk/app-release.apk`. Package `com.example.skavia`, version `1.0.16+2016`, SHA-256 `c8878ae2e61535433a01e7d063c72a590b50b1fcc7cd1c928da614e9d3506831`; its signer matches the existing production certificate pin. It remains unpublished and has not been installed on hardware.
- Published Android version/build `1.0.15+2015` and archived superseded stable build `1.0.14+2014`.
- Verified the GitHub APK checksum and signer against the production registry and pinned certificate.
- Verified production health, current Android distribution metadata, app-update behavior, and Supabase migration parity.

The public portal retirement and metadata changes in this checkout are not deployed to production. The production URL and released APK remain unchanged until their normal release processes are run.

## Required before declaring full production readiness

1. Install `1.0.15+2015` on a physical Android device; test upgrade from `1.0.14`, account restore after force-close, profile/booking access, feed, maps, push permissions, and mandatory-update behavior.
2. Confirm `com.example.skavia` matches the intended Play Console listing and retain release-check evidence for the published checksum and signer.
3. Configure and verify the iOS bundle identity, Firebase/provider configuration, Apple signing, privacy declarations, TestFlight build, and App Store URL before advertising iOS availability.
4. Run documented SSLCommerz sandbox checkout, IPN signature/duplicate callback, refund, and reconciliation tests before live merchant activation.
5. Verify managed backups and a restore drill, uptime alert delivery, support ownership, legal review, and any required independent security/accessibility assessment.

Do not claim full launch approval or third-party certification from source checks alone. Empty marketplace states are correct until verified real services, specialists, and requests are published.
