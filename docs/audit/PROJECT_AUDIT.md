# SKAVIA — Project Audit Report (Stage A Baseline)

> **Audit Scope:** Full repository (`D:\SKAVIA`) — Flutter mobile application, Next.js 15 Web & Admin Portal, Supabase PostgreSQL `17.11` migrations/functions, GitHub & organization configuration.  
> **Classification:** Proprietary Software Project (`bita-studio` / Contributors: Timon Biswas `@Ti838` [63 commits], Golam Rakib `@Rakib-96` [36 commits]).

---

## 1. Executive Summary

| Layer | Current Inventory | Baseline Check Status | Critical / High Findings |
|---|---|---|---|
| **Flutter Client (`lib/`)** | `385` Dart files, `27` test files | `flutter analyze`: 0 issues; `218 / 218` tests passed | 42 unused Dart files; silent catch in Chat/Auth/Projects; unused `fcm_tokens`; static `skillScore`; `SimulatedCheckoutScreen` naming |
| **Next.js 15 Web (`admin-web/`)** | `226` TS/TSX files (`37` pages, `53` APIs, `19` test suites) | `tsc`: 0, `eslint`: 0, `75 / 75` Vitest passed, `next build`: `63 / 63` pages | End-user portals (`customer-portal`, `business-portal`, `worker-console`) trapped in `(portal)` AdminShell; `Branch Manager` `null`-branch bypass; Finance reconciliation omits branch filter on refunds/payouts |
| **Supabase Backend (`mfsrvtvgjrwrwapkmlxg`)** | `16` synced migrations, `70` RLS tables, `36` functions, `3` Edge Functions, `11` storage bucket rows | Rolled-back live RLS/RPC smoke test + HTTPS Edge probe passed | Missing `file_metadata`, `requirement_analyses` persistence, review completion check & `reputations.completed_jobs` sync, Chat booking/project RLS, `pg_cron` purge/jobs, push Edge Function |
| **GitHub / Legal / Domains / Brand** | `origin = Ti838/SKAVIA.git` | Inspected via `gh` CLI (read-only) | Repo `Ti838/SKAVIA` is **PUBLIC** despite proprietary requirement; `LICENSE` omits collaborator `@Rakib-96` & org `bita-studio`; unverified `.com`/`.app` domains, emails & 90/10 copy across UI |

---

## 2. Prioritized Findings Summary

| ID | Severity | Area | Finding | Target Remediation Stage |
|---|---|---|---|---|
| **AUD-01** | **Critical** | Ownership / Repo | `Ti838/SKAVIA` is `PUBLIC` on GitHub; `LICENSE` credits only Timon Biswas while `git shortlog` proves 2 contributors + `bita-studio` org. | Stage B / J / Final Report (Owner Action Required) |
| **AUD-02** | **Critical** | Web Portals | `/customer-portal`, `/business-portal`, `/worker-console` sit inside `(portal)` AdminShell layout (`ADMIN_SESSION_COOKIE`) and `middleware.ts` 404s them on public surface. | Stage C–E |
| **AUD-03** | **Critical** | Authorization | `assertAuthorized()` (`admin-web/src/server/auth/rbac.ts:158`) allows access when `targetBranchId` is `null`; `/api/admin/services` trusts caller `branchId`. | Stage C–E |
| **AUD-04** | **Critical** | Chat Integrity | `ChatRemoteDataSource.sendMessage()` swallows DB errors returning `localMsg`; RLS allows arbitrary two-user chats without booking/project relationship. | Stage C–E & F–I |
| **AUD-05** | **Critical** | Notifications | `fcm_tokens` table & `notification_preferences` have zero push integration (`firebase_messaging` absent; no push Edge Function). | Stage E–F |
| **AUD-06** | **High** | Database & Reviews | `submit_worker_review` lacks completed-booking verification; `reputations.completed_jobs` never increments; `requirement_analyses` & `file_metadata` missing. | Stage C–D |
| **AUD-07** | **High** | Matching & Sync | `MatchingController` uses static `95/80` `skillScore` without loading `worker_skills`/`requirement_skills`; `AuthRemoteDataSource._syncUserToSupabase` & Project screen catch errors silently. | Stage F–I |
| **AUD-08** | **High** | Finance | `SupabaseFinanceStore.runReconciliation()` skips `branchFilter` on `refunds`/`payouts`; automated payout boundary (`payout-adapter.ts`) should be explicitly marked `AUTO_PAYOUT_UNCONFIGURED`. | Stage C–E |
| **AUD-09** | **High** | Domains / Branding | Hardcoded unverified `.com`/`.app` URLs, placeholder `@skavia.com` emails, unverified Gulshan-2/16524/warranty claims, `CORP` 9-branch & 90/10 split contradictions. | Stage F–I |
| **AUD-10** | **Medium** | Codebase Hygiene | `42` dead `.dart` files, `supabase_schema.sql`, `supabase/schema/` dual-tree, `supabase/.temp/` untracked gaps, `build/` cache, unused web WAVs/mockups, `storage.md` casing. | Stage B |
