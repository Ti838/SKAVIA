# SKAVIA Production Launch Readiness

**Review date:** 10 December 2026

**Decision:** Not approved for production launch from repository evidence alone.

This document combines repository evidence with read-only provider inspection. Supabase migrations `20261205000022`–`20261205000025` have been applied and schema/RPC presence verified; five changed Edge Functions have been deployed. Only aggregate table counts were queried. PITR/backups remain off, no database export was created, and no production web deployment or GitHub APK release has been made from this checkout. Merchant settlement, store consoles and independent assurance remain unverified.

## Executive status

SKAVIA has a Flutter client, a Next.js portal, Supabase migration/function source, and a GitHub Actions Android release workflow. This checkout does not prove that the current source is deployed, that remote migrations match local files, that production credentials are active, or that external certification has been completed.

| Surface | Evidence in repository | Status |
|---|---|---|
| Web portal | Next.js app; Vercel project `admin-web` links `Ti838/SKAVIA`, root `admin-web`, production branch `main` | Current workspace changes are not pushed/deployed; successful production build/checks pass locally |
| Backend | Supabase config, 25 local migrations, Edge Function source | Migrations 22–25 applied; five changed functions deployed; no backup/restore evidence |
| Android | Flutter source, target SDK 36, Android release workflow | Signed `1.0.7+8` build, analysis and 230 Flutter tests pass; device checks pending |
| Android distribution | Workflow builds signed APK and creates a GitHub Release on manual dispatch or matching version tag | Does not upload to Google Play |
| iOS | Flutter iOS project | No release workflow or signing evidence found |
| Payments | SSLCommerz integration source and 15% / 85% / 0% model | Merchant, acquirer, PCI, refunds and payout evidence missing |
| Certification | No certificate or external audit report found in checked repository | Do not claim certification or compliance |

## Deployment and automatic updates

The checked-in Android workflow runs on manual dispatch or a pushed version tag matching v*.*.*. It builds and signs an APK and creates a GitHub Release. It does not deploy the web app, apply Supabase migrations, deploy Edge Functions, publish to Google Play, or build/publish iOS.

Vercel project inspection confirms the GitHub repository and production branch `main`; this source revision has not yet been pushed or shown as a successful production deployment. An in-app release check is separate from an app-store release. The Super Admin release action does not apply database migrations or deploy the website.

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

This checkout now contains a light-mode product walkthrough with the exact repository logo, synthetic English narration, captions and a sound toggle. It also contains an opt-in on-device App Lock using biometric/device PIN, pattern or passcode prompts. App Lock does not replace account sign-in or backend authorization. The signed Android `1.0.7+8` APK now builds locally and all 230 Flutter tests pass, but physical-device and iOS behavior have not been verified.

Flutter resolved `local_auth` and built the Android release after running with the Windows permission needed for the SDK lock file and disabling Kotlin incremental compilation to avoid a cross-drive cache issue. Gradle/AGP/Kotlin compatibility upgrade warnings remain for a future Flutter upgrade.

Five Edge Functions and migrations 22–25 are live. The source changes remain local and unpushed; Vercel production still has the prior source, and the GitHub APK workflow has not yet run. The checked-in public APK remains `1.0.6+7`.

See the [evidence register](PRODUCTION_EVIDENCE_REGISTER.md), [security and compliance matrix](SECURITY_AND_COMPLIANCE_MATRIX.md), [release checklist](../deployment/PRODUCTION_CHECKLIST.md), and [deployment workflow diagram](../diagrams/production-release-and-control-evidence.mmd).
