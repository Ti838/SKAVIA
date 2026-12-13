# Production Launch Checklist

> **Historical snapshot:** This checklist predates the current `1.0.14+2014` source changes. Use [End-to-End Production Review](../reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md) for the current rollout order.

Use this as a controlled launch record. A source change or successful APK build does not close provider, store, payment, recovery, or physical-device gates.

**Last evidence review:** 12 December 2026

**Decision:** Hold full customer launch until the pending release and operational gates are signed off.

| Gate | Evidence required | Status |
|---|---|---|
| Android build | GitHub `v1.0.12+2012`, package `com.example.skavia`, signed universal APK, SHA-256 `8d4e8e1348c585ca89754208d6e7a5e9fe4d63c75ba8148edad2c73baa22fea8` | CI passed; [release artifact](https://github.com/Ti838/SKAVIA/releases/tag/v1.0.12) ready |
| Admin Web local source | Latest checkout: 101/101 tests, typecheck, ESLint, and Next.js production build passed; 86 static pages generated | Local verification only. Changes are not shown as committed, pushed, or deployed; production source SHA not checked |
| Android signer | Actual APK signer matches pinned production certificate `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1` | Admin inspection pending; do not publish before it passes |
| Website/app distribution | Super Admin publishes `1.0.12+2012`; public API and website report matching build and checksum | Pending. Current API still reports `1.0.6+7` |
| Android identity | Confirm `com.example.skavia` against existing Play Console listing | Owner confirmation required |
| Android device smoke | Install/upgrade; sign in, force-close/reopen; inspect Feed, map light/dark, retry, language switch, App Lock | Not verified on physical device |
| Web/API reachability | Production HTTP 200, authenticated customer/admin journeys, source SHA, rollback and alert test | Public endpoint reachable; full journey/rollback evidence open |
| Supabase schema | Earlier provider check found history through `20261205000025`; the current checkout adds `20261212000001` and `20261212000002` for Admin invitation/HR permission changes | New migrations are source-reviewed only, not applied or tested against Supabase. Validate on staging and establish verified backup/restore before production |
| Data recovery | Current backup/PITR state, approved backup, and successful restore drill | Open. Earlier check found no managed backup/PITR and no restore evidence |
| Marketplace content | Approved service catalog, public prices, specialist profiles, requirements and support content | Publish only real approved data. Aggregate check: 0 open requirements and 0 available specialist profiles |
| Authentication | Firebase/Google Console providers, authorized domains/fingerprints, Supabase claim sync, session restore after restart | Source updated; real provider/device checks open |
| Feed and map | Online, offline, retry, true empty state, keyless map tiles, attribution, cache and language behavior | Dart analysis and CI build passed; device/runtime checks open |
| Legal and privacy | Counsel-approved entity, contracts, notices, retention/deletion, processor terms and incident duties | Open |
| Security | Access review, threat model, penetration test, remediation and retest | Open; no independent report recorded |
| Payment provider | SSLCommerz merchant approval, production credentials, callbacks, reconciliation and settlement evidence | Open; source integration is not proof of activation |
| PCI validation | Acquirer-defined scope and required SAQ/AOC/ROC or other validation | Open; do not claim PCI compliance |
| Refund ledger | Full and partial proportional 15% / 85% / 0% accounting, idempotency, recoverable balance, future-earnings offsets | Production transaction evidence open; never deduct from a wallet without authorization |
| Android store | Target API, privacy/data safety, content rating, account deletion/support links, Play review | Open |
| iOS store | Apple team, bundle identity, signing, TestFlight, privacy declarations, review | Open; no signed release verified |
| App Lock | Biometric/device-PIN fallback, cancel/retry, timeout and resume behavior on real devices | Source present; physical-device verification open |
| Accessibility | WCAG 2.2 web and mobile assistive-technology review with remediation | Open; no conformance claim supported |
| Certifications | Issuer evidence, exact scope, dates and exclusions for any ISO/SOC/PCI/accessibility claim | No certification evidence recorded; do not advertise a claim |
| Operations | On-call owner, support workflow, monitoring/alert delivery, incident response, rollback and restore runbooks | Open. Confirm the supplied support number `01779976858` is staffed before launch |
| Go/no-go | Signed decision naming release SHA, channel, known risks, rollback owner and monitoring window | Open |

## Release sequence

1. Commit the reviewed source and run the normal CI workflow. Deploy only the intended commit; record the deployed source SHA.
2. For the current Admin/HR schema change, test both migrations on a non-production Supabase project first. Confirm a recoverable production backup and restore procedure before scheduling any production migration.
3. Deploy compatible server code and apply approved migrations in the reviewed order. Verify role-scoped invitation and HR workflows before inviting staff.
4. In Super Admin, import the detected GitHub `v1.0.12` APK. Check package ID, version/build, APK checksum, and the actual signing certificate against the production pin.
5. Publish to the intended channel only after those checks pass. Recheck the public app-update API and website; they must report `1.0.12+2012` and the matching checksum.
6. Install on a physical Android device and verify login persistence, Feed, map, update, and App Lock flows. Record failures and fix them before broad rollout.
7. Publish only verified real catalog items, prices, and specialist/service records. Empty marketplace states are correct while production contains no active records.
8. Complete legal, payment/acquirer, recovery, security, accessibility, support, and store-review gates before opening production transactions or broad customer traffic.
9. Sign and retain the go/no-go record, source SHA, APK checksum, release channel, rollback owner, and monitoring period.

For the current build details and exact Admin steps, see [Android release workflow](../operations/MOBILE_RELEASE_PIPELINE.md) and the [production evidence register](../reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md).
