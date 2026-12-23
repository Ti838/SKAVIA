# SKAVIA — Mobile Backend & Security Report

**Date:** 2026-12-23

- **Firebase -> Supabase Identity:** `AppBootstrap` initializes `SessionLifecycleService` (single-flight token refresh) and `AuthRemoteDataSource` syncs Firebase UID claims via `sync-firebase-auth`.
- **RLS & SQL Hygiene:** `migration_rls_security_audit_test.dart` passes (`0` raw `auth.uid()`, `0` `service_role` keys in `lib/`).
- **Presence Migration (`20261223000002_user_presence_and_privacy.sql`):**
  - `user_presence` + `user_presence_sessions` with `No Direct Write` RLS.
  - `upsert_user_presence` & `get_user_presence` use `public.skavia_uid()`, `SECURITY DEFINER`, `SET search_path = public, pg_temp`, `pg_advisory_xact_lock`, `REVOKE ALL FROM PUBLIC`, `GRANT EXECUTE TO authenticated`.
  - **Status:** Local SQL verified; awaiting owner authorization for `supabase db push --remote`.
