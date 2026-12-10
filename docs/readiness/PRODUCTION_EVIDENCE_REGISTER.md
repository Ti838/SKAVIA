# Production Evidence Register

**Review date:** 10 December 2026
**Evidence boundary:** Checked the local checkout and provider CLI state; queried aggregate production table counts only. Applied Supabase migrations `22`–`25` and deployed five changed Edge Functions. No database export or individual production records were retrieved. Web deployment and GitHub APK release remain pending. Merchant accounts, iOS signing, and independent assurance remain unverified.

| Claim or control | Evidence in this checkout | Status | Evidence needed |
|---|---|---|---|
| Web production deployment | Vercel links `admin-web` to `Ti838/SKAVIA`, root directory `admin-web`, production branch `main`; domain is `https://skavia-bd.vercel.app` | Current workspace changes are not pushed or deployed | Reviewed source commit, deployment ID, health check and rollback target |
| Web auto-deploy | Vercel project reports GitHub repository `Ti838/SKAVIA` and production branch `main` | Integration target confirmed; this source revision is not deployed | Production deployment record showing source SHA and successful health check |
| Supabase binding | CLI links project `mfsrvtvgjrwrwapkmlxg`, status `ACTIVE_HEALTHY` | Production project confirmed | Confirm owner, region, access policy and backup/restore evidence |
| Backup and PITR | PITR is disabled and no managed backup was listed; no export was created | Owner chose to proceed without backup; restore capability remains unverified | Configure managed backups or record an approved external backup and restore drill |
| Production data footprint | Aggregate counts show 2 users, 2 customer profiles, 5 sessions, 71 audit logs, 6 releases and 117 release events; payments, projects, reviews, service requests, refunds and worker earnings are 0 | Non-empty production database; no individual records queried | Recheck counts after launch and retain recovery evidence |
| Remote migrations | Supabase migration history lists `20261205000022` through `20261205000025` as applied; read-only schema/RPC smoke check passed | Applied and verified | Record release/source SHA and post-deploy smoke evidence |
| Edge Functions | Five changed functions deployed: `analyze-requirement` v12, `create-sslcommerz-session` v10, `send-push-notification` v10, `sync-firebase-auth` v4, `verify-sslcommerz-ipn` v12; all retain `verify_jwt=false` | Active versions verified; no function-level live transaction test run | Smoke evidence, source SHA mapping and rollback versions |
| Android release | Local signed `1.0.7+8` APK built; package `com.example.skavia`, target SDK 36; signing certificate matches the checked-in `1.0.6+7` APK | Build and signature verified locally; device install/upgrade not tested | CI artifact, device install/upgrade smoke evidence and store review |
| Android store identity | Source application ID is com.example.skavia | Owner confirmation required | Match existing Play Console listing and signing lineage before upload |
| Android target API | Target SDK 36 is set in source | Source setting only | Inspect final release artifact and Play pre-launch report |
| Android automatic update | GitHub workflow runs on manual dispatch or `v*.*.*` tag; all four signing secret names are configured; local signed `1.0.7+8` APK is ready | GitHub workflow has not run; checked-in website APK remains `1.0.6+7` | Successful CI/GitHub Release, checksum and Super Admin release publication |
| iOS release | Flutter iOS project; no iOS release workflow found | Not verified | Apple team, bundle ID, signing, Xcode archive, TestFlight report, App Review result |
| App Lock | Root gate, OS authentication service, Settings control and Android/iOS setup are present; Flutter dependencies resolved; Android release build and all 230 Flutter tests pass | Android build verified locally; physical-device and iOS behavior not verified | Device matrix for biometric/PIN fallback, cancel/retry, timeout and lifecycle behavior; iOS signed build |
| Website APK assets | Checked-in public download assets and staged manifest still describe `1.0.6+7`; `1.0.7+8` remains only in ignored local build output | New APK is not staged or published | Release review, checksum manifest, static/API distribution alignment and deployment record |
| Automated checks | Admin web typecheck, lint, tests (20 files / 96 tests), and production build passed; Flutter analysis and tests (230 tests) passed | Local checks pass | CI run tied to reviewed source SHA and production smoke checks |
| Live payments | SSLCommerz integration source exists | Merchant state unknown | Merchant approval, production credential names/access, callback setup and reconciliation evidence |
| PCI validation | No SAQ, AOC, ROC, QSA report or acquirer acceptance letter found | No validation evidence | Acquirer-assigned scope and required completed validation |
| Refund controls | Refund source and 15% / 85% / 0% rule exist | Remote behavior unverified | Approved transaction reconciliation for full/partial refunds, recovery ledger, duplicate retries and offsets |
| Security assurance | Security source/docs exist | Independent assessment absent | Dated penetration report, remediation owners and retest closure |
| Legal/privacy | Terms/privacy alignment draft exists | Draft only | Counsel-approved terms, privacy notice, data map, retention schedule, processor terms |
| Certificates/attestation | No certificate or independent report found | No claim may be made | Issuer, scope, systems, dates, exclusions, report/certificate and surveillance plan |
| Recovery/operations | Documentation exists; no executed restore drill found | Not proven | Named responders, approved runbooks, tested restore, incident exercise and recovery objectives |
| Accessibility | UI source and design tokens exist | Not assessed | WCAG 2.2 web review and mobile assistive-technology findings/remediation |

## Evidence handling

“Source present” proves only that code or configuration is visible in this checkout. It does not prove compilation, provider acceptance, current production behavior, or independent assurance.

Change a status only when dated, attributable evidence is linked from the release record. Never store private keys, customer data, card data, authentication tokens, or secret values here.
