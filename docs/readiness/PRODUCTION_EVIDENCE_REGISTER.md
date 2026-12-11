# Production Evidence Register

**Review date:** 11 December 2026

**Evidence boundary:** Repository state, GitHub Actions/release metadata, production public endpoints, and aggregate database counts only. No individual production records, secrets, or credentials were retrieved.

| Claim or control | Evidence | Status | Evidence still needed |
|---|---|---|---|
| Android APK build | [GitHub Actions run 48742574755](https://github.com/Ti838/SKAVIA/actions/runs/48742574755) passed. Release [v1.0.12](https://github.com/Ti838/SKAVIA/releases/tag/v1.0.12), package `com.example.skavia`, version/build `1.0.12+2012`, size `50,980,699` bytes, SHA-256 `8d4e8e1348c585ca89754208d6e7a5e9fe4d63c75ba8148edad2c73baa22fea8` | Signed universal GitHub artifact exists | Super Admin inspection of APK metadata and actual signer against the pinned production signer; physical device install/upgrade |
| Android release publication | Production app-update API returned HTTP 200 on 11 Dec and reported stable `1.0.6+7` | `v1.0.12` is not yet in the customer distribution registry | Import, validate, and publish in Super Admin; recheck website metadata and update API |
| App identity and signer pin | Release registry reports package `com.example.skavia` and pinned signer `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1` | Existing production lineage known; new artifact signer not independently extracted in this review | Release inspector must confirm signer equality before publication; owner must confirm Play Console identity |
| Web/API reachability | Production public distribution route and health checks returned HTTP 200 in provider checks | Reachable; this does not prove every authenticated user journey | Authenticated workflow smoke tests, deployment source SHA, alert delivery, rollback exercise |
| Supabase migrations | Earlier read-only provider check showed migrations through `20261205000025` applied | Confirmed at that check; current Android release adds no migration | Record new migration/source mapping only when a database change is actually deployed |
| Edge Functions | Earlier provider check found five changed functions active: `analyze-requirement` v12, `create-sslcommerz-session` v10, `send-push-notification` v10, `sync-firebase-auth` v4, and `verify-sslcommerz-ipn` v12 | Deployment versions confirmed; no live transaction was performed | Function smoke evidence, source SHA mapping, and rollback versions |
| Marketplace activity | Aggregate production query on 11 Dec found `0` open requirements and `0` available specialist profiles | Feed/map have no genuine matching records to show at that time; no demo rows were inserted | Recheck after authorized real listings and profiles are published |
| Other production data | Aggregate query on 10 Dec recorded 2 users, 2 customer profiles, 5 sessions, 71 audit logs, 6 releases, and 117 release events | Database is not empty; no individual records were read | Reconcile fresh aggregate counts before a later data migration |
| Backup and recovery | PITR/managed backup was disabled/not listed in the earlier provider check; no export or restore drill was performed | Recovery capability is unverified; this app release did not alter the database | Establish an approved backup path and complete a restore drill before future production migrations |
| Authentication/session behavior | Source waits for Firebase restored auth state and syncs claims before routing; targeted Dart analysis reports no issues | Code analysis passed; actual sign-in persistence after app restart is unverified on a physical device | Install `1.0.12`, sign in, force-close/reopen, and record result; verify Google/Firebase provider configuration |
| Feed behavior | Source distinguishes fetch/session failure from a valid empty list; targeted Dart analysis reports no issues | Error handling is represented in source; live Feed journey not exercised | Device check under online/offline/retry and after real records exist |
| Map service | Both full map and preview use OpenFreeMap vector styles, disk caching, OSM fallback attribution, and retry UI; targeted Dart analysis and Android release build passed | No API key is required by the selected public styles; external tile availability is not guaranteed by SKAVIA | Physical device rendering, attribution inspection, offline/cache behavior, and usage suitability review |
| Service catalog | Source restricts visible service rows/public prices to approved published database content | Fake/unapproved customer-facing catalog entries are not intended to be shown | Confirm real service records and price approvals in production without adding demo data |
| App Lock | Feature exists in source and was covered in earlier source/build work | No physical-device or iOS behavior verified in this review | Verify biometric/device-PIN fallback, cancel/retry, lifecycle, and timeout behavior on devices |
| Payments and refunds | SSLCommerz source integration and 15% / 85% / 0% calculation model exist | Merchant activation, settlement, refund, and reconciliation are unverified | Acquirer/merchant approval, sandbox and production evidence, idempotency, and ledger reconciliation |
| Security and legal assurance | Repository includes security/legal materials; no independent report or certificate was found | No independent assurance or certification claim supported | Dated penetration test and retest, counsel review, issuer certificate/report with exact scope |
| iOS and app stores | Flutter iOS project exists | No signed iOS build, TestFlight/Play review, or store approval verified | Signing, identity, privacy declarations, pre-launch checks, and store review |

## Evidence handling

Source code proves implementation is present in this checkout, not that a provider accepted it or a physical device behaved correctly. A successful CI build proves the APK compiled and was signed by the configured workflow; Super Admin must still inspect its actual package metadata and certificate before publishing it.

Update this register only with dated, attributable evidence. Never store private keys, customer data, card data, authentication tokens, or secret values here.
