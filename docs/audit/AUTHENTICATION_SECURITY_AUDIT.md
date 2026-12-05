# SKAVIA — Centralized Authentication & Authorization Security Audit

**Inspected Architecture:** Firebase Auth (`verifyFirebaseIdToken`, `firebase-jwt.ts`), Admin HMAC Cookie (`session.ts`, `skavia_admin_session`), RBAC/Step-Up (`rbac.ts`, `guard.ts`), Middleware (`middleware.ts`, `surface.ts`), PostgreSQL RLS & Triggers (`20261204000011..20261205000018`).

## 1. Verified Strong Controls
- Firebase RS256 JWKS verification in production (`firebase-jwt.ts:4-67`, test HS256 strictly gated to `NODE_ENV === 'test'` / `SKAVIA_TEST_MODE=harness` non-prod).
- Admin Web `skavia_admin_session` cookie (`HttpOnly`, `SameSite=lax`, `Secure` in prod) verified against PostgreSQL `user_sessions`, `permission_version_snapshot`, `users.status === 'Active'`, and `STEP_UP_REQUIRED_PERMISSIONS`.
- WebAuthn passkeys & audit logging for login, logout, step-up, and access denials (`security.access.denied`).
- All `72 / 72` `public` PostgreSQL tables enable RLS (`tables_without_rls = 0`).

## 2. Critical & High Security Vulnerabilities Found (Require Approval to Patch)

1. **[CRITICAL] Missing PostgreSQL Function `public.is_skavia_admin()` (`20261205000018_chat_scoping_and_review_integrity.sql:95`):**
   - `fn_protect_conversation_immutable_fields()` calls `public.is_skavia_admin()`, which does not exist anywhere in `supabase/migrations/`.
   - **Impact:** Any `authenticated` user triggering a `conversations` UPDATE (e.g., `last_message_at` during mobile `ChatRemoteDataSource.sendMessage`) throws `ERROR: function public.is_skavia_admin() does not exist (SQLSTATE 42883)`.
2. **[CRITICAL] `user_sessions` RLS Allows Admin Self-Escalation (`20261204000012_indexes_and_rls_policies.sql:187`):**
   - `"User Sessions Owner Access"` (`FOR ALL TO authenticated USING (user_id = skavia_uid()) WITH CHECK (...)`) allows an admin holding a Firebase JWT to call PostgREST directly and overwrite `step_up_expires_at`, `revoked_at`, `is_revoked`, or `expires_at` on `app_scope = 'admin_web'` rows.
3. **[HIGH] `/api/public/portal` Missing Role Isolation & Account Status Enforcement (`portal/route.ts:19-345`):**
   - Returns customer, business, and worker datasets together regardless of portal/role and omits `users.status === 'Active'` / `account_status === 'active'` checks on both `GET` and `POST` (`toggle_availability`, `verify_job_otp`).
4. **[HIGH] `organization_profiles` Lacks Privileged-Field `BEFORE UPDATE` Trigger (`migration 12:202-203`):**
   - Organization owners can `UPDATE` `organization_profiles` (`verification_status`, `is_active`, `owner_user_id`) directly via Supabase client RLS.
5. **[HIGH] Cross-Branch IDORs & Store Truncation in `/api/admin/**`:**
   - `POST /api/admin/services` (`services/route.ts:52-76`) checks `existingCategory.branch_id` without checking new `input.branchId`, and prefers client `input.categoryId` over existing service/skill category.
   - `PATCH /api/admin/workers/[id]` (`assign_branch`) checks destination branch without verifying caller manages source `targetWorker.branch_id`.
   - `PATCH /api/admin/bookings/[id]` & `POST /api/admin/teams` do not verify assigned workers belong to the booking/project branch or are verified/active.
   - Stores (`listCustomers`, `listVerifications`, `listBookings`, `listDisputes`, `getFinanceSnapshot`) run `.limit(100..200)` in SQL *before* JS branch filtering; `/api/admin/finance/approvals` falls back to client `input.branchId` if entity falls outside latest 100 rows.
6. **[HIGH] `/api/admin/security/{audit-logs,incidents,sessions,settings}` Missing `requirePrimarySuperAdmin` & Step-Up:**
   - Unlike `security/overview` (`requirePrimarySuperAdmin: true`), sibling security endpoints omit `requirePrimarySuperAdmin`, and read endpoints explicitly set `requireStepUp: false`.
7. **[MEDIUM] Session Revocation `is_revoked` Drift & Username Enumeration:**
   - `identity-store.ts:369,598` sets `revoked_at` without `is_revoked = true`; `session.ts:99` ignores `is_revoked`.
   - `POST /api/admin/auth/resolve-identifier` (`resolve-identifier/route.ts:11-54`) is unauthenticated and un-rate-limited (`401` invalid vs `200 { email }` valid), allowing Super Admin username/email enumeration.
   - `/notifications` is omitted from `ADMIN_ROUTES_PREFIXES` (`middleware.ts:3-32`) and `robots.ts`.
   - Deterministic phone/email OTP bridge passwords (`phone/verify-otp`, `email/verify-otp`) should migrate to single-use Firebase Custom Tokens once `FIREBASE_SERVICE_ACCOUNT_JSON` is provisioned.
