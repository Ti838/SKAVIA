# SKAVIA Complete Ecosystem Audit

> **Historical snapshot:** This audit contains earlier `1.0.12` evidence. The current 12 December rollout state is recorded in [End-to-End Production Review](../readiness/END_TO_END_PRODUCTION_REVIEW.md).

**Review date:** 12 December 2026
**Review type:** Existing-system audit with staged local implementation
**Evidence boundary:** Current checkout, `SKAVIA_SRS.pdf`, the two supplied master prompts, source, migrations, tests, and checked-in readiness/evidence reports. No production records were read or changed. No live provider calls, database migrations, deployment, browser session, or physical-device checks were run.

## Executive summary

SKAVIA is an existing Flutter application and Next.js application that combines public website routes, user portal routes, and the admin system. Supabase is the shared data and backend layer; Firebase is used for mobile identity with a Firebase-to-Supabase token/profile bridge. The repository contains substantial working source across service discovery, requirements, projects, chat, payments, HR, admin governance, and release distribution. The right path is to preserve and connect those workflows, then close verified gaps; a rewrite would risk breaking established behavior.

The ecosystem is **not yet evidenced as production-ready**. Important gaps remain in the distinct admin portal experiences, migration rollout, real fund custody and automated payouts, production recovery evidence, and live end-to-end/provider verification. Local changes now close selected AI price/secret and staff invitation/permission gaps. Existing audit documents disagree on some code/test status; current source and fresh verification must take precedence.

## Existing architecture

```mermaid
flowchart LR
  App[Flutter mobile app]
  Web[Next.js public website and portals]
  Admin[Next.js admin workspaces]
  Edge[Supabase Edge Functions and RPC]
  DB[(Shared Supabase database and RLS)]
  Firebase[Firebase Auth, FCM, Storage]
  Gateway[SSLCommerz merchant checkout]
  Models[Server-configured AI provider]

  App -->|Firebase identity token| Edge
  Web --> Edge
  Admin --> Edge
  Edge --> DB
  App -. token/profile bridge .-> Firebase
  Edge --> Gateway
  Edge --> Models
  App -->|authorized records| DB
```

The public website and admin application live in `admin-web`; Flutter is at the repository root. Existing website pages must remain intact except for changes necessary to preserve backend compatibility. The SRS defines marketplace user classes and three admin roles; internal Staff is a separate employee workspace. A Team Leader remains a project-specific Worker assignment.

## Requirement traceability snapshot

| Requirement / workflow | Current source path | Backend/data path | Status and evidence still needed |
|---|---|---|---|
| User identity, Google/email/phone sign-in, role onboarding | `lib/features/authentication`; `lib/app/bootstrap.dart` | Firebase Auth, `sync-firebase-auth`, Supabase user/profile/session records, onboarding RPC | Implemented in source. Firebase provider configuration, actual delivery, and device restart persistence remain unverified. SRS describes Supabase Auth; document the actual Firebase-first bridge and preserve it unless a verified reason requires change. |
| Public website and published service catalog | `admin-web/src/app/(public)`; `ServicesCatalogScreen` | `getPublicLiveSnapshot`, published services | Preserve existing UI. Source intends published database content and honest empty states; verify actual production rows and public prices before launch. |
| Customer requirement and Worker matching | `lib/features/customer`, `lib/features/matching` | Supabase requirements, skills, match RPC and project-file storage | Core source exists. Matching quality, storage authorization, and current data-backed scoring need fresh source/test verification. |
| Booking, arrival/completion OTP, settlement transition | Flutter customer/worker flows; `admin-web/src/app/api/public/portal` | Service requests, OTP/RPC and ledger functions | Core source exists. Confirm that every client uses the same atomic completion RPC and that no parallel route bypasses it. |
| Business project, Team Leader, tasks and milestones | `lib/features/team_project` | Project/team/milestone tables and RPCs | Core source exists. Verify actual proposal/agreement/payment transitions and that Worker Team Leader assignment stays distinct from internal staff. |
| Service/project chat and support | `lib/features/chat`; public/admin support APIs | Realtime messages, attachments, support tickets | Core source exists. Verify participant scope, internal-note confidentiality, attachment access, and live realtime/push delivery. |
| AI requirement analysis and assistance | `lib/core/services/skavia_ai_service.dart`; `supabase/functions/analyze-requirement` | Supabase Edge Function provider secrets | Partial. Flutter now calls the server function only; provider client keys were removed from the Flutter config and example environment file. AI estimates are discarded and offline guidance directs users to actual published prices or a quote. Gemini primary/Groq fallback, provider availability, quota, and contextual workflows remain unverified/incomplete. |
| Payment, refund, earnings and payout | `lib/features/billing`; payment/finance Edge Functions; `admin-web/src/app/api/admin/finance` | SSLCommerz verification, 15/85 allocation, append-only refund/recovery ledgers | Source implements much of the transaction/ledger flow. This is not licensed custodial escrow; funds route through the merchant account. Automatic bank/MFS worker disbursement is unconfigured. Merchant transactions, settlement, refund replay, and reconciliation remain unverified. |
| Four Admin Web portals and scope | `admin-web/src/app/(portal)`; `admin-web/src/app/(auth)`; `AdminShell`; `portal-guard.ts` | Shared admin session, permissions, workspace and branch assignments | Role-specific home routes and admin login URLs now exist, and Branch Manager home is server-gated to that role. The roles still share shell structure and authentication implementation; independently composed layouts/navigation remain incomplete. `/system-admin` is a restricted security screen, not a fifth role portal. |
| Admin and employee invitations | `AdminInvitePanel`, admin invitation API/store; HR overview API; staff invitation tables | Hashed, expiring tokens, branch/workspace assignments, explicit staff permission records | Local code now enforces Super Admin → Company Admin → single-branch Branch Manager → branch Staff. Company Admin invites require Super Admin activation approval; Branch Managers cannot elevate staff roles or permissions. Categories are metadata, separate from explicit permission grants. Additive migrations are authored but not applied; live schema compatibility is unverified. |
| Staff HR, Help Center, financial management | `/hr`, `/staff`, finance/support modules | Staff, attendance, leave, schedules, tasks, tickets, ledger | Local HR authorization now loads explicit active staff grants, limits branch-manager results to their branch, and supports recorded permission replacement. Staff portal still has limited operational modules; Help Center and financial screens remain integrated modules, not new portals. |
| Notifications and release distribution | Flutter notifications/update; public/admin release APIs | FCM tokens/functions; release registry/storage | Source exists. Production delivery and installation need provider/device checks. Checked-in evidence says GitHub release `1.0.12+2012` existed while production registry still served `1.0.6+7`; GitHub creation does not publish it. |
| Database authorization and audit | Supabase migrations and server routes | RLS, RPC, audit records, service-role server functions | Migration source contains extensive security controls. Live RLS and migration state are only supported by dated earlier evidence, not newly verified here. Do not run a production migration without a verified backup and explicit approval. |

## Invitation and employee access flow

```mermaid
flowchart TD
  SA[Primary Super Admin] -->|Invite Company Admin| CA[Company Admin]
  CA -->|Invite for exactly one branch| BM[Branch Manager]
  BM -->|Invite Staff in assigned branch| ST[Internal Staff]
  CA -. approval required .-> SA
  ST --> CAT[Employee category metadata]
  ST --> PERM[Explicit staff permission assignments]
  CAT -. does not grant access .-> PERM
  BM -->|single active branch| SCOPE[Branch-scoped HR data]
  PERM --> PORTAL[Permission-filtered Staff Portal]
```

## Confirmed implementation gaps and risks

1. **Admin portal separation:** Super Admin, Company Admin, Branch Manager and Staff now have role-specific entry routes (`/super-admin-login`, `/company-admin-login`, `/branch-manager-login`, `/staff-login`) and role homes. Admins still share one `AdminShell` structure and authentication implementation; independent layouts/navigation remain incomplete.
2. **Invitation hierarchy and permissions:** the required hierarchy now exists in local API/UI code and targeted tests. Two additive SQL migrations still need review, backup, and controlled application before production can use the new schema. Existing invite links, roles, and employee assignments have not been changed.
3. **Branch authorization:** invitation and HR directory/action handlers now check role and assigned branch on the server. Broader Branch Manager API/query isolation still needs full route-by-route verification.
4. **AI integrity:** mobile calls now go through Supabase Edge Function only; local fallback and model responses no longer invent prices. Gemini primary/Groq fallback, model availability, provider-side rate limits, context-aware assistance, and current operating cost are unverified.
5. **Financial truthfulness:** payment verification and ledger records do not make the merchant flow a custodial escrow service. Automated worker payouts are not configured. Keep the 15% / 85% / 0% model and approved proportional refund behavior; do not claim custody or automatic payout without provider/legal evidence.
6. **Audit-document drift:** older `INTEGRATION_AUDIT.md` and `VERIFICATION_REPORT.md` conflict with later feature/readiness matrices and current source. Their test counts and “fixed/broken” descriptions cannot be treated as current without rerunning checks.
7. **Production safety:** dated evidence records existing users, sessions, audit logs and release data; it also says PITR/managed backup and restore drill were not evidenced. Production is not an empty database. Do not apply new migrations until an approved, verified recovery path exists.
8. **Assurance claims:** no independent PCI/security audit, legal approval, ISO/SOC certificate, accessibility certification, or store approval was found in the checked-in evidence. Source code alone cannot establish these certifications.

## Evidence and external dependencies

- The repository’s current readiness register reports no open requirements or available Worker profiles at the time of its aggregate check; genuine empty states are correct until real approved data exists.
- The documented Android release still requires Super Admin import, signer/package validation, and publication to the release registry.
- Google/Firebase provider settings, SMS/email delivery, AI provider secrets/availability and budget, SSLCommerz merchant approval, real payout rails, production backup/restore, and physical device behavior require external evidence.
- Payment custody, refund, privacy, consumer/worker terms, retention, and applicable Bangladesh regulatory obligations require qualified provider/legal confirmation. No regulated capability is inferred from an interface or database status.

## Implementation order

1. Preserve the public website and capture this source-to-workflow baseline.
2. Complete Flutter workflows against the existing shared APIs and add automated coverage for each critical transition.
3. Centralize AI calls server-side; remove client secrets and unverified price claims; add contextual structured assistance with human confirmation.
4. Complete four distinct Admin Web experiences and the scoped invitation/employee-permission hierarchy.
5. Verify shared finance, dispute, Help Center, notification and release workflows without claiming unavailable custody/provider capabilities.
6. Run local automated tests/builds, review migrations statically, and prepare a deployment/backup/provider checklist. Live migration, money movement, publication, and certifications require their own recorded evidence.

## Local implementation progress

- Removed Groq/OpenRouter/HuggingFace client key settings from Flutter configuration and `.env.example`; provider credentials remain server-side in the Supabase Edge Function.
- Removed fixed offline budget values and configured the client to ignore model-returned budget estimates. AI prompts now request clarification and catalog/quote guidance instead of invented prices.
- Fixed the Flutter map network-header mutation crash and removed the nonfunctional satellite style option.
- Added invitation hierarchy checks and UI: Super Admin invites Company Admin; Company Admin invites a Branch Manager for exactly one branch; Company Admin invitations require Super Admin activation approval. Company Admin sees Branch Managers and invitations created by that account, not root governance controls.
- Added branch-scoped Staff invitations. Branch Managers may invite Staff only in their assigned branch and cannot elevate staff roles or permissions.
- Added two additive migrations for invitation workspaces/permissions and employee categories, explicit staff permissions, immutable permission history, and atomic single-use staff activation.
- Connected staff category and explicit permission choices to invitation UI/API, activation, session authorization, and HR permission editing. Category names do not grant permissions.
- Added role-specific portal home links; exposed Company Admin's Branch Manager invitation screen and Branch Manager HR screen through permission-filtered navigation, with server-side role gates on the invitation route.
- Added dedicated admin login URLs and role-specific post-login routing. The Branch Manager portal home now rejects other admin roles server-side.
- Kept existing public website routes and UI intact. Middleware changes only allow Company Admin access to the internal admin directory while public-host admin routes remain blocked.

## Verification status

- Flutter test suite: 232/232 passed after the AI/map/catalog contract fixes.
- Admin Web full test suite: 101/101 passed across 20 files, including RBAC, migration-contract, invitation, HR, and portal-host routing tests.
- TypeScript typecheck: passed after local changes.
- Admin Web ESLint: passed with zero warnings.
- Admin Web production build: passed after role-specific login and portal-route changes (`next build`, exit code 0; all 86 static pages generated).
- Flutter analyzer: passed with no issues.
- Migration review: source inspection only. The two new migrations have not been applied or exercised against a local/production Supabase database.
- Live Supabase/Vercel/Firebase/payment-provider verification: not performed.
- Physical Android/iOS, browser, accessibility, and payment transaction QA: not performed.
- Production migrations, deployments, money movement, and certification claims: not performed.
