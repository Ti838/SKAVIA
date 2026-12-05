# SKAVIA Security Architecture (`SECURITY.md`)

---

## 1. Identity & Authentication Model

- **Single Identity Source of Truth:** Users authenticate via **Firebase Authentication** (`skavia-113a3`). Every relational record uses the Firebase UID (`TEXT`) mapped via `STABLE public.skavia_uid()` inside PostgreSQL RLS.
- **No Fake Auth or OTP Bypasses:** OTP verification routes require configured SMS (`SMS_PROVIDER`) or Email (`SMTP_*` / `RESEND_API_KEY`) providers and fail closed with HTTP `503` in production if unconfigured.
- **Admin Web Session & MFA:** Admin cookies (`skavia_admin_session`) use HMAC/HS256 signed tokens bound to `user_sessions`, live `admin_profiles.permission_version`, and portal hostname surfaces (`superadmin` vs `admin` vs `public`). High-risk/Critical mutations require fresh 10-minute **Step-Up MFA** via Passkey (WebAuthn), Firebase MFA, or single-use emergency recovery codes.

---

## 2. Authorization Layers (Defense in Depth)

1. **Supabase Row-Level Security (RLS):**
   - Enabled on **all 68 tables** in `public` plus `storage.objects`.
   - 19+ admin-only governance and secret vault tables (`admin_*`, `maker_checker_approvals`, `service_request_otps`, `webhook_events`, `background_jobs`, etc.) expose zero policies to `anon`/`authenticated` clients and are exclusively accessed via authenticated Next.js `service_role` routes or `SECURITY DEFINER` RPCs.
   - `users` SELECT RLS blocks cross-user PII enumeration (`user_id = skavia_uid()`, public worker profiles, or active booking/conversation counterparties only).
   - `organization_profiles` and `organization_members` enforce strict cross-organization tenant isolation.
2. **PostgreSQL Column & Append-Only Triggers:**
   - `trg_protect_users_privileged_fields`: blocks direct client edits to `status`, `account_status`, and `verification_status` elevation.
   - `trg_protect_worker_profiles_privileged_fields`: blocks direct client edits to `rating_average`, `total_reviews`, `completed_jobs`, and `Verified` status.
   - `trg_protect_service_request_privileged_fields`: blocks direct client REST edits to `status`, `payment_status`, `escrow_status`, `agreed_price`, `otp_hash`, `otp_verified_at`, and `completed_at`.
   - `trg_audit_logs_immutable` & `trg_worker_commission_ledger_immutable`: prevent `UPDATE` and `DELETE` on financial/audit ledgers.
3. **RBAC / ABAC & Separation of Duties (Admin Web):**
   - 45 granular permissions across 3 Admin roles (`Super Admin`, `Company Admin`, `Branch Manager`).
   - `DENY` overrides in `user_permission_overrides` always win over `ALLOW`.
   - `Branch Manager` queries and actions are constrained to active `admin_branch_assignments`.
   - Maker-Checker enforces `checker_user_id <> maker_user_id` on payouts, refunds, and commission changes; `disallowSelfAction` prevents admins from verifying or suspending themselves.
   - Primary Super Admin cannot be edited, suspended, demoted, or deleted via API or test resets.

---

## 3. Financial, Secret & Input Hygiene

- **Zero Client-Side Payment Trust:** Gateway merchant credentials (`SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`), `SUPABASE_SERVICE_ROLE_KEY`, and `ADMIN_SESSION_SECRET` never exist in Flutter or browser bundles. Payments settle exclusively after server-to-SSLCommerz validation in `verify-sslcommerz-ipn`.
- **SQL Function Search Paths:** All `SECURITY DEFINER` functions explicitly bind `SET search_path = pg_catalog, public` against search-path hijacking.
- **CSV & Callback Escaping:** Report exports escape CSV formula prefixes (`=`, `+`, `-`, `@`); payment callback HTML escapes all query/form parameters.
