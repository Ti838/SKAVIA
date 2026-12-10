# Current Production Launch Blockers

This list reflects checkout and read-only CLI evidence reviewed on 10 December 2026. No production database rows were exported or inspected, and no provider-side mutations or deployments were made.

| Gate | Current blocker | Required closure evidence |
|---|---|---|
| Web deploy | Commit `8b84a29` is deployed to Vercel production (`READY`); `https://skavia-bd.vercel.app` and the distribution API returned HTTP 200 | Authenticated portal smoke tests, source-SHA record and tested rollback procedure |
| Backend deploy | Migrations `20261205000022`–`20261205000025` applied; schema/RPC smoke passed; five changed Edge Functions deployed. No backup or export exists | Function-level payment/auth smoke tests and an approved/tested recovery path for future updates |
| Android store / app release | GitHub Actions run `48601797774` published verified APK `v1.0.7+8` with existing signing certificate; no Play upload and Super Admin publication is pending | Publish in-app release through Super Admin; confirm package/signing lineage and physical-device install/upgrade |
| iOS store | No release workflow or signing evidence found | Xcode archive, Apple signing/team, TestFlight test record and App Review outcome |
| App Lock | Flutter analysis and 230 tests pass; signed Android `1.0.7+8` release builds; physical-device and iOS behavior remain unverified | Device checks for biometric/PIN fallback, timeout, cancellation and lifecycle evidence; signed iOS build |
| Payment production | Merchant activation and callback setup unknown | Provider approval, sandbox callback/refund/reconciliation evidence, approved production credentials |
| PCI validation | No validation document found | Acquirer-assigned scope and required SAQ/AOC, ROC/AOC or accepted validation |
| Financial operations | No production reconciliation evidence | Full/partial refund, 15%/85% allocation, recovery ledger, duplicate replay and payout offset evidence |
| Legal and privacy | Terms/privacy documents are drafts | Local counsel approval, data/processor map, retention, consumer/worker terms and tax review |
| Security assurance | No independent pentest report found | Dated report, remediation closure and retest |
| Recovery and support | No executed restore drill or on-call evidence found | Named responders, restore evidence, incident exercise and support escalation |
| Accessibility | No independent conformance report found | Web WCAG 2.2 review and mobile accessibility findings/remediation |

A gate is closed only when evidence is linked in the [Production evidence register](../readiness/PRODUCTION_EVIDENCE_REGISTER.md) and the accountable owner records a date.
