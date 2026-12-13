# Clean-Slate Production Reset & Initial Super Admin Bootstrap Audit

## 1. Verified Target Environment Inventory (Before Destructive Actions)
- **Supabase Production Project:** `SKAVIA` (`ref: mfsrvtvgjrwrwapkmlxg`, Region: `ap-northeast-1`, PostgreSQL `17.11.0.003`, `36/36` migrations applied cleanly).
- **Supabase Auth Users:** `0` accounts (Identity uses Firebase Auth).
- **Firebase Auth Project:** `skavia-113a3` (`5` accounts observed via `firebase auth:export`):
  1. `tmarlT1I0EZ0qtFq53vDGPHst1m1` (`timonbiswas33@gmail.com`) — **Active Primary Super Admin** (`admin_profiles.is_primary_super_admin = true`, `PRIMARY_SUPER_ADMIN_UID` in Vercel). *Note: also has 1 test `customer_profiles` row and 5 test avatar/profile files in `avatars/` & `user-profiles/`.*
  2. `3ZlSWCFuB8aZ3ZJuMhatypV5E9g2` (`timonbiswas15@gmail.com`) — Test mobile customer account (`customer_profiles`, 1 `mobile_app` session, 2 `user_notifications`).
  3. `IZkMD8HpImZczVnkwDciQQDVTu52` (`aloneboy0022.ti@gmail.com`) — Unverified test Firebase account (linked to 1 `Revoked` `admin_invitations` row + 1 `email_otp` session).
  4. `WrXatySNu4Rnd92Iuc86IUm5rPg1` (`mgrakib67@gmail.com`) — Test Firebase Auth account (no `public.users` row).
  5. `puwkHNDqC5ZMTjoKRWHsUbEpeDO2` (`mkmahin986@gmail.com`) — Test Firebase Auth account (no `public.users` row).
- **Empty Operational Tables Already at `0` Rows:** `worker_profiles`, `organization_profiles`, `service_requests`, `projects`, `payments`, `invoices`, `payment_receipts`, `financial_documents`, `journal_entries`, `payout_requests`, `refund_requests`, `expenses`, `disputes`, `complaints`, `support_tickets`, `reviews`, `conversations`, `messages`, `staff_profiles`, `job_postings`, `job_applications`.
- **Official Structural & Release Data (MUST BE PRESERVED):** `roles` (`12`), `permissions` (`48`), `role_permissions` (`115`), `branches` (`8`), `categories` (`6`), `services` (`18`), `skills` (`24`), `commission_rules` (`1`), `tax_configurations` (`1`), `chart_of_accounts` (`12`), `document_sequences` (`11`), `system_settings` (`1`), `system_bootstrap_state` (`1`), `app_releases` (`9`, active `1.0.15`), and `app-releases/` storage bucket assets.

## 2. Verified Recoverable Backup Snapshot
- **Offline Snapshot Location:** `C:\Users\Hp\skavia-backups\pre-v1-clean-20261213\manifest.json` (generated and SHA-256 checksummed across all 40 populated/checked tables prior to migration `20261213000001`).
- **Ongoing Export Tool:** `node database/scripts/export-backup.mjs`.

## 3. Initial Super Admin Bootstrap Hardening (`20261213000001`)
- `public.system_bootstrap_state` + `public.bootstrap_primary_super_admin_atomic(...)` + `/api/admin/auth/bootstrap`:
  - Permanently locks once `is_completed = TRUE` or any `is_primary_super_admin = TRUE` record exists.
  - Requires Firebase ID token + single-use SHA-256 hashed setup token + atomic user/role/admin_profile/workspace/audit_log insertion.
  - Currently reflects `is_completed: true` bound to `tmarlT1I0EZ0qtFq53vDGPHst1m1`.

## 4. Proposed Scoped Clean-Slate Purge Plan (Awaiting Explicit Owner Confirmation)
**Nothing will be deleted until the owner explicitly approves the exact scope below:**
- **Preserve:** Primary Super Admin (`tmarlT1I0EZ0qtFq53vDGPHst1m1`), all configuration tables, `system_bootstrap_state`, `app_releases`, `app-releases/` bucket binaries, and `audit_logs` (retained for compliance unless explicitly instructed otherwise).
- **Purge Scope (only upon approval):**
  1. Remove test customer row & profile for `3ZlSWCFuB8aZ3ZJuMhatypV5E9g2`, the test `customer_profiles` row on `tmarlT1I0EZ0qtFq53vDGPHst1m1`, and test `user_notifications` (`2`), stale `fcm_tokens` (`1`), test `admin_invitations` (`1` revoked row), stale `user_sessions` (`11`), and test `email_delivery_logs` (`8`).
  2. Delete the 4 non-Primary Firebase Auth test accounts (`3ZlSWCFuB8aZ3ZJuMhatypV5E9g2`, `IZkMD8HpImZczVnkwDciQQDVTu52`, `WrXatySNu4Rnd92Iuc86IUm5rPg1`, `puwkHNDqC5ZMTjoKRWHsUbEpeDO2`), keeping `tmarlT1I0EZ0qtFq53vDGPHst1m1` (`timonbiswas33@gmail.com`) unless a fresh owner bootstrap is requested.
  3. Delete test storage objects under `avatars/tmarlT1I0EZ0qtFq53vDGPHst1m1/*` and `user-profiles/tmarlT1I0EZ0qtFq53vDGPHst1m1/*` while leaving `app-releases/*` untouched.
