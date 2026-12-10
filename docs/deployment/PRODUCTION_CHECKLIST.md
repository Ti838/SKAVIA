# Production Launch Checklist

Use this as a controlled release record. Every gate must have an evidence link, owner and completion date before real customer traffic or production payments.

| Gate | Required evidence | Owner | Status |
|---|---|---|---|
| Legal entity and product identity | Registered entity, domains, verified support contacts and publishing rights | Founder + counsel | Open |
| Android identity | Match source application ID to existing Play listing and signing lineage | Release owner | Open |
| iOS identity | Bundle ID, Apple Developer team, signing and App Store Connect ownership | Release owner | Open |
| Production hosting | Commit `8b84a29` is deployed to Vercel production; `https://skavia-bd.vercel.app` returns 200. Authenticated workflow smoke and rollback drill remain | Platform owner | Deployed; smoke/rollback open |
| Production secrets | Secret-name inventory, provider access list and rotation date; no values in repo | Security owner | Open |
| Supabase schema | Migrations `20261205000022`–`20261205000025` applied and schema/RPC smoke check passed; PITR and managed backup are off, no export was made, and no restore drill is recorded | Backend owner | Applied; recovery evidence open |
| Edge Functions | Five changed functions deployed with configured auth mode; record source/version mapping, run production smoke checks and document rollback | Backend owner | Deployed; smoke evidence open |
| Privacy and law | Counsel-approved data map, notices, retention/deletion, processor terms, rights and incident process | Privacy owner + counsel | Open |
| Cyber security | Threat model, access review, scans, independent penetration test and closed retest | Security owner | Open |
| Payment provider | Merchant approval, sandbox evidence, verified callbacks and reconciliation runbook | Finance + payment owner | Open |
| PCI validation | Acquirer-assigned scope and completed SAQ/AOC, ROC/AOC or required validation | Finance + security owner | Open |
| Refund ledger | Full/partial 15% / 85% / 0% calculations, idempotency, recoverable balance and verified-earning offset | Finance + backend owner | Open |
| Mobile builds | Flutter analysis and 230 tests pass; CI GitHub Release `v1.0.7+8` APK verified against the existing signing certificate | Mobile owner | CI artifact verified; device smoke open |
| App distribution | GitHub APK `v1.0.7+8` is ready; public distribution API still serves `1.0.6+7` until Super Admin reviews and publishes the release | Release owner | Pending Super Admin publish |
| Android store | Target API, privacy/data safety, content rating, account deletion/support URLs and review acceptance | Release owner | Open |
| iOS store | Xcode archive, TestFlight matrix, privacy declarations and review acceptance | Release owner | Open |
| App Lock | Biometric/device PIN fallback, timeouts, cancel/retry and resume behavior on real devices | Mobile owner | Open |
| Accessibility | WCAG 2.2 AA web review and mobile assistive-technology review | Product + reviewer | Open |
| Operations | Named on-call, severity/incident process, backup restore drill, alerts and support staffing | Operations owner | Open |
| Go/no-go | Signed decision, source SHA, known risks, rollback owner and monitoring criteria | Founder + release owners | Open |

## Release sequence

1. Freeze scope and review the exact source commit.
2. Resolve dependencies, run the project's release checks, and create signed builds in CI.
3. Review schema/API changes, back up production, and apply migrations through an approved path.
4. Deploy web, database and backend functions with health checks and rollback references.
5. Validate provider sandbox, payment callbacks, refunds and settlement ledgers before live transactions.
6. Submit mobile builds to internal/beta tracks and validate on physical devices.
7. Start with a limited cohort and monitor crashes, payment discrepancies, queue failures, abuse and support.
8. Expand only after the signed go/no-go review.

This checklist is a plan. It does not claim that any gate has passed.
