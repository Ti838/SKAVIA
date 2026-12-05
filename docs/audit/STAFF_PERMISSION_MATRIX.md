# SKAVIA — Internal Staff & Administrative Permission Matrix

**Verified Database Role Table (`supabase/seed.sql:12-20`) & Admin Contracts (`admin-web/src/lib/contracts.ts:7-11`):**
Only 3 internal roles exist (`Super Admin`, `Company Admin`, `Branch Manager`) and 4 marketplace roles (`Worker`, `Individual Customer`, `Business Client`, `Organization`). Zero internal non-admin Staff roles (`HR Staff`, `Finance Staff`, `Support Staff`, `Operations Staff`, `Technical Support Staff`, `Branch Operations Staff`) exist in PostgreSQL or `rbac.ts`.

## 1. Current Enforced Matrix vs. Proposed Department Staff Roles

| Role | Scope | DB Role Exists? | Effective Permissions (`rbac.ts:46-83`) | Observed Authorization Gaps |
|---|---|---|---|---|
| **Super Admin (`is_primary_super_admin = true`)** | Global (All Branches) | Yes (`Super Admin`) | All `32` `PERMISSION_KEYS` (`ALL_PERMISSIONS`) + `requirePrimarySuperAdmin` gates | `/api/admin/security/{audit-logs,incidents,sessions,settings}` omit `requirePrimarySuperAdmin: true` check. |
| **Company Admin** | Global (All Branches) | Yes (`Company Admin`) | `27` permissions (all operational/finance/dispute/verif/branch/team/report keys; excludes `admin.*`, `system.settings.manage`, `security.incident.manage`, `audit.view`, `security.session.manage`) | Can call `security/{audit-logs,incidents,sessions,settings}` if granted overrides (`requireStepUp` overridden to `false` on reads); `admin.portal` pages lack server-side per-page checks. |
| **Branch Manager (`branchScoped = true`)** | Assigned `admin_branch_assignments` | Yes (`Branch Manager`) | `dashboard.view`, `booking.view`, `booking.manage`, `worker.view`, `worker.verify`, `customer.view`, `team.manage`, `complaint.view`, `complaint.manage`, `dispute.view`, `report.view` (NO `finance.*`, NO `dispute.resolve`, NO `worker.branch.assign`) | (1) `POST /api/admin/services` cross-branch IDOR (`services/route.ts:52-76`); (2) `PATCH /api/admin/workers/[id]` checks destination branch only; (3) `bookings/[id]` & `teams` don't verify assigned worker belongs to same branch; (4) `limit(100..200)` truncation before `branchFilter` in stores; (5) `finance/approvals` client fallback when >100 rows. |
| **Customer Support Staff** *(Proposed)* | Ticket / Support Only | **NOT IMPLEMENTED** | Missing (`support.ticket.*`, `contact_inquiry.*`) | Would require new `roles`/`permissions` seed + `/support` portal isolation. |
| **Finance Staff** *(Proposed)* | Finance Ledger Only | **NOT IMPLEMENTED** | Missing (`finance.*` scoped without `system.settings.*`) | Currently requires `Company Admin` or permission override. |
| **HR Staff** *(Proposed)* | Recruitment & Employee HR | **NOT IMPLEMENTED** | Missing (`hr.*`, `staff.*`, `recruitment.*`, `leave.*`) | Complete HR subsystem absent. |
| **Operations / Technical Support / Branch Ops Staff** *(Proposed)* | Operations / Diagnostics / Branch Ops | **NOT IMPLEMENTED** | Missing | Not in DB or `rbac.ts`. |
