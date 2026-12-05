# SKAVIA Operations Runbook

## 1. Super Admin Continuity
- Primary Super Admin UID: `tmarlT1I0EZ0qtFq53vDGPHst1m1` (`timonbiswas33@gmail.com`).
- Emergency access uses WebAuthn passkeys, TOTP, or single-use hashed recovery codes (`/api/admin/auth/recovery`).

## 2. Finance & Payouts Governance
- Worker payouts and refunds require Step-Up MFA + Maker-Checker dual control (`Company Admin` / `Branch Manager` submits -> `Super Admin` or non-maker checker approves).
- Payout settlement currently operates in `AUTO_PAYOUT_UNCONFIGURED` mode: disburse via bank/MFS portal and record `gateway_payout_ref` in `/finance`.
- Branch-scoped reconciliation (`runReconciliation()`) aggregates net commission (`15%`), `worker_earnings` (`85%`), `payout_requests`, and `refund_requests` scoped to the operator's authorized branches.

## 3. Maintenance Jobs (`pg_cron`)
- Job `skavia_purge_expired_challenges_hourly` (`0 * * * *`) cleans expired OTP and WebAuthn challenge rows from `public.user_sessions`.
- Security & performance advisors can be inspected anytime via Supabase CLI (`npx supabase db advisors --linked`) without mutating production data.
