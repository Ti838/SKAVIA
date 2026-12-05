# SKAVIA — Centralized Super Admin Control Audit

**Primary Admin Portal Root:** `admin-web/src/app/(portal)/*`, `admin-web/src/server/auth/rbac.ts`, `identity-store.ts`, `governance-store.ts`, `operations-directory-store.ts`, `operations-dispatch-store.ts`, `finance-store.ts`.

## 1. Control Coverage Matrix

| Super Admin Capability | Classification | Observed Evidence / Gaps |
|---|---|---|
| **Administrator Invitations & Accounts** | **IMPLEMENTED AND VERIFIED** (With Invit. Bugs) | `/admins` (`AdminsScreen.tsx`), `/api/admin/invitations*`, `/api/admin/admins*` enforce `requirePrimarySuperAdmin: true` & `requireStepUp: true`. (`admin_invitations` TOCTOU & `PendingApproval` hydration bug noted.) |
| **Administrator Permission Overrides & Suspension** | **IMPLEMENTED AND VERIFIED** | `PATCH /api/admin/admins/[id]` (`requirePrimarySuperAdmin`, `disallowSelfAction`, `assertNotPrimarySuperAdminMutation`) updates role/branches/`ALLOW`/`DENY` overrides, bumps `permission_version`, and revokes active `user_sessions` (`identity-store.ts:598-601`, missing `is_revoked = true` flag sync). |
| **Branch Operations & Service Catalog** | **IMPLEMENTED BUT HAS BUGS** | `/branches`, `/services`, `/bookings`, `/teams`, `/verifications`, `/workers`, `/customers`. Cross-branch IDORs exist on `POST /api/admin/services` & `PATCH /api/admin/workers/[id]` for branch-scoped managers. |
| **Finance Approvals, Payouts & Reconciliation** | **IMPLEMENTED BUT HAS BUGS** | `/finance`, `/api/admin/finance/*` enforce Maker-Checker separation (`assertMakerCheckerSeparation`). `finance/approvals` client fallback on >100 rows & `runReconciliation` partial-refund/cash bugs present. |
| **Support / Disputes Operations** | **PARTIALLY IMPLEMENTED** | `/disputes` resolves complaints/disputes only; `contact_inquiries` unseen; ticket lifecycle/assignment/SLA missing. |
| **System Settings, Audit Logs, Security Overview** | **PARTIALLY IMPLEMENTED** (Guard Gaps) | `/security`, `/settings`, `/notifications`, `/releases`, `/reports`. **Security Bug:** `security/{audit-logs,incidents,sessions,settings}` omit `requirePrimarySuperAdmin: true`, and security read routes disable `requireStepUp` (`requireStepUp: false`). |
| **Internal Staff Recruitment, Onboarding, HR & Departments** | **NOT IMPLEMENTED** | Zero staff/HR/department modules or telemetry exist. |
| **Company Client Operations (`organization_profiles`)** | **PARTIALLY IMPLEMENTED** | Listed in `/customers` (`listCustomers`) with no dedicated organization management/member audit screen; `organization_profiles` lacks privileged-field `BEFORE UPDATE` trigger. |
| **Genuine Dashboard Overview Numbers (Empty State = 0)** | **IMPLEMENTED AND VERIFIED** | `/api/admin/dashboard` queries real PostgreSQL counts and returns `0` / empty lists when unpopulated (zero fabricated stats; omits internal staff/ticket counts since those tables don't exist). |
