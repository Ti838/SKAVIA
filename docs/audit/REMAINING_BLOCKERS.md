# Current Production Launch Blockers

> **Historical snapshot:** The rows below record the 11 December baseline. See [End-to-End Production Review](../readiness/END_TO_END_PRODUCTION_REVIEW.md) for the current release and migration state.

**Evidence review:** 11 December 2026. This register uses source review, successful CI release metadata, public production API checks, and aggregate database counts. It does not represent a physical-device test, legal opinion, provider transaction, or independent audit.

| Gate | Current finding | Required closure evidence |
|---|---|---|
| Android customer release | Signed GitHub `v1.0.12+2012` is ready. Production app-update API still reports `1.0.6+7`. | Super Admin imports the build, verifies package/version/checksum and pinned signing certificate, publishes it, then public API reports `1.0.12+2012`. |
| Android device behavior | Auth restore, Feed errors/empty state, vector map, and retry flows are updated in source; targeted Dart analysis and CI build passed. | Install on a physical device; verify sign-in after force-close/reopen, map light/dark/retry, Feed, app update and App Lock. |
| Android identity | Source package is `com.example.skavia`; production release record pins a signing certificate. | Owner confirms Play Console identity; Admin validator confirms the new APK signer matches the production pin. |
| Web and backend operations | Public Vercel health/distribution endpoints returned HTTP 200. Earlier provider check verified migrations through `20261205000025` and five changed Edge Function versions. | Authenticated user journeys, payment/auth function smoke checks, source-SHA mapping and rollback record. This app release needs no database migration. |
| Marketplace data | Aggregate check: 0 open requirements and 0 available specialist profiles. No demo records were inserted. | Publish genuine verified profiles and service requirements; confirm real catalog content and approved public prices. |
| Recovery | Earlier provider check found PITR/managed backup not enabled/listed and no restore drill. Aggregate counts also show existing user/audit/release data. | Establish an approved backup path and prove restore before future production migrations. |
| Google/Firebase sign-in | Code waits for restored Firebase auth state and synchronizes claims before routing. Provider configuration/device session persistence are not verified. | Confirm provider settings, domains, fingerprints and a real restart/reopen sign-in journey. |
| Payments/refunds | SSLCommerz code and the 15% / 85% / 0% model exist; production merchant and transaction evidence are absent. | Merchant/acquirer approval; sandbox callbacks, settlement, refund/replay, reconciliation, ledger recovery and payout-offset evidence. |
| PCI and security | No PCI validation or independent penetration report found. | Acquirer-assigned PCI scope/validation and independent security test with closed retest findings. |
| Legal and privacy | Repository policies are drafts; legal approvals are not recorded. | Qualified Bangladesh counsel review, data/processor map, retention/deletion, consumer/worker terms and incident duties. |
| Certifications | No in-scope ISO, SOC, PCI, or accessibility certification evidence found. | Obtain the appropriate independent evidence before making any certification or conformance claim. |
| iOS and app stores | No signed iOS release or store-review evidence verified. | Confirm store identity, signing, privacy declarations, physical-device checks and review results. |
| Operations/accessibility | Support staffing, alert delivery, restore/incident drills and accessibility review remain unverified. | Name on-call/support owners; test monitoring/restore/incident paths; complete WCAG/mobile accessibility review. |

A gate is closed only when dated evidence is linked in the [Production evidence register](../readiness/PRODUCTION_EVIDENCE_REGISTER.md) and the accountable owner records completion. The full decision and customer-facing next steps are in [Production launch readiness](../readiness/PRODUCTION_LAUNCH_READINESS.md).
