# SKAVIA Security & Access Control Architecture

## Authentication & Token Verification
- **End-User Mobile Clients:** Firebase Authentication (`skavia-113a3`) bridges directly into Supabase PostgREST using `skavia_uid()` JWT subject verification.
- **Administrative Console (`admin-web`):** HMAC-signed `skavia_admin_session` HttpOnly cookies + Step-Up MFA (`TOTP`, `WebAuthn` passkeys, and single-use recovery codes).
- **4-Surface Isolation:** Multi-host boundaries driven cleanly by `NEXT_PUBLIC_PUBLIC_HOST`, `NEXT_PUBLIC_SUPERADMIN_HOST`, and `NEXT_PUBLIC_ADMIN_HOST` (or unified origin on single-host Vercel preview).

## Authorization & Database RLS
- **PostgreSQL 17 Row Level Security:** Enabled on all **72** public tables. Client writes cannot grant privileges (`user_roles` locked from client inserts/updates/deletes), alter financial splits, spoof reviews without ownership of a completed job/project, or mutate message sender/timestamp/body fields (`fn_protect_message_immutable_fields`).
- **Branch Manager Scoping (`rbac.ts`):** When `session.branchScoped === true`, every mutation validates explicit `targetBranchId` (including blocking `targetBranchId: null`), and collection queries filter by `assignedBranches` derived from DB `user_roles`.
- **Maker-Checker Dual Control:** Payouts and refunds enforce strict Maker != Checker separation (`assertMakerCheckerSeparation`).
- **Automated Hygiene (`pg_cron`):** `skavia_purge_expired_challenges_hourly` removes expired challenge & OTP session records hourly.
