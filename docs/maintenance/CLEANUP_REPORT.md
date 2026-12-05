# SKAVIA — Comprehensive Cleanup & Naming Standardization Report

## 1. Stage B Cleanup (Dead Files & Build Artifacts)
- **Directories Removed:** `D:\SKAVIA\build/` (~174 MB local build cache), `D:\SKAVIA\supabase\schema/` (13 legacy pre-migration SQL modules after migrating tests to `supabase/migrations/`).
- **Files Removed (`56` exact targets):** `42` dead `.dart` files + `app_role_mode.dart`, `supabase_schema.sql`, `4` stale duplicate docs in `docs/backend/`, `4` unused `.wav` audio files in `admin-web/public/sounds/`, `3` unused mockup PNGs in `admin-web/public/images/`, and `admin-web/src/components/navigation/LanguageSwitcher.tsx`.
- **Git & Config Hygiene:** Untracked `supabase/.temp/` via `git rm --cached`, added `supabase/.temp/` to `.gitignore`, and normalized `docs/backend/storage.md` -> `docs/backend/STORAGE.md`.

## 2. Codebase Naming Standardization & Phase C Cleanup (Batches 1–4)
- **Batch 1 (`docs/` Structure):** Case-safely normalized all 10 UPPERCASE `docs/*` directories (`API` -> `api`, `BRANDING` -> `branding`, `DATABASE` -> `database`, `INTEGRATIONS` -> `integrations`, `LEGAL` -> `legal`, `OPERATIONS` -> `operations`, `ORGANIZATION` -> `organization`, `SECURITY` -> `security`, `STORAGE` -> `storage`, `WORKFLOWS` -> `workflows`), renamed `PHASE6_E2E_VERIFICATION_PLAYBOOK.md` -> `E2E_VERIFICATION_PLAYBOOK.md` and `production-checklist.md` -> `PRODUCTION_CHECKLIST.md`, and updated all README/docs links.
- **Batch 2 (`admin-web/`):** Renamed `useDeviceDetection.ts` -> `use-device-detection.ts`, standardized `public/images/*.png` to `kebab-case` (`google-logo.png`, `skavia-emblem.png`, `skavia-logo.png`), and renamed `5` `phase*`/`stage-*` Vitest test suites to clear domain names (`admin-portal-workflows.test.ts`, `database-security-hardening.test.ts`, `release-distribution-readiness.test.ts`, `migrations-rls-and-docs.test.ts`, `production-completeness-parity.test.ts`).
- **Batch 3 (`lib/` Shims & Empty Folders):** Rewrote all `27` imports of `lib/data/tables/database_tables.dart` -> `core/constants/database_tables.dart`, rewrote `4` imports of `customer/.../avatar_picker_sheet.dart` -> `profile/.../avatar_picker_sheet.dart`, removed both shims and `lib/data/`, and deleted `25` empty directories (`admin-web/public/sounds`, `lib/core/errors`, `lib/features/navigation/domain`, `lib/features/authentication/domain`, `lib/features/admin/domain`, and unused empty scaffold directories).
- **Batch 4 (`test/unit/`):** Renamed all `14` `phase*`/`stage_*`/`skavia_transformation_verification` Dart test files to descriptive domain-based names (`FILE_RENAME_MAPPING.md`).
- **Phase C Stale Docs:** Removed `docs/project/changelog.md` redirect stub and superseded `docs/DATA_DESIGN.md` after verifying zero active codebase links.

See exact 1-to-1 rename log in [FILE_RENAME_MAPPING.md](FILE_RENAME_MAPPING.md) and finalized layout in [CODEBASE_STRUCTURE.md](CODEBASE_STRUCTURE.md).
