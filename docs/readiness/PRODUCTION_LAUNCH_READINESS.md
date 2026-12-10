# SKAVIA Production Launch Readiness

**Review date:** 10 December 2026

**Decision:** Not approved for production launch from repository evidence alone.

This document combines repository evidence with read-only provider inspection. Supabase migration history through `20261205000025` is applied and schema/RPC presence was verified; five changed Edge Functions are active. Vercel production and its public distribution API returned HTTP 200; after commit `065dce1`, `/api/health` returned `{"status":"ok","checks":{"database":"ok"}}`. GitHub Actions run `48628525220` published the signed Android `v1.0.8+2008` APK. I downloaded the public release artifact to a temporary file, verified package `com.example.skavia`, version `1.0.8`, build `2008`, and confirmed signer SHA-256 `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`, matching the existing installed release lineage; APK SHA-256 is `096ad12f051c793dd117f66c1dff2bed612ad493a045991e2c84d1e48975d5eb`. The temporary file was removed. The public distribution API still serves `1.0.6+7` until an authorized Super Admin publishes the new release. Only aggregate database counts were queried; the database is non-empty. PITR/backups remain off and no database export was created. Merchant settlement, app-store submissions, physical-device checks, and independent assurance remain unverified.

## Executive status

SKAVIA has a Flutter client, a Next.js portal, Supabase migration/function source, and a GitHub Actions Android release workflow. Provider checks confirm the current Vercel and Supabase production projects and the published Android artifact. They do not prove that every production credential is active, that payment settlement has been exercised, or that legal, security, or app-store approvals have been completed.

| Surface | Evidence in repository | Status |
|---|---|---|
| Web portal | Next.js app; commit `065dce1` is deployed to Vercel `admin-web` on production branch `main`; production domain, distribution API, and `/api/health` return 200 | Web deployment ready; authenticated flows and rollback drill remain |
| Backend | Supabase config, 25 local migrations, Edge Function source | Migrations 22–25 applied; five changed functions deployed; no backup/restore evidence |
| Android | Flutter source, target SDK 36, Android release workflow | Signed `1.0.8+2008` build, analysis and 230 Flutter tests pass; device checks pending |
| Android distribution | GitHub run `48628525220` published `v1.0.8+2008`; package, version, checksum, and signer were verified | Super Admin in-app publication remains pending; no Play upload |
| iOS | Flutter iOS project | No release workflow or signing evidence found |
| Payments | SSLCommerz integration source and 15% / 85% / 0% model | Merchant, acquirer, PCI, refunds and payout evidence missing |
| Certification | No certificate or external audit report found in checked repository | Do not claim certification or compliance |

## Deployment and automatic updates

The checked-in Android workflow runs on manual dispatch or a pushed version tag matching v*.*.*. It builds and signs an APK and creates a GitHub Release. It does not deploy the web app, apply Supabase migrations, deploy Edge Functions, publish to Google Play, or build/publish iOS.

Vercel is linked to GitHub `main`; commit `065dce1` is deployed, and the production health endpoint confirms the web route can query Supabase. GitHub Actions run `48628525220` created signed release `v1.0.8+2008`; the downloaded artifact matched package, version, build number, and the existing signer. The public distribution API still reports `1.0.6+7` until an authorized Super Admin reviews and publishes the new release. That action does not apply database migrations or deploy the website.

## Production gates

1. Confirm the legal entity, operating name, domain ownership, support contacts, and publishing rights.
2. Confirm the real Google Play application ID and signing-key lineage. Source currently declares com.example.skavia; do not change it until existing Play Console history is checked.
3. Identify production Vercel, Supabase, Firebase, DNS and secret-manager projects. Separate dev, preview and production credentials.
4. For future database changes, review the migration diff, retain an available backup/restore path, apply through an approved path, and record post-deployment evidence. Migrations 22–25 were applied after the owner chose to proceed without a backup; do not treat that as a tested recovery plan.
5. Deploy web, backend functions and database with deployment IDs, commit SHA, health checks and rollback references.
6. Obtain SSLCommerz merchant activation; test callbacks, cancellations, duplicate notifications, reconciliation and full/partial refund paths in sandbox.
7. Keep the 15% SKAVIA / 85% worker / 0% broker model. Recover already-paid worker amounts through a recoverable ledger entry and future verified earnings only; never perform unauthorized wallet deductions.
8. Ask the acquirer for PCI validation scope and required SAQ/attestation. Outsourcing payment handling does not automatically remove merchant validation duties.
9. Obtain Bangladesh legal and tax review of privacy, worker/consumer contracts, licensing, taxes, refunds, data transfers and incident duties.
10. Complete security review, independent penetration test and retest, backup restore drill, accessibility review, mobile/web smoke checks and support/on-call runbooks.
11. Increment app build number, verify store identity and signing, complete Play and Apple privacy declarations, submit beta builds and pass store review.
12. Sign a go/no-go decision with release SHA, known risks, rollback owner and monitoring period.

## Current work

This checkout now contains a light-mode, 34-second product walkthrough with the exact repository logo, an ElevenLabs v4 English stock narrator (Huda), synced captions and a sound toggle. The voice is synthetic, not a human studio recording; the approved speech text was checked against a transcript. The reproducible source audio is in `admin-web/scripts/assets`. It also contains an opt-in on-device App Lock using biometric/device PIN, pattern or passcode prompts. App Lock does not replace account sign-in or backend authorization. GitHub Actions built and published the signed Android `1.0.8+2008` APK and all 230 Flutter tests pass, but physical-device and iOS behavior have not been verified.

Flutter resolved `local_auth` and built the Android release after running with the Windows permission needed for the SDK lock file and disabling Kotlin incremental compilation to avoid a cross-drive cache issue. Gradle/AGP/Kotlin compatibility upgrade warnings remain for a future Flutter upgrade.

Five Edge Functions, migrations 22–25, and web commit `065dce1` are live. GitHub release `v1.0.8+2008` is built and its APK package/signature were verified; the public app-update API still serves `1.0.6+7` until Super Admin publication. No production database backup was created; restore capability remains unverified.

## Additional operating evidence still needed

- `/api/health` checks the deployed web route's Supabase connection and returns 503 on a failed check. Configure a monitor and verify alert delivery using [the monitoring runbook](../operations/UPTIME_MONITORING.md); monitoring is not a keep-alive guarantee for Vercel Functions.
- Google sign-in code exists for Flutter and the administrator web app. Firebase/Google Console provider state, authorized domains, Android signing fingerprints, and a real production login plus Supabase sync still require verification. See [authentication production checks](../features/authentication.md#google-sign-in-production-checks).
- The public support line is `01779976858`. No unverifiable office address, response-time SLA, or support email should be advertised unless the operating owner confirms it and configures it.
- Repository evidence does not show an ISO certificate, SOC 2 report, PCI validation evidence, independent security attestation, or WCAG conformance report. Keep those claims off product screens until the relevant independent issuer or assessor provides in-scope evidence.
- Database domain organization is documented in the [schema catalog](../database/SCHEMA_ARCHITECTURE.md); it is a logical catalog over the existing `public` schema, not a live database reorganization. Do not apply a production schema change without an authorized migration and recovery path.

## Follow-up findings

- Local release artifacts were inspected with Android's APK analyzer and signer. The checked-in `1.0.6` universal, ARMv7, and ARM64 APKs are signed with the same certificate; their version codes are `7`, `1007`, and `2007`. The GitHub `1.0.7+8` artifact cannot update the checked-in ARM64 build `2007`; the verified `1.0.8+2008` APK advances every existing build and preserves the signer.
- `pubspec.yaml` now matches the GitHub-built and published compatible universal release `1.0.8+2008`. APK SHA-256: `096ad12f051c793dd117f66c1dff2bed612ad493a045991e2c84d1e48975d5eb`. Super Admin must still inspect and publish that release to the app distribution registry; until then users continue to receive `1.0.6+7`.
- The public download UI now uses the published release record and no longer recommends the old architecture-specific binaries as current. The archived files remain in the repository but are not presented as the new release.
- Web verification for this follow-up passed TypeScript, ESLint, 20 Vitest files / 96 tests, and the optimized Next.js build. Flutter analysis and all 230 Flutter tests also passed after the SDK completed on this Windows checkout. No Flutter source changed in this follow-up beyond the version metadata; GitHub Actions produced the verified APK, and production `/api/health` confirms Supabase connectivity.

See the [evidence register](PRODUCTION_EVIDENCE_REGISTER.md), [security and compliance matrix](SECURITY_AND_COMPLIANCE_MATRIX.md), [release checklist](../deployment/PRODUCTION_CHECKLIST.md), and [deployment workflow diagram](../diagrams/production-release-and-control-evidence.mmd).
