# SKAVIA — Staff Role & Permission Architecture Audit

## 1. Reuse vs. New Role Boundaries
- Existing PostgreSQL RBAC tables (`roles`, `permissions`, `role_permissions`, `user_permission_overrides`, `admin_branch_assignments` in `20261204000002` & `04`) provide a clean normalized foundation that **can be reused** without rebuilding RBAC, **provided**:
  1. Proposed department/staff roles (`Customer Support Staff`, `Finance Staff`, `HR Staff`, `Operations Staff`, `Technical Support Staff`, `Branch Operations Staff`) are added only via explicit approval — **never auto-granting Admin permissions** (`admin.*`, `system.settings.*`, `security.*`).
  2. Currently, **zero** of those 6 staff roles exist in `supabase/seed.sql` or `admin-web/src/lib/contracts.ts`.
  3. Existing `assertAuthorized` (`rbac.ts:154-200`) and `RouteGuards` (`route_guards.dart`) must be extended so staff roles cannot open Admin Web routes or elevate via permission overrides (`user_permission_overrides` mutability must remain locked to `Super Admin`).

## 2. Observed Enforcement Gaps Requiring Remediation Before Staff Onboarding
1. **Missing `public.is_skavia_admin()` SQL Function (`20261205000018:95`):** Causes SQLSTATE `42883` whenever an authenticated client updates `conversations`.
2. **`user_sessions` RLS Bypass (`20261204000012:187`):** Allows authenticated users to overwrite `step_up_expires_at`, `revoked_at`, `is_revoked`, and `expires_at` via Supabase PostgREST.
3. **`is_revoked` / `revoked_at` Drift (`identity-store.ts:369,598` vs `session.ts:99`):** Suspension/revocation sets `revoked_at` without `is_revoked = true`, and `session.ts` ignores `is_revoked`.
4. **Cross-Branch IDORs & Truncation:** Detailed in [STAFF_PERMISSION_MATRIX.md](file:///D:/SKAVIA/docs/audit/STAFF_PERMISSION_MATRIX.md) and [AUTHENTICATION_SECURITY_AUDIT.md](file:///D:/SKAVIA/docs/audit/AUTHENTICATION_SECURITY_AUDIT.md).
