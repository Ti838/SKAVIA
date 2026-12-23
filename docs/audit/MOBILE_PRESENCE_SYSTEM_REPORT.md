# SKAVIA — Mobile Real-Time Presence System Report

**Date:** 2026-12-23
**Implementation:** [20261223000002_user_presence_and_privacy.sql](file:///d:/SKAVIA/supabase/migrations/20261223000002_user_presence_and_privacy.sql), [presence_service.dart](file:///d:/SKAVIA/lib/core/services/presence_service.dart), [presence_status_badge.dart](file:///d:/SKAVIA/lib/shared/widgets/presence_status_badge.dart)

## Architecture
- **Online Presence vs. Worker Job Availability:** `UserPresenceStatus` (`online`, `away`, `busy`, `do_not_disturb`, `offline`) is strictly decoupled from `worker_profiles.is_available`.
- **Stale Expiry & Lifecycle:** `PresenceService` sends a 35s foreground heartbeat, updates on `AppLifecycleState` (`resumed`/`paused`/`detached`), clears on logout (`clearOnLogout`), and expires stale online heartbeats after 90 seconds.
- **Privacy Controls:** `PrivacyControlsCard` exposes `Show Online Status` and `Show Last Seen Timestamp` toggles persisted locally and synced to `upsert_user_presence`.
- **UI Integration:** `PresenceStatusBadge` is wired into `ChatRoomScreen` AppBar.
- **Pending External Step:** Apply migration `20261223000002_user_presence_and_privacy.sql` to remote Supabase `mfsrvtvgjrwrwapkmlxg` when authorized (`PresenceService` fails gracefully until deployed).

## Multi-Device Aggregation & Realtime Streams (2026-12-23)
- **Per-Device Sessions:** public.user_presence_sessions ((user_id, device_id) PK) tracks each device independently; upsert_user_presence aggregates active non-stale devices (online > away > busy > do_not_disturb > offline) and maintains ctive_device_count, so one device logging out does not hide another active online session.
- **Realtime Watchers:** PresenceService.watchUserPresence / unwatchUserPresence use reference-counted RealtimeChannel subscriptions on public.user_presence and are wired into ChatRoomScreen and WorkerProfileDetailScreen.
- **Production Migration Command (Awaiting Owner Authorization):** supabase db push --remote (or supabase migration up --remote) against mfsrvtvgjrwrwapkmlxg.
