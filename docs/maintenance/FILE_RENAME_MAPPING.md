# SKAVIA — Executed File & Folder Rename Mapping (Phase B–C)

All renames, consolidations, and safe removals approved from [FILE_RENAME_PLAN.md](FILE_RENAME_PLAN.md) were executed via Git/case-safe two-step operations with all imports, asset paths, routes, and documentation links updated.

---

## 1. Documentation Folders & Files (`docs/`)

| Kind | Old Path | New Path / Disposition |
| :--- | :--- | :--- |
| Dir (Case-Safe) | `docs/API/` | `docs/api/` |
| Dir (Case-Safe) | `docs/BRANDING/` | `docs/branding/` |
| Dir (Case-Safe) | `docs/DATABASE/` | `docs/database/` |
| Dir (Case-Safe) | `docs/INTEGRATIONS/` | `docs/integrations/` |
| Dir (Case-Safe) | `docs/LEGAL/` | `docs/legal/` |
| Dir (Case-Safe) | `docs/OPERATIONS/` | `docs/operations/` |
| Dir (Case-Safe) | `docs/ORGANIZATION/` | `docs/organization/` |
| Dir (Case-Safe) | `docs/SECURITY/` | `docs/security/` |
| Dir (Case-Safe) | `docs/STORAGE/` | `docs/storage/` |
| Dir (Case-Safe) | `docs/WORKFLOWS/` | `docs/workflows/` |
| File Rename | `docs/testing/PHASE6_E2E_VERIFICATION_PLAYBOOK.md` | `docs/testing/E2E_VERIFICATION_PLAYBOOK.md` |
| File Rename | `docs/deployment/production-checklist.md` | `docs/deployment/PRODUCTION_CHECKLIST.md` |
| Phase C Removal | `docs/project/changelog.md` | Removed stub (superseded by root `CHANGELOG.md`) |
| Phase C Removal | `docs/DATA_DESIGN.md` | Removed obsolete schema overview (superseded by `docs/database/SCHEMA_ARCHITECTURE.md` & `docs/backend/DATABASE.md`) |

---

## 2. Next.js Admin Web (`admin-web/`)

| Kind | Old Path | New Path | References Updated |
| :--- | :--- | :--- | :--- |
| Hook Rename | `admin-web/src/features/public-website/hooks/useDeviceDetection.ts` | `admin-web/src/features/public-website/hooks/use-device-detection.ts` | `DownloadHubScreen.tsx`, `PublicEcosystemSections.tsx`, `DeviceCompatibilityCard.tsx` |
| Web Image | `admin-web/public/images/google_logo.png` | `admin-web/public/images/google-logo.png` | `StepUpModal.tsx`, `LoginScreen.tsx` |
| Web Image | `admin-web/public/images/skavia_emblem.png` | `admin-web/public/images/skavia-emblem.png` | `SkaviaBrandMark.tsx`, `SmartphoneDeviceMockup.tsx` |
| Web Image | `admin-web/public/images/skavia_logo.png` | `admin-web/public/images/skavia-logo.png` | `layout.tsx`, `SkaviaBrandMark.tsx` |
| Integration Test | `admin-web/tests/integration/phase6-admin-completeness.test.ts` | `admin-web/tests/integration/admin-portal-workflows.test.ts` | `docs/testing/VERIFICATION_REPORT.md` |
| Unit Test | `admin-web/tests/unit/phase8-security-hardening.test.ts` | `admin-web/tests/unit/database-security-hardening.test.ts` | `docs/testing/VERIFICATION_REPORT.md` |
| Unit Test | `admin-web/tests/unit/phase9-release-readiness.test.ts` | `admin-web/tests/unit/release-distribution-readiness.test.ts` | `docs/testing/VERIFICATION_REPORT.md` |
| Unit Test | `admin-web/tests/unit/phase10-migrations-and-docs.test.ts` | `admin-web/tests/unit/migrations-rls-and-docs.test.ts` | `docs/testing/VERIFICATION_REPORT.md` |
| Unit Test | `admin-web/tests/unit/stage-production-completeness.test.ts` | `admin-web/tests/unit/production-completeness-parity.test.ts` | `docs/testing/VERIFICATION_REPORT.md` |

---

## 3. Flutter Shims & Empty Folders (`lib/`, `admin-web/public/`)

| Kind | Old Path | Disposition |
| :--- | :--- | :--- |
| Shim Consolidated | `lib/data/tables/database_tables.dart` | Rewrote all `27` Dart imports directly to `lib/core/constants/database_tables.dart`; removed shim & empty `lib/data/` |
| Shim Consolidated | `lib/features/customer/presentation/widgets/avatar_picker_sheet.dart` | Rewrote `4` imports directly to `lib/features/profile/presentation/widgets/avatar_picker_sheet.dart`; removed shim |
| Empty Dirs Pruned | `25` empty directories (`admin-web/public/sounds`, `lib/core/errors`, `lib/data[/tables]`, `lib/features/{admin,authentication,navigation}/domain[/models]`, + `17` empty `repositories/` / `controllers/` / `models/` / `entities/` scaffold folders) | Removed cleanly |

---

## 4. Flutter Unit & Widget Tests (`test/unit/`)

| Old Path | New Domain-Based Path |
| :--- | :--- |
| `test/unit/phase_module_test.dart` | `test/unit/core_validators_and_ai_fallback_test.dart` |
| `test/unit/phase2_catalog_worker_profile_test.dart` | `test/unit/catalog_and_worker_profile_test.dart` |
| `test/unit/phase3_lifecycle_matching_cancellation_test.dart` | `test/unit/order_lifecycle_and_matching_test.dart` |
| `test/unit/phase4_milestones_pool_chat_test.dart` | `test/unit/milestone_pool_and_chat_test.dart` |
| `test/unit/phase5_pdf_matching_chat_test.dart` | `test/unit/invoice_pdf_and_matching_test.dart` |
| `test/unit/phase5_sync_security_audit_test.dart` | `test/unit/migration_rls_security_audit_test.dart` |
| `test/unit/phase6_e2e_integration_test.dart` | `test/unit/marketplace_workflow_integration_test.dart` |
| `test/unit/phase8_security_and_integrity_test.dart` | `test/unit/client_security_integrity_test.dart` |
| `test/unit/stage_b_foundation_shared_test.dart` | `test/unit/foundation_theme_and_widgets_test.dart` |
| `test/unit/stage_c_auth_profile_settings_test.dart` | `test/unit/auth_profile_settings_widgets_test.dart` |
| `test/unit/stage_d_navigation_customer_ai_test.dart` | `test/unit/navigation_customer_ai_widgets_test.dart` |
| `test/unit/stage_e_worker_team_billing_test.dart` | `test/unit/worker_team_billing_admin_widgets_test.dart` |
| `test/unit/stage_f_integration_and_branding_test.dart` | `test/unit/matching_branding_and_checkout_test.dart` |
| `test/unit/skavia_transformation_verification_test.dart` | `test/unit/platform_branding_and_enums_test.dart` |
