# SKAVIA — Database Architecture & Completeness Audit

> **Verified Live Environment:** Supabase Project `mfsrvtvgjrwrwapkmlxg` (`ap-northeast-1`), **PostgreSQL `17.11`**, `70` `public` tables (`70/70` RLS enabled), `36` RPC/trigger functions, `16` applied migrations (`20261204000001`..`000016`), and `supabase/seed.sql`.

---

## 1. Live Database Inventory & Clean State Verification
- **Preserved Identity:** Primary Super Admin `tmarlT1I0EZ0qtFq53vDGPHst1m1` (`Timon Biswas`, `timonbiswas33@gmail.com`, `active_mode = 'admin'`, `is_primary_super_admin = true`, `audit_logs = 64`).
- **Fresh Clean User State:** `auth.users = 0`, `public.users = 1`, `worker_profiles = 0`, `customer_profiles = 0`, `service_requests = 0`, `projects = 0`, `payments = 0`.
- **Reference Data (`seed.sql`):** `branches = 8` (`AGRI, BIZ, CONS, DIGI, EVNT, HOME, LOGI, TECH`), `categories = 6`, `services = 18`, `skills = 24`, `roles = 7`, `permissions = 45`, `role_permissions = 87`, active `commission_rules = 1` (`15%` platform fee / `85%` worker pool / `0%` customer surcharge).

---

## 2. Lifecycle Coverage & Schema Gaps

| Lifecycle Stage | Database Coverage | Identified Schema / Logic Gap | Severity | Target Fix |
|---|---|---|---|---|
| **USER** | `users`, `roles`, `user_roles`, `user_addresses`, `user_sessions`, `customer_profiles`, `organization_profiles`, `organization_members` | Clean; `user_sessions` holds transient OTP challenges (`phone_otp`/`email_otp`). | Info | Maintain |
| **SKILL & REQUIREMENT** | `skills`, `worker_skills`, `requirements`, `requirement_skills`, `post_comments`, `post_likes` | `requirement_skills` exists (`20261204000006:25`), but app/edge workflows never populate it. | High | Wire into `PostRequirementScreen` + `MatchingController` |
| **INTELLIGENCE** | **Missing table / columns** | `analyze-requirement` Edge Function outputs (`candidate_skills`, `clarifying_questions`, `urgency`, `provider`) are never stored in DB. | High | Add `public.requirement_analyses` in Migration 17 |
| **MATCHING** | `match_results`, `save_requirement_matches` RPC | Schema supports component scores, but client sends static `95/80` `skill_score`. | High | Wire real overlap calculation in Stage F |
| **WORKER / TEAM / LEADER / PROJECT / TASK** | `worker_profiles`, `teams`, `team_members`, `tasks`, `project_milestones`, RPCs & `is_project_participant` | Complete and RLS recursion fixed (`Migration 16`). `worker_profiles` lacks saved payout destination fields. | Medium | Add payout destination prefs on `worker_profiles` |
| **PAYMENT & EARNING** | `payments`, `invoices`, `transactions`, `refund_requests`, `worker_earnings`, `worker_commission_ledger`, `payout_requests`, `reconciliation_runs` | Ledger/escrow accounting is sound; external B2C auto-payout provider integration is absent (`MANUAL_DISBURSEMENT` / `AUTO_PAYOUT_UNCONFIGURED`). | Info | Document & enforce explicit manual mode |
| **REVIEW & REPUTATION** | `reviews`, `reputations`, `submit_worker_review` RPC | **Gap:** Allows unverified/duplicate reviews without checking completed booking/project ownership; **`reputations.completed_jobs` is never incremented**. | High | Harden `submit_worker_review` & sync `reputations` in Migration 17 |
| **FILE METADATA** | `storage.buckets` + `storage.objects` only | **Missing `public.file_metadata`** registry for uploaded assets (ownership, bucket, path, MIME, size, linked entity). | Medium | Add `public.file_metadata` in Migration 17 |
| **MAINTENANCE / JOBS** | `background_jobs`, `purge_expired_ephemeral_challenges` | No `pg_cron` or scheduled worker execution wired to execute cleanup or queued jobs. | Medium | Configure cleanup schedule / worker dispatch |
