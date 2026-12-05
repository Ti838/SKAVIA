# SKAVIA — Complete File & Folder Rename Plan (Phase A Proposal)

> [!IMPORTANT]
> **NO FILES WERE MODIFIED, RENAMED, MOVED, OR DELETED IN PHASE A.**  
> Review each proposed batch below. Execution begins in Phase B & Phase C **only after explicit user approval**.

---

## 1. Naming Standard Adopted per Ecosystem
- **Flutter / Dart (`lib/`, `test/`):** `lowercase_with_underscores.dart` filenames and `snake_case` subfolders; `PascalCase` Dart classes. Domain-descriptive test filenames without `phaseN_` / `stage_X_` labels.
- **Next.js / TypeScript (`admin-web/`):** Next.js App Router conventions (`page.tsx`, `layout.tsx`, `route.ts`, `middleware.ts`, dynamic `[id]`/`[slug]`); React component files in `PascalCase.tsx`; server modules/utilities/hooks/test files & public assets in `kebab-case` (`*.ts`, `*.test.ts`, `public/images/*.png`).
- **Supabase (`supabase/`):** Immutable timestamped migrations (`YYYYMMDDHHMMSS_*.sql`), `kebab-case` Edge Function directories with `index.ts`.
- **Documentation (`docs/`):** Strict **lowercase `kebab-case` directories** everywhere (`docs/api/`, `docs/database/`, `docs/testing/`, etc.) so Linux and Windows paths behave identically; descriptive Markdown filenames (`UPPERCASE.md` in reference/audit/ops folders or consistent `kebab-case` per folder without `PHASE6_` labels).

---

## 2. Exact `old path -> new path` Rename & Consolidation Mapping

### Batch 1 — Documentation Folder Normalization & Stale/Stub Cleanup (Low Risk)
| Action | Old Path | Proposed New Path / Target | References to Update |
| :--- | :--- | :--- | :--- |
| Rename Dir | `docs/API/` | `docs/api/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/BRANDING/` | `docs/branding/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/DATABASE/` | `docs/database/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/INTEGRATIONS/` | `docs/integrations/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/LEGAL/` | `docs/legal/` | `README.md`, `docs/README.md`, `docs/ORGANIZATION/ORGANIZATION_PROFILE.md` if linked |
| Rename Dir | `docs/OPERATIONS/` | `docs/operations/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/ORGANIZATION/` | `docs/organization/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/SECURITY/` | `docs/security/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/STORAGE/` | `docs/storage/` | `README.md`, `docs/README.md` |
| Rename Dir | `docs/WORKFLOWS/` | `docs/workflows/` | `README.md`, `docs/README.md` |
| Rename File | `docs/testing/PHASE6_E2E_VERIFICATION_PLAYBOOK.md` | `docs/testing/E2E_VERIFICATION_PLAYBOOK.md` | `docs/project/project-status.md`, `docs/README.md` |
| Remove Stub (Phase C) | `docs/project/changelog.md` | *(Remove; keep root `CHANGELOG.md`)* | Verify zero external links |
| Remove/Merge Stale (Phase C) | `docs/DATA_DESIGN.md` | *(Archive/remove; superseded by `docs/database/SCHEMA_ARCHITECTURE.md`)* | Verify zero links (`step 4802` check) |

### Batch 2 — Next.js `admin-web` Hook, Public Image & Test File Standardization (Low–Medium Risk)
| Action | Old Path | Proposed New Path | References to Update |
| :--- | :--- | :--- | :--- |
| Rename File | `admin-web/src/features/public-website/hooks/useDeviceDetection.ts` | `admin-web/src/features/public-website/hooks/use-device-detection.ts` | Imports in `DownloadHubScreen.tsx`, `PublicEcosystemSections.tsx`, `device-detection.test.ts` |
| Rename Asset | `admin-web/public/images/google_logo.png` | `admin-web/public/images/google-logo.png` | `StepUpModal.tsx:245`, `LoginScreen.tsx:532` |
| Rename Asset | `admin-web/public/images/skavia_emblem.png` | `admin-web/public/images/skavia-emblem.png` | `SkaviaBrandMark.tsx:43`, `SmartphoneDeviceMockup.tsx:129` |
| Rename Asset | `admin-web/public/images/skavia_logo.png` | `admin-web/public/images/skavia-logo.png` | `layout.tsx:67,81,136`, `SkaviaBrandMark.tsx:27` *(note: live Vercel deployment sync needed if external SEO OG card points to URL)* |
| Rename Test | `admin-web/tests/integration/phase6-admin-completeness.test.ts` | `admin-web/tests/integration/admin-portal-workflows.test.ts` | Any docs/reports referencing filename |
| Rename Test | `admin-web/tests/unit/phase8-security-hardening.test.ts` | `admin-web/tests/unit/database-security-hardening.test.ts` | Any docs/reports referencing filename |
| Rename Test | `admin-web/tests/unit/phase9-release-readiness.test.ts` | `admin-web/tests/unit/release-distribution-readiness.test.ts` | Any docs/reports referencing filename |
| Rename Test | `admin-web/tests/unit/phase10-migrations-and-docs.test.ts` | `admin-web/tests/unit/migrations-rls-and-docs.test.ts` | Any docs/reports referencing filename |
| Rename Test | `admin-web/tests/unit/stage-production-completeness.test.ts` | `admin-web/tests/unit/production-completeness-parity.test.ts` | Any docs/reports referencing filename |

### Batch 3 — Flutter Re-Export Shim Consolidation & Empty Directory Cleanup (Low Risk)
| Action | Old Path | Proposed New Path / Resolution | References to Update |
| :--- | :--- | :--- | :--- |
| Consolidate Shim | `lib/data/tables/database_tables.dart` | Point all imports directly to `lib/core/constants/database_tables.dart`, then delete `lib/data/` | `27` Dart files across `lib/core/` & `lib/features/` |
| Consolidate Shim | `lib/features/customer/presentation/widgets/avatar_picker_sheet.dart` | Point all imports directly to `lib/features/profile/presentation/widgets/avatar_picker_sheet.dart`, then delete shim | `main_scaffold_screen.dart`, `profile_avatar_picker_card.dart`, `unified_profile_view.dart`, `stage_c_..._test.dart` |
| Remove Empty Dirs | `20` empty directories (`admin-web/public/sounds/`, `lib/core/errors/`, 18 empty `lib/features/*` subdirs) | Remove empty directories cleanly in Phase C | None (0 files inside) |

### Batch 4 — Flutter Test Suite Naming Standardization (Low Risk)
| Old Path (`test/unit/`) | Proposed New Path (`test/unit/`) |
| :--- | :--- |
| `phase_module_test.dart` | `core_validators_and_ai_fallback_test.dart` |
| `phase2_catalog_worker_profile_test.dart` | `catalog_and_worker_profile_test.dart` |
| `phase3_lifecycle_matching_cancellation_test.dart` | `order_lifecycle_and_matching_test.dart` |
| `phase4_milestones_pool_chat_test.dart` | `milestone_pool_and_chat_test.dart` |
| `phase5_pdf_matching_chat_test.dart` | `invoice_pdf_and_matching_test.dart` |
| `phase5_sync_security_audit_test.dart` | `migration_rls_security_audit_test.dart` |
| `phase6_e2e_integration_test.dart` | `marketplace_workflow_integration_test.dart` |
| `phase8_security_and_integrity_test.dart` | `client_security_integrity_test.dart` |
| `stage_b_foundation_shared_test.dart` | `foundation_theme_and_widgets_test.dart` |
| `stage_c_auth_profile_settings_test.dart` | `auth_profile_settings_widgets_test.dart` |
| `stage_d_navigation_customer_ai_test.dart` | `navigation_customer_ai_widgets_test.dart` |
| `stage_e_worker_team_billing_test.dart` | `worker_team_billing_admin_widgets_test.dart` |
| `stage_f_integration_and_branding_test.dart` | `matching_branding_and_checkout_test.dart` |
| `skavia_transformation_verification_test.dart` | `platform_branding_and_enums_test.dart` |

### Optional / Low-Benefit Churn (Proposed **Keep As-Is** Unless Explicitly Requested)
- `lib/features/app_update/providers/` & `services/`: Moving these into `presentation/controllers/` & `data/services/` touches ~12 imports for minor symmetry gain.
- `lib/features/portals/` vs individual feature folders in `admin-web`: `CustomerPortalScreen`, `BusinessPortalScreen`, `WorkerConsoleScreen` logically share non-admin portal lookup helpers under `features/portals/`.
- `deploy-release.ps1` at repo root vs `scripts/deploy-release.ps1`: Works directly from root (`.\deploy-release.ps1`). Moving requires updating CI/docs if desired.
- Windows NTFS case-only renames (`docs/API` -> `docs/api`): **MUST use a two-step `git mv` via temp name (`docs/API` -> `docs/_api_tmp` -> `docs/api`) on Windows** so Git index and Linux remotes both reflect lowercase casing cleanly!

---

## 3. Potential Breaking Changes & Mitigations
1. **Windows Case-Insensitive Rename Trap (`docs/API` -> `docs/api`):** Windows filesystem treats `docs/API` and `docs/api` as identical. Using plain filesystem rename leaves stale uppercase paths in Git index, breaking Linux deployments. **Mitigation:** Execute two-step `git mv docs/X docs/_tmp_x; git mv docs/_tmp_x docs/x` for every case-only rename.
2. **External URLs for `admin-web/public/images/skavia_logo.png`:** `admin-web/src/app/layout.tsx:136` references `https://skavia-bd.vercel.app/images/skavia_logo.png`. Renaming to `skavia-logo.png` requires updating `layout.tsx` AND re-deploying Vercel (or keeping `skavia-logo.png` ready on next deploy).
3. **27 Cross-Module Flutter Imports (`lib/data/tables/database_tables.dart`):** Updating imports touches 27 files across `lib/core/` and `lib/features/`. Must be followed immediately by `flutter analyze` and `flutter test`.
4. **Flutter Windows Symlink Behavior (`flutter pub get`):** As observed in prior runs, Developer Mode symlinks can warn on `flutter pub get`; run `flutter analyze --no-pub lib test` and `flutter test --no-pub` after each batch, plus `npm run typecheck`, `npm run lint`, `npm run test`, `npm run build` in `admin-web/`.

---

## 4. Phased Verification Plan (Post-Approval)
- **After Batch 1 (`docs/` casing & doc links):** Verify zero broken relative links in `README.md`, `docs/README.md`, and run `vitest run tests/unit/phase10-migrations-and-docs.test.ts` (before renaming it).
- **After Batch 2 (`admin-web/` hooks, images & tests):** Run `npm run typecheck`, `npm run lint`, `npm run test`, and `npm run build` in `D:\SKAVIA\admin-web`.
- **After Batch 3 (`lib/` shims & empty dirs):** Run `flutter analyze --no-pub lib test` and `flutter test --no-pub`.
- **After Batch 4 (`test/unit/` test renames):** Run `flutter analyze --no-pub lib test` and `flutter test --no-pub`, plus update `FILE_RENAME_MAPPING.md`, `CODEBASE_STRUCTURE.md`, `CLEANUP_REPORT.md`, and `README.md` with the final verified tree.
