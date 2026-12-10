# Production Evidence Register

**Review date:** 10 December 2026
**Evidence boundary:** On 10 December 2026, checked the local checkout and production providers; queried aggregate production table counts only. Vercel production and its public distribution API returned HTTP 200. Supabase migration history through `20261205000025` is applied, and all five changed Edge Functions are active. GitHub Actions run `48601797774` published the signed Android `v1.0.7+8` APK. The public distribution API still serves `1.0.6+7`, so Super Admin publication remains pending. No database export or individual production records were retrieved. Merchant activation, iOS signing, physical-device checks, and independent assurance remain unverified.

| Claim or control | Evidence in this checkout | Status | Evidence needed |
|---|---|---|---|
| Web production deployment | Commit `8b84a29` pushed to `main`; Vercel deployment `dpl_6zE7BbZ5sv1ULYn3GPjWGpimyWBo` is `READY`, aliases `skavia-bd.vercel.app`, and production HEAD/API requests returned `200` | Deployed and HTTP smoke-tested; full user-flow and rollback exercise remain | Authenticated workflow smoke evidence and tested rollback procedure |
| Web auto-deploy | Vercel project links `Ti838/SKAVIA`, root `admin-web`, production branch `main`; push produced the ready production deployment | Verified for this commit | Retain deployment ID, source SHA and rollback record |
| Supabase binding | CLI links project `mfsrvtvgjrwrwapkmlxg`, status `ACTIVE_HEALTHY` | Production project confirmed | Confirm owner, region, access policy and backup/restore evidence |
| Backup and PITR | PITR is disabled and no managed backup was listed; no export was created | Owner chose to proceed without backup; restore capability remains unverified | Configure managed backups or record an approved external backup and restore drill |
| Production data footprint | Aggregate counts show 2 users, 2 customer profiles, 5 sessions, 71 audit logs, 6 releases and 117 release events; payments, projects, reviews, service requests, refunds and worker earnings are 0 | Non-empty production database; no individual records queried | Recheck counts after launch and retain recovery evidence |
| Remote migrations | Supabase migration history lists `20261205000022` through `20261205000025` as applied; read-only schema/RPC smoke check passed | Applied and verified | Record release/source SHA and post-deploy smoke evidence |
| Edge Functions | Five changed functions deployed: `analyze-requirement` v12, `create-sslcommerz-session` v10, `send-push-notification` v10, `sync-firebase-auth` v4, `verify-sslcommerz-ipn` v12; all retain `verify_jwt=false` | Active versions verified; no function-level live transaction test run | Smoke evidence, source SHA mapping and rollback versions |
| Android release | GitHub release `v1.0.7` contains `skavia-latest.apk` (48,478,757 bytes, SHA-256 `c4cd188ea6d64089b41dd30826ee825b1e0d668c93a46c5aa72f195b3f2dd0ff`); package `com.example.skavia`, version `1.0.7+8`, target SDK 36; signing certificate matches the checked-in `1.0.6+7` APK | Published CI artifact and signing continuity verified; device install/upgrade not tested | Super Admin publication, physical-device install/upgrade evidence and store review |
| Android store identity | Source application ID is com.example.skavia | Owner confirmation required | Match existing Play Console listing and signing lineage before upload |
| Android target API | Target SDK 36 is set in source | Source setting only | Inspect final release artifact and Play pre-launch report |
| Android automatic update | GitHub workflow run `48601797774` succeeded and published `v1.0.7`; `skavia-latest.apk` is 48,478,757 bytes, SHA-256 `c4cd188ea6d64089b41dd30826ee825b1e0d668c93a46c5aa72f195b3f2dd0ff`, package `com.example.skavia`, version `1.0.7+8`, target SDK 36. Signing cert matches the checked-in APK | GitHub asset verified; Super Admin publication remains pending | Review release notes/artifact, then publish through Super Admin and verify the public distribution API advances |
| iOS release | Flutter iOS project; no iOS release workflow found | Not verified | Apple team, bundle ID, signing, Xcode archive, TestFlight report, App Review result |
| App Lock | Root gate, OS authentication service, Settings control and Android/iOS setup are present; Flutter dependencies resolved; Android release build and all 230 Flutter tests pass | Android build verified locally; physical-device and iOS behavior not verified | Device matrix for biometric/PIN fallback, cancel/retry, timeout and lifecycle behavior; iOS signed build |
| Website APK assets | Public distribution API currently returns stable `1.0.6+7`; GitHub `v1.0.7` asset is available but not yet published through the Super Admin release flow | Existing users will continue to see `1.0.6+7` until Super Admin publishes the new build | Publish release, then recheck API version/checksum and website download |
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
