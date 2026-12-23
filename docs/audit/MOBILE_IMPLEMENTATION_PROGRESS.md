# SKAVIA — Mobile Implementation Progress
- Implemented `SessionLifecycleService` (single-flight token refresh mutex + explicit offline/expired/revoked states) in `lib/core/services/session_lifecycle_service.dart` and wired into `lib/app/bootstrap.dart` & `main_scaffold_screen.dart`.
- Implemented real-time `PresenceService` (`online`, `away`, `busy`, `do_not_disturb`, `offline`, 35s heartbeat, 90s stale-online expiry, privacy toggles) + `supabase/migrations/20261223000002_user_presence_and_privacy.sql` + `PresenceStatusBadge` in `ChatRoomScreen` & `PrivacyControlsCard`.
- Normalized legacy `CORP -> BIZ` in `BranchModel.fromJson` (`lib/features/customer/data/models/branch_model.dart`).
