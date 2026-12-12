# SKAVIA End-to-End Production Review

**Review date:** 13 December 2026

**Environment:** Production Vercel project and linked Supabase project `mfsrvtvgjrwrwapkmlxg`

**Decision:** Web checks pass and Android `1.0.15+2015` has a locally signed release candidate whose signer matches production. The public Android registry remains on `1.0.14+2014`; do not publish the candidate as stable until it is installed and exercised on a physical Android device. iOS is not published. Payment transactions and several operational launch gates are also unverified, so this is not a full customer-launch approval.

## Scope and evidence

This review covers the current web and Flutter source, Android release candidate metadata, Supabase migration history, and public production endpoints. It did not read or change customer records, retrieve secret values, run payment transactions, or mutate production release records.

| Area | Verified evidence | Status |
|---|---|---|
| Admin Web source | ESLint, TypeScript typecheck, 109 Vitest tests, and optimized Next.js build pass; build generated 93 routes. | Source checks pass. |
| Browser journeys | Playwright passed all 12 desktop/mobile executions covering public pages, role-specific sign-in, portal branding, activation failure states, protected routes, and mobile overflow. | Local browser E2E passes. |
| Production web/API | `/api/health`, `/api/public/distribution`, and Android `/api/public/app-update` returned HTTP 200; health reports database `ok`. | Public endpoints reachable. Authenticated business transactions were not performed. |
| Android source | `flutter analyze` reports no issues; all 232 Flutter tests pass. The source includes post-1.0.14 scoped profile-read changes. | Static and automated checks pass. |
| Android candidate | Signed universal APK `1.0.15+2015`, package `com.example.skavia`, min SDK 24, target SDK 36. Local SHA-256: `5660498594e38b601486df3fd01875166ec897e876785b3ac7782bef133b9cc6`. Signer SHA-256: `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`, matching the production pin. | Built locally; not uploaded or published. |
| Current Android distribution | Public distribution and update endpoints report stable `1.0.14+2014`, mandatory, with its published checksum and signer. Installed build `2014` reports up to date. | Production remains on `1.0.14`; the `1.0.15` candidate needs physical-device testing and Super Admin publication. |
| Supabase migrations | Local and remote history match through `20261212000009_reversible_archive_controls.sql`. | Current migration set is applied. |
| iOS distribution | Public distribution reports `published=false` and no App Store URL. No signed iOS build or store record was verified. | Not launch-ready for iOS. |
| Device testing | No Android phone or emulator was connected to this workstation. | Sign-in persistence, update installation, push, maps, and device permissions remain unverified on hardware. |
| Payments and operations | No SSLCommerz checkout, callback, refund, restore drill, or alert-routing exercise was run. | External operational gates remain open. |

## Changes and checks completed

- Updated portal E2E assertions to match the explicit Super Admin portal label and verify BITA STUDIO footer branding.
- Added browser checks for the dedicated Customer, Worker, Business, and Team Leader login labels and removed chooser.
- Reserved Android version/build `1.0.15+2015` so post-release mobile privacy fixes can be delivered through the app updater instead of reusing build `2014`.
- Built and verified the signed Android candidate without exposing or changing signing credentials.
- Verified production health, current Android distribution metadata, app-update behavior, and Supabase migration parity.

## Required before declaring full production readiness

1. Install the `1.0.15+2015` candidate on a physical Android device; test upgrade from `1.0.14`, account restore after force-close, profile/booking access, feed, maps, push permissions, and mandatory-update behavior.
2. Confirm `com.example.skavia` matches the intended Play Console listing and verify the candidate checksum and signer in the release-management workflow. Only then create/publish the GitHub release and publish it in the production release registry.
3. Configure and verify the iOS bundle identity, Firebase/provider configuration, Apple signing, privacy declarations, TestFlight build, and App Store URL before advertising iOS availability.
4. Run documented SSLCommerz sandbox checkout, IPN signature/duplicate callback, refund, and reconciliation tests before live merchant activation.
5. Verify managed backups and a restore drill, uptime alert delivery, support ownership, legal review, and any required independent security/accessibility assessment.

Do not claim full launch approval or third-party certification from source checks alone. Empty marketplace states are correct until verified real services, specialists, and requests are published.
