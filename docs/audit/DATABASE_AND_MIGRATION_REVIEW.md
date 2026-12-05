# SKAVIA — Database & Migration Review

**Target Project:** Supabase PostgreSQL `mfsrvtvgjrwrwapkmlxg`

## 1. Migration Inventory & Sync Status
- **Live Applied & Synced (Verified via `npx supabase migration list --remote`):** Migrations `20261204000001` through `20261205000018` (`local == remote` on `mfsrvtvgjrwrwapkmlxg` production).
- **Live DB Advisors (`npx supabase db advisors --linked`):** Performance advisors `0 issues`; Security advisors `0 ERROR` findings (`WARN` notices only for intentional authenticated `SECURITY DEFINER` RPCs and non-RPC trigger helpers).

## 2. Schema, RLS & Integrity Summary
- **Row-Level Security Coverage:** Checked statically by [migrations-rls-and-docs.test.ts](file:///D:/SKAVIA/admin-web/tests/unit/migrations-rls-and-docs.test.ts) — every `CREATE TABLE IF NOT EXISTS public.<name>` across all migrations (`>= 70` tables) executes `ALTER TABLE public.<name> ENABLE ROW LEVEL SECURITY;`.
- **Immutable & Maker-Checker Ledgers:** Financial approvals/settlements/refunds, audit logs, and worker commission ledgers use immutable trigger protection and `SECURITY DEFINER` RPCs pinned with `SET search_path = pg_catalog, public`.
- **Reference Seed Only (`supabase/seed.sql`):** Contains only `roles`, `branches`, `commission_rules` (`0.1500` / 15%), and `permissions` — zero fake users, workers, admins, or bookings.

## 3. Changes Introduced in Migration 18 (`20261205000018`)
1. **Tightened `public.can_users_converse(TEXT, TEXT, UUID, UUID)`:** Removed wide-open `worker_profiles` existence branch; requires active `service_requests`, `post_bids`, `match_results`, `projects`/`team_members`, or an already-existing `conversations` thread.
2. **Conversation Scope Immutability Trigger (`trg_conversations_immutable_fields`):** Blocks non-admin/non-service modifications to `participant_one`, `participant_two`, `service_request_id`, and `project_id` on `conversations` updates.
3. **Completed-Project & Duplicate-Review Hardening (`submit_worker_review` & `"Reviews Authenticated Insert"`):** Requires `p.status = 'Completed'` for `project_id` reviews and blocks duplicate unlinked reviews when both `service_request_id` and `project_id` are null.

## 4. Schema-Code Alignment Fix Found & Resolved
- `lib/core/services/fcm_push_service.dart` previously wrote `'token'` and `'last_seen_at'` with `onConflict: 'user_id,token'`, whereas `public.fcm_tokens` (Migration 08 lines 51-59) defines `'device_token'` (`UNIQUE`), `'last_used_at'`, `'platform'`, and `'is_active'`. Aligned in Phase E.
