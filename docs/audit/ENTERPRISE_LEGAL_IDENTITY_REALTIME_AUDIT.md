# SKAVIA Enterprise, Legal, Identity & Cross-Platform Audit

> **Historical snapshot:** Use the 12 December [End-to-End Production Review](../readiness/END_TO_END_PRODUCTION_REVIEW.md) for current release, migration, and provider evidence. Detailed requirement matrices below remain source-review material, not certification.

**Baseline review date:** 2026-12-09

**Follow-up evidence:** 2026-12-11
**Scope:** Local source and documentation review for the legal/identity/security/governance, full-system, and web/mobile unified-experience requirements.
**Boundary:** The detailed matrices below record the 9 December baseline source audit and its follow-up, not a fresh line-by-line review of every legal/security requirement. Subsequent checks on 11 December verified successful signed Android GitHub release `v1.0.12+2012` (run `48742574755`), while the production app-update API still returned `1.0.6+7`; Super Admin publication remains pending. Earlier provider checks verified migrations through `20261205000025` and five changed Edge Functions. Aggregate production checks found zero open requirements and zero available specialist profiles; earlier aggregate counts also show the database contains user, audit, release and session records. No individual production records were read or exported. Physical-device tests, backup/restore evidence, legal approval, and independent security certification remain open. For current operational status, use [Production Launch Readiness](../readiness/PRODUCTION_LAUNCH_READINESS.md) and the [Production Evidence Register](../readiness/PRODUCTION_EVIDENCE_REGISTER.md).

## Executive assessment

SKAVIA is an existing multi-surface product, not a blank prototype. The local repository contains a Flutter app, a Next.js web application with public, management, staff, and user portal routes, Supabase migrations and Edge Functions, Firebase authentication integration, payment and messaging code, and an established set of admin permissions and financial controls.

The follow-up implementation added versioned legal documents and server-recorded mobile consent, and added active portal refresh plus Flutter booking/payment subscriptions. End-user privacy/data-rights workflows, a complete identity/session event model, a tamper-evident audit fingerprint, electronic-signature workflows, and broader web/mobile event-driven synchronization remain open. Presence in source does not demonstrate operation against the current database or providers.

## 1. Existing vs. missing feature matrix

| Area | Local source finding | Classification | Evidence / verification limit |
|---|---|---|---|
| Public website | Marketing, service discovery, about, business, careers, contact, FAQs, terms, privacy, app download, sitemap and robots routes exist. | Partially implemented | There are public terms and privacy pages; no cookie policy/consent surface was found. Responsive, accessibility and SEO behavior was not manually checked at target breakpoints. |
| Management web | Admin workspaces cover Super Admin, staff/HR, finance, support, disputes, verifications, services, teams, reports, security and releases. API route guards and permission contracts exist. | Implemented in source; live verification pending | No production access test or current hosting deployment check was performed. |
| Customer / worker / business / team web portals | User portal routes and server APIs exist for customer, worker, business and team leader experiences. | Implemented in source; parity incomplete/unverified | Current route presence does not establish complete feature parity or account/session behavior. |
| Flutter app | Feature areas include authentication, customer, worker, business billing, team projects, chat, notifications, profile, reviews, diagnostics and updates. | Implemented in source; device workflows unverified | Source includes 53 feature screen files. No device-by-device visual or cross-platform end-to-end test was run for this audit. |
| Backend and data | Firebase identity is connected to Supabase; the local migration chain now contains 25 migrations and five Edge Functions. | Implemented locally; database runtime unverified | Latest migrations are not applied or runtime-verified here. No SQL runtime check was run. |
| Authentication and sessions | Firebase login/OTP bridges, admin passkeys/step-up, `user_sessions`, admin login events, session revocation and invitation token hashes are present. | Partially implemented | Admin controls are stronger than the general-user device/session lifecycle. Cross-app revocation and real provider handshakes were not exercised. |
| Real-time updates | Flutter chat and customer dashboard subscribe to Supabase changes; customer, worker, business, and team web portals refresh from authenticated APIs every 15 seconds while visible and on focus. | Partial | Web uses polling rather than push subscriptions. Realtime publication and Firebase JWT authorization were not verified against the live project. Other mobile workflows rely on existing refresh/notification behavior. |
| Offline resilience | Flutter has an offline queue and status banner; scanned call sites queue profile, address and complaint operations. It uses local cache and retry metadata. | Partial | Queue persistence encryption, conflict handling, operation-level replay idempotency and device migration behavior were not verified. Sensitive operations should remain server-confirmed. |
| Payments and refunds | Server-side checkout/settlement, 15% / 85% allocation, refund Maker-Checker flow and immutable financial ledgers exist in source. | Implemented in source; live verification pending | Migration 24 adds proportional refund recovery but is not runtime-verified in this audit. Payout disbursement remains manual / provider-dependent. |
| Notifications and communications | In-app notifications, FCM dispatch, email/SMS providers and delivery logging are represented in source. | Provider-dependent | Delivery credentials, actual provider callbacks and retries were not verified. |
| Operations and analytics | Admin reports, security incidents, backup verification records, API/deployment runbooks and Android release workflow exist. | Partial | No current backup restore evidence, external error monitoring, web CI/security scan, performance baseline or cross-platform E2E run was verified. |

## 2. Legal and policy requirements matrix

| Requirement group | Current status | Finding |
|---|---|---|
| Terms of Service and Privacy Policy | Implemented in source; counsel and database rollout required | Migration 25 adds immutable version history and consent evidence. Web policy routes and Flutter policy sheet read effective published versions; registration records accepted policy IDs and hashes. No policy text is seeded or approved. |
| Refund, commission, payout and worker recovery | Partial | Product behavior and technical documentation exist, including the unchanged 15/85/0 model. A versioned, user-accepted legal policy for these topics was not found. |
| Verification / identity, electronic communications, account suspension and appeals | Partial / missing as formal policy | Related technical flows exist, but no versioned policy set and acceptance workflow was found. |
| Cookie Policy, Acceptable Use, Community Guidelines, Customer/Worker/Business/Team Leader/Organization agreements, IP/content ownership/licensing, prohibited services, data retention/deletion, incident/breach response | Missing as a versioned legal framework | No corresponding complete policy catalogue and re-acceptance workflow was found. |
| Legal approval and jurisdiction | Requires qualified counsel and owner decisions | The terms page states Bangladesh/Dhaka jurisdiction and includes specific operational/legal claims and a personal email contact. These require owner and qualified Bangladesh counsel review before being treated as approved legal terms. |

The repo contains a document explicitly marked draft and requiring legal sign-off: [TERMS_AND_PRIVACY_ALIGNMENT.md](../legal/TERMS_AND_PRIVACY_ALIGNMENT.md). It accurately warns against claiming legal approval. That warning needs to be reflected in the public policy publishing workflow.

## 3. Digital identity and fingerprint architecture

**Already present:** Firebase UID-to-user mapping; verified email/phone flows; `user_sessions` fields for session, device, app version, IP and lifecycle; admin passkey credentials and WebAuthn challenges; admin login events with surface, outcome, MFA method, IP and user agent; OTP rate-limit/HMAC handling; hashed invitation tokens.

**Missing or incomplete:** a consent-backed device registry and user-facing session/device management; consistent auth/login/logout/recovery events across mobile and web; stable request/correlation IDs; actor role and safe before/after change summaries in the general audit event; published purpose and retention limits for IP/device data; and a cryptographic event integrity hash or hash chain. A device or IP fingerprint must remain a security signal, never identity proof.

## 4. Consent and agreement lifecycle

**Observed:** Flutter registration presents one checkbox for Terms and Privacy; privacy settings expose profile visibility, phone sharing and a `data_sharing_consent` flag. The user table migration defaults `data_sharing_consent` and phone sharing to `true` in its JSON default.

**Follow-up:** migration 25 adds append-only policy consent events with policy ID/content hash, timestamp, source, app version and session claim. Flutter registration loads current published Terms and Privacy versions, records acceptance and stops when effective versions are unavailable. A material-change reacceptance gate, optional-consent settings UI and downloadable history remain incomplete. Default-on privacy flags still need product/legal review.

## 5. Security gap assessment

| Priority | Gap / risk | Required treatment |
|---|---|---|
| P0 | Legal content is static and not versioned or counsel-approved; consent has no immutable evidence. | Define the policy catalogue and approval lifecycle with the owner/counsel, then add server-enforced acceptance and re-acceptance. Keep unapproved documents explicitly draft. |
| P0 | User data rights are incomplete: the existing mobile deletion RPC marks the account Deleted and disables access immediately, but does not erase personal data, schedule a verified grace period, or provide request status/cancellation. No export request or retention/backup-purge workflow was found. | Confirm intended retention, export, deactivation, deletion, legal hold and backup-purge behavior before implementing a full request lifecycle. |
| P1 | Cross-app real-time sync is sparse: Flutter chat-list subscription only; no web Realtime subscription was found. | Add feature-scoped subscriptions/invalidation for selected workflows; always fetch authoritative data after a signal. Test revocation and simultaneous updates. |
| P1 | General audit records are append-only and client writes are restricted, but the schema is a simple event row (actor, action, entity, details, IP, timestamp), without a cryptographic chain, session/device/correlation fields, or a documented retention model. | Extend with privacy-reviewed event metadata and integrity verification; keep security/financial event payloads minimized and immutable. |
| P1 | Session revocation/device visibility is not demonstrated consistently across web and mobile. | Add user session management and server-side revocation checks; test existing sessions after role/status changes on both clients. |
| P1 | Offline queue stores serialized payloads in local cache; encryption, conflict resolution and safe replay semantics are not evidenced. | Classify queued fields; encrypt sensitive local data where needed; allow only safe idempotent mutations and require online authority for financial, identity, permission and signing actions. |
| P1 | Prior repo audit documents contain conflicting/stale role and production claims; some say migrations synced only through 18 or 20, while local source now reaches 24. | Reconcile audit documents against the current source and have an operator verify remote state before a release. This audit did not query remote systems. |
| P2 | Security scanning, independent OWASP ASVS/MASVS assessment, performance measurements, backup restoration evidence, and web CI coverage were not verified. | Add repeatable local/CI checks and independent review; do not claim certification without it. |
| Owner action | Existing audit docs flag historical secret fingerprints in `.gitleaksignore` and missing public-repository branch protection. These were not rechecked against GitHub in this audit. | Owner should rotate any historically exposed credentials and confirm repository governance through the authorized GitHub account. |

No independent OWASP certification or legal compliance conclusion is made by this source review.

## 6. Role and permission matrix

| Persona | Intended/current surface | Backend enforcement observed | Remaining verification |
|---|---|---|---|
| Customer | Flutter + customer web portal | Firebase identity, own-record/RLS and server API patterns | Same data and revocation behavior across both clients; privacy and data-rights workflow. |
| Worker | Flutter + worker web console | Worker profile/assignment checks, server workflows and RLS patterns | Cross-client earnings/job updates; verified account/session revocation and document visibility. |
| Business / Organization | Flutter + business portal | Organization profiles and scoped business/project workflows | Verify organization representative authority and every cross-company/branch API boundary. |
| Team Leader | Flutter project/team flows + web portal route | Project/team RPCs and membership data | Verify role derivation, allowed project actions, team data isolation and web/mobile parity. |
| Super Admin | Management Web | Primary-admin checks, MFA/step-up, passkeys, workspace/permission governance | Recheck every sensitive endpoint and current owner-managed account configuration. |
| Company Admin / Branch Manager | Management Web | RBAC/ABAC permission keys, branch/workspace assignments and route guards | Recheck source-and-destination branch scope and endpoint coverage against current local changes. |
| HR / Staff / Support / Finance / Ops | Staff/Admin Web workspaces | Staff roles, permission checks, workspace assignments and Maker-Checker for sensitive finance operations | Verify least privilege, separation of duties and data visibility for every staff workspace. |

Existing [organizational permission matrix](ORGANIZATIONAL_PERMISSION_MATRIX.md) and staff matrices are useful references but have older findings and must be reconciled with migrations 20–24 and current API code before they are treated as authoritative.

## 7. Audit trail and immutable ledger design

**Existing:** `audit_logs` has update/delete rejection and no-client mutation policies; admin login events are separate; the finance model has payment, worker earning, commission, payout, refund allocation, recovery, receipt and credit-note records. The new refund/recovery migration uses append-only financial records.

**Gap:** `audit_logs` is not a hash chain and does not carry every required context field (role, session/device, request ID, policy version, integrity hash). Application logs and operational monitoring are not the same as a legally reliable audit trail. Financial ledgers and security audit logs need separate schemas, access controls, retention rules and correction/reversal semantics.

## 8. Data classification and retention matrix

| Class | Examples found in source | Minimum handling decision still needed |
|---|---|---|
| Public | Marketing, public service catalogue, system branding | Publication owner, review/retirement process and cache rules. |
| Internal | Staff profiles, workspaces, support notes, operational reports | Role/branch scope and retention period. |
| Personal | Name, email, phone, address, profile, session/device metadata | Purpose, legal basis, access/export/correction and retention/deletion schedule. |
| Sensitive identity | NID and worker certificates, organization documents | Private storage exists; define reviewer access, signed URL lifetime, retention, deletion and access audit. |
| Financial | Payments, refunds, earnings, payouts, disputes, receipts | Immutable event/ledger retention, reconciliation, correction and legal hold. |
| Security | Login events, IP/user-agent, sessions, passkeys, incidents | Minimize collection; define retention, alerting, privileged access and incident workflow. |
| Secrets | Provider keys, signing material, service credentials | Keep out of source/logs; rotate historic exposures; use deployment secret stores and audit access. |

No complete retention schedule, deletion propagation plan across backups, or privacy-validated data export workflow was found. At-rest encryption and backup restore performance were not independently tested.

## 9. Compliance review checklist

- Qualified Bangladesh counsel and the owner approve legal entity/contact details, jurisdiction, each user agreement, refund/commission language, privacy/cookie notices, and electronic-consent/signature wording.
- Decide which user types and jurisdictions each policy covers, what is mandatory, and which optional purposes must remain independently withdrawable.
- Confirm lawful basis, purpose, minimization, retention, access, export, correction, deletion, legal hold and backup expiry for every data class.
- Confirm policy acceptance evidence, exact version/content hash, timestamps, source/app version and re-acceptance behavior.
- Review NID/certificate access, signed URL expiry, audit coverage and incident response with counsel/security owner.
- Review electronic signatures, certificates, trusted timestamps and evidentiary claims with counsel and a qualified provider; do not imply certificate-backed signatures exist today.
- Test payment, refund, payout and cash-verification controls using sandbox accounts and reconciled data; no real money movement without owner authorization.
- Run independent security/privacy review, dependency scanning, backup restore and cross-platform authorization tests; do not claim OWASP certification without an actual assessment.

## 10. Prioritized implementation roadmap

1. **Foundation and source-of-truth cleanup:** preserve the existing worktree; reconcile stale audit/status documents; confirm personas, jurisdictions, data purposes, retention and owner decisions.
2. **Policy and consent core:** build a versioned policy registry and immutable acceptance/withdrawal evidence; separate mandatory agreements from optional consent; add re-acceptance gates and downloadable history. Publish only counsel-approved content.
3. **Identity, sessions and audit:** establish user session/device controls, cross-client revocation, consistent authentication events, privacy-reviewed metadata and tamper-evident audit records.
4. **Privacy/data rights:** implement export, account deactivation/deletion request, legal hold and retention/deletion workflows across database, storage, logs and backup lifecycle.
5. **Web/mobile synchronization:** define feature parity and authority matrix; add targeted Realtime subscriptions/invalidation; fetch current server state after notifications; test role/status changes and concurrent updates.
6. **Security and operations:** close findings against current source; establish monitoring, rate limits, incident response, backup restoration, dependency/security scans, and CI checks for both web and Flutter.
7. **Cross-platform acceptance:** run role-based end-to-end workflows on test/staging services, measure performance/accessibility, verify current schema and provider callbacks, and issue a truthful production-readiness report.
8. **Release only after separate owner approval:** staging migration and provider verification first; production migration/deployment is explicitly outside this audit.

## Follow-up implementation recorded 2026-12-09

- Added migration 25 for versioned policy documents, an approval/publication lifecycle, immutable published versions, append-only consent evidence, and `record_policy_consent`. No text is seeded and no legal approval is asserted.
- Added the super-admin policy registry and public Terms/Privacy viewers. Publishing requires a counsel review reference and an effective date.
- Updated the Flutter policy sheet to display registry text. Email and Google registration require current published Terms and Privacy documents and record consent against their immutable IDs and hashes; signup stops when no effective version exists.
- Added a user-only consent-history RPC and Flutter settings sheet with CSV copy, showing policy version, event, source, app version, timestamp and content hash.
- Fixed the small-screen requirements sheet so offline/error content scrolls instead of overflowing. Offline reads fail clearly rather than presenting an empty success state.
- Added customer-dashboard Supabase subscriptions for booking/payment changes with a periodic fallback. Web customer, worker, business and team portals refresh authenticated server snapshots every 15 seconds while visible and on focus. Web uses polling, not push subscriptions.
- Fixed the account-deletion dialog so it no longer reports success when the RPC fails; its confirmation now states that access is disabled and personal data erasure is not confirmed. A scheduled deletion/grace-period workflow still needs implementation and legal review.
- Still unverified: migration application, Realtime publication/JWT configuration, provider callbacks, device-specific behavior, legal review, scheduled data erasure/export lifecycle and broad web/mobile E2E. The worktree is not deployed.

## Environment, worktree and verification notes

- `.env.example` files are templates, not evidence of live configuration. The only checked local `admin-web/.env.local` variable name was `VERCEL_OIDC_TOKEN`; its value was not read or printed. No live provider credential was validated.
- The current branch is `main`; the worktree already contained 105 modified tracked files and 6 untracked paths when first inspected. They were preserved; follow-up implementation added local changes on top.
- The local migration chain has migrations 01–25. Older repository reports state different remote sync cutoffs; no current remote state was queried, so deployment status is **unknown in this audit**.
- Local verification now includes Admin Web 20 test files / 96 tests, typecheck, targeted lint and Next.js build; Flutter 230 tests, full `lib`/`test` analysis and a debug APK build. SQL runtime, provider sandbox, browser/device E2E and live web/mobile synchronization have not been verified.
