# SKAVIA — Removed Files & Consolidation Registry

## 1. Removed Files & Directories (Exact Manifest)

- **Build & CLI Cache:** `build/` (regenerable Flutter cache), `supabase/.temp/` (untracked from Git & added to `.gitignore`).
- **Legacy Schema Replaced by `supabase/migrations/` (`01..16`):**
  - `supabase_schema.sql`
  - `supabase/schema/` (`01_identity_and_rbac.sql` through `13_phase8_security_and_integrity_hardening.sql`)
- **Stale Duplicate Backend Docs Replaced by Authoritative Stage 2 Docs:**
  - `docs/backend/api-reference.md`
  - `docs/backend/database-schema.md`
  - `docs/backend/rls-security.md`
  - `docs/backend/supabase-integration.md`
  - (`docs/backend/storage.md` case-normalized to `docs/backend/STORAGE.md`)
- **Unused Web Assets & Stubs (`admin-web`):**
  - `admin-web/public/sounds/job_completed.wav`
  - `admin-web/public/sounds/message_chime.wav`
  - `admin-web/public/sounds/notification_sound.wav`
  - `admin-web/public/sounds/urgent_dispatch.wav`
  - `admin-web/public/images/skavia_app_mockup.png`
  - `admin-web/public/images/skavia_app_mockup_dark.png`
  - `admin-web/public/images/skavia_app_mockup_light.png`
  - `admin-web/src/components/navigation/LanguageSwitcher.tsx`
- **Unused Flutter Files (`43` files):**
  - `lib/features/navigation/domain/models/app_role_mode.dart`
  - `lib/core/errors/app_exception.dart`, `lib/core/errors/failure.dart`
  - `lib/core/extensions/string_extensions.dart`, `lib/core/network/network_info.dart`
  - `lib/core/services/device_permission_service.dart`, `lib/core/services/logging_service.dart`
  - Unused repositories/entities (`12`): `admin_repository*.dart`, `auth_repository*.dart`, `user_entity.dart`, `user_account_model.dart`, `customer_repository*.dart`, `project_repository*.dart`, `worker_repository*.dart`
  - Unused ChangeNotifier controllers (`7`): `chat_controller.dart`, `customer_dashboard_controller.dart`, `navigation_mode_controller.dart`, `review_controller.dart`, `project_controller.dart`, `worker_dashboard_controller.dart`, `worker_profile_controller.dart`
  - Empty seed/fallback stubs (`2`): `job_feed_seed_data.dart`, `project_fallback_data.dart`
  - Superseded screens & widgets (`15`): `onboarding_auth_sheet.dart`, `platform_info_sheet.dart`, `role_selection_card.dart`, `worker_public_profile_screen.dart`, `catalog_search_bar.dart`, `dashboard_action_hub_grid.dart`, `featured_service_pill.dart`, `hero_banner_card.dart`, `live_job_feed_filter_bar.dart`, `dashboard_settings_sheet.dart`, `profile_menu_tile.dart`, `worker_dashboard_screen.dart`, `feature_gate_dialog.dart`, `app_loading_indicator.dart`, `technicians_artwork_widget.dart`

## 2. Updated Tests
- `admin-web/tests/unit/phase8-security-hardening.test.ts` -> inspects `supabase/migrations/20261204000011`, `000012`, `000015`.
- `admin-web/tests/unit/phase9-release-readiness.test.ts` -> verifies contiguous numbering in `supabase/migrations/`.
- `test/unit/phase5_sync_security_audit_test.dart` -> scans `supabase/migrations/` for `auth.uid()` parity.
