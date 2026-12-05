# SKAVIA — Security & Authorization Audit

## 1. Verified Strong Controls
- All `70/70` `public` PostgreSQL tables enforce Row-Level Security (`tables_without_rls = 0`).
- All `SECURITY DEFINER` RPCs pin `SET search_path = pg_catalog, public` and enforce `public.skavia_uid()` ownership checks.
- Internal trigger functions revoke `PUBLIC/anon/authenticated` execute (`Migration 14`); `fn_protect_service_request_privileged_fields()` executes as `SECURITY INVOKER` (`Migration 15`).
- Live Edge Functions enforce Firebase JWKS (`create-sslcommerz-session`, `analyze-requirement`), strict CORS (no wildcard `*` or untrusted fallback), and SSLCommerz `tran_id` + `validationserverAPI.php` verification (`verify-sslcommerz-ipn`).
- Zero `SUPABASE_SERVICE_ROLE_KEY` or `SSLCOMMERZ_STORE_PASSWD` leaks in Flutter `lib/` or `admin-web` client components.

---

## 2. Active Security Findings Requiring Remediation

| ID | Severity | Location | Vulnerability / Risk | Planned Fix |
|---|---|---|---|---|
| **SEC-01** | **High** | GitHub Repository `Ti838/SKAVIA` | Repository is **`PUBLIC` + Proprietary (NOT open-source)**, currently lacks `main` branch protection rulesets, and historical commits contain masked/example secrets (`.gitleaksignore` entries). | **Resolved in Docs / Owner Action Queued:** Keep `PUBLIC`, enforce proprietary governance docs, configure `main` PR/review protection (`@Ti838`), and rotate historical credentials. |
| **SEC-02** | **Critical** | `admin-web/src/server/auth/rbac.ts` | `assertAuthorized()` previously allowed `Branch Manager` access to branchless (`branch_id IS NULL`) rows. | **Resolved (Verified):** Branchless denial enforced when `ctx.branchScoped` is true. |
| **SEC-03** | **Critical** | `admin-web/src/app/(user-portal)/` + `middleware.ts` | End-user portals previously sat inside admin `(portal)` route group. | **Resolved (Verified):** Extracted into `(user-portal)` route group and accessible on public surface. |
| **SEC-04** | **Critical** | `supabase/migrations/20261204000017` & `20261205000018` | `can_users_converse()` allowed cold-messaging any worker profile and `conversations` allowed changing participant/scope columns on UPDATE. | **Resolved & Pushed Live (`20261205000018`):** Restricted `can_users_converse()` to booking/bid/match/project/existing-thread relationships + locked immutable conversation fields via trigger. |
| **SEC-05** | **High** | `admin-web/src/app/api/admin/services/route.ts` | Cross-branch service mutation check. | **Resolved (Verified):** Resolves DB `branch_id` prior to mutation. |
| **SEC-06** | **High** | `admin-web/src/app/api/admin/finance/approvals/route.ts` & `payouts/[id]/settle/route.ts` | Authoritative DB `branch_id` enforcement on Maker-Checker finance routes. | **Resolved (Verified):** Enforces DB-backed branch check before approval/settlement. |
| **SEC-07** | **High** | `supabase/migrations/20261204000017` & `20261205000018` | `submit_worker_review()` & `"Reviews Authenticated Insert"` omitted `p.status = 'Completed'` check on project reviews and duplicate guard on unlinked reviews. | **Resolved & Pushed Live (`20261205000018`).** |
| **SEC-08** | **Medium** | `admin-web/src/server/db/stores/finance-store.ts` | `runReconciliation()` branch filter enforcement. | **Resolved (Verified):** Applies branch filtering across reconciled finance tables. |

> See the Phase E/F detailed reports in [SECURITY_FINDINGS.md](file:///D:/SKAVIA/docs/audit/SECURITY_FINDINGS.md) and [FINAL_PRODUCTION_READINESS_REPORT.md](file:///D:/SKAVIA/docs/audit/FINAL_PRODUCTION_READINESS_REPORT.md).
