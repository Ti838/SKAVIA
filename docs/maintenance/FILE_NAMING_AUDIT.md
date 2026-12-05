# SKAVIA — File Naming Audit (Phase A)

> **Audit Scope:** Full recursive scan of `D:\SKAVIA` (`456` directories, `944` non-generated source/config/doc/asset files excluding `.git`, `.dart_tool`, `node_modules`, `.next`, `build`, `Pods`, `.gradle`, and ephemeral folders).  
> **Phase A Constraint:** Read-only audit; zero files renamed, moved, or deleted during this phase.

---

## 1. Repository File Distribution by Area

| Top-Level Path | File Count | Established Naming Convention | Compliance Status |
| :--- | :---: | :--- | :--- |
| `lib/` | 345 | Dart `lowercase_with_underscores.dart` | **343/345 compliant** (2 tiny re-export shims flagged; classes PascalCase) |
| `admin-web/` | 273 | Next.js App Router (`page.tsx`, `route.ts`), `PascalCase.tsx` UI, `kebab-case.ts` server/lib | **Mixed hook/asset/test names** (`useDeviceDetection.ts`, mixed `public/images/`, phase/stage tests) |
| `docs/` | 83 | Intended `lowercase-kebab` folders / domain Markdown | **Non-uniform** (10 UPPERCASE folders vs 10 lowercase folders; mixed file cases; phase-numbered name; duplicate changelog/schema overviews) |
| `ios/` | 44 | Xcode / Runner platform standard | **Preserve intact** |
| `android/` | 42 | Gradle / Kotlin / `res/` Android resource standard (`splash_emblem_v31.png` uses API-level Android naming, valid) | **Preserve intact** |
| `supabase/` | 34 | Timestamped `YYYYMMDDHHMMSS_<desc>.sql` migrations + `kebab-case` Edge Function dirs (`index.ts`) | **Compliant** (never rename applied migrations) |
| `test/` | 28 | Dart `*_test.dart` | **14 files use historical `phase*` / `stage_*` names** instead of behavioral domain names |
| `macos/` | 28 | Xcode / Flutter macOS runner standard | **Preserve intact** |
| `windows/` | 18 | CMake / Win32 Flutter runner standard | **Preserve intact** |
| `linux/` | 10 | CMake / GTK Flutter runner standard | **Preserve intact** |
| `assets/` | 8 | Flutter asset `snake_case` (`images/*.png`, `sounds/*.wav`) | **Compliant** |
| `web/` | 7 | Flutter web (`index.html`, `manifest.json`, `icons/`) | **Compliant** |
| Root Files | 24 | Framework/OSS standards (`pubspec.yaml`, `README.md`, `LICENSE`, `CHANGELOG.md`, etc.) | **Compliant** (note `deploy-release.ps1`, `SKAVIA_SRS.pdf`, `REFERENCE_ANALYSIS.md`) |

---

## 2. Detailed File Naming Findings & Classifications

### A. Flutter (`lib/`) — Re-Export Shims & Placement Anomalies
| Current Path | Purpose | Refs Found | Necessary? | Naming Assessment | Safe Recommendation |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `lib/data/tables/database_tables.dart` | 2-line forwarding re-export of `core/constants/database_tables.dart` | 27 imports in `lib/` | Redundant shim | Creates duplicate basename `database_tables.dart` and forces an orphan `lib/data/tables/` hierarchy | **Rewrite 27 imports** directly to `core/constants/database_tables.dart` & remove shim in Phase C |
| `lib/features/customer/presentation/widgets/avatar_picker_sheet.dart` | 3-line forwarding re-export of `features/profile/.../avatar_picker_sheet.dart` | 4 imports (`main_scaffold`, `profile_avatar_picker_card`, `unified_profile_view`, `stage_c` test) | Redundant shim | Duplicate basename `avatar_picker_sheet.dart`; cross-feature import confusion (`profile` importing from `customer`!) | **Rewrite 4 imports** directly to `features/profile/presentation/widgets/avatar_picker_sheet.dart` & remove shim in Phase C |
| `lib/features/app_update/providers/app_update_provider.dart` | `ChangeNotifier` state provider for OTA app updates | Active | Necessary | Sibling features use `presentation/controllers/*_controller.dart`; `providers/` & `services/` break folder symmetry | **Optional move** to `presentation/controllers/` & `data/services/` (or retain if low priority) |
| `lib/features/app_update/services/app_update_service.dart` | OTA release checker & APK downloader service | Active | Necessary | Same as above | Keep filename (`app_update_service.dart`), optional subfolder align |

### B. Next.js Admin Web (`admin-web/`) — Hooks, Public Assets & Test Names
| Current Path | Purpose | Refs Found | Necessary? | Naming Assessment | Safe Recommendation |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `admin-web/src/features/public-website/hooks/useDeviceDetection.ts` | Client React hook detecting ABI/OS/device | 1+ | Necessary | Only `.ts` utility inside `src/` using `camelCase` instead of `kebab-case.ts` (`src/lib/*.ts`, `src/server/**/*.ts`) | Rename to `use-device-detection.ts` (update callers + `vitest` imports) OR document `use*.ts` React hook convention |
| `admin-web/public/images/google_logo.png` | Google SSO button icon | 2 (`StepUpModal`, `LoginScreen`) | Necessary | Mixes `snake_case` with sibling `bita-studio-logo.png` (`kebab-case`) | Rename to `google-logo.png` & update 2 `<img src>` paths |
| `admin-web/public/images/skavia_emblem.png` | SKAVIA emblem image | 2 (`SkaviaBrandMark`, `SmartphoneDeviceMockup`) | Necessary | Mixes `snake_case` with `bita-studio-logo.png` | Rename to `skavia-emblem.png` & update 2 refs |
| `admin-web/public/images/skavia_logo.png` | Primary SKAVIA logo | 4 (`layout.tsx`, `SkaviaBrandMark`) | Necessary | Mixes `snake_case` with `bita-studio-logo.png` (external URLs referencing Vercel logo stay working after deploy) | Rename to `skavia-logo.png` & update 4 refs (confirm before deploying) |
| `admin-web/tests/integration/phase6-admin-completeness.test.ts` | Admin CRUD, service delivery, dispatch integration suite | Vitest | Necessary | Historical `phase6-*` label obscures domain scope | Rename to `admin-portal-workflows.test.ts` |
| `admin-web/tests/unit/phase8-security-hardening.test.ts` | Migration/trigger immutability & PII security checks | Vitest | Necessary | Historical `phase8-*` prefix | Rename to `database-security-hardening.test.ts` |
| `admin-web/tests/unit/phase9-release-readiness.test.ts` | APK inspection, release readiness & policy validation checks | Vitest | Necessary | Historical `phase9-*` prefix | Rename to `release-distribution-readiness.test.ts` |
| `admin-web/tests/unit/phase10-migrations-and-docs.test.ts` | Migration numbering, RLS coverage, seed purity & docs check | Vitest | Necessary | Historical `phase10-*` prefix | Rename to `migrations-rls-and-docs.test.ts` |
| `admin-web/tests/unit/stage-production-completeness.test.ts` | Migration 17, push wiring, 20 Mermaid diagrams & copy audit | Vitest | Necessary | Historical `stage-*` prefix | Rename to `production-completeness-parity.test.ts` |

### C. Flutter Tests (`test/unit/`) — Historical `phase*` / `stage_*` Test Names
| Current Path | Domain Verified | Naming Issue | Recommended Domain-Based Name |
| :--- | :--- | :--- | :--- |
| `test/unit/phase_module_test.dart` | Core validators, formatters & AI fallback | Generic `phase_module` name | `core_validators_and_ai_fallback_test.dart` |
| `test/unit/phase2_catalog_worker_profile_test.dart` | 8-branch taxonomy & worker profile models | `phase2_` prefix | `catalog_and_worker_profile_test.dart` |
| `test/unit/phase3_lifecycle_matching_cancellation_test.dart` | Order lifecycle, matching weights & cancellation rules | `phase3_` prefix | `order_lifecycle_and_matching_test.dart` |
| `test/unit/phase4_milestones_pool_chat_test.dart` | Milestone splits, worker pools & chat models | `phase4_` prefix | `milestone_pool_and_chat_test.dart` |
| `test/unit/phase5_pdf_matching_chat_test.dart` | PDF invoice generation, matching & chat | `phase5_` prefix | `invoice_pdf_and_matching_test.dart` |
| `test/unit/phase5_sync_security_audit_test.dart` | Migration RLS, sync queue & SQL audit parity | `phase5_` prefix | `migration_rls_security_audit_test.dart` |
| `test/unit/phase6_e2e_integration_test.dart` | End-to-end category, AI, matching & booking rules | `phase6_` prefix | `marketplace_workflow_integration_test.dart` |
| `test/unit/phase8_security_and_integrity_test.dart` | Client price tampering & admin route security | `phase8_` prefix | `client_security_integrity_test.dart` |
| `test/unit/stage_b_foundation_shared_test.dart` | App theme, tokens & shared widgets | `stage_b_` prefix | `foundation_theme_and_widgets_test.dart` |
| `test/unit/stage_c_auth_profile_settings_test.dart` | Auth, profile, avatar picker & settings widgets | `stage_c_` prefix | `auth_profile_settings_widgets_test.dart` |
| `test/unit/stage_d_navigation_customer_ai_test.dart` | Navigation shell, customer screens & AI widgets | `stage_d_` prefix | `navigation_customer_ai_widgets_test.dart` |
| `test/unit/stage_e_worker_team_billing_test.dart` | Worker, team project, chat, billing, review & admin UI | `stage_e_` prefix | `worker_team_billing_admin_widgets_test.dart` |
| `test/unit/stage_f_integration_and_branding_test.dart` | Skill-overlap matching, CheckoutEscrow & brand constants | `stage_f_` prefix | `matching_branding_and_checkout_test.dart` |
| `test/unit/skavia_transformation_verification_test.dart` | Redundant product name prefix & generic label | `skavia_transformation_verification` | `platform_branding_and_enums_test.dart` |

### D. Documentation (`docs/`) — Mixed Casing, Duplicate & Outdated Files
| Current Path | Purpose | Refs / Impact | Naming / Content Issue | Recommendation |
| :--- | :--- | :--- | :--- | :--- |
| `docs/API/API_REFERENCE.md`, `docs/BRANDING/...`, `docs/DATABASE/...`, `docs/INTEGRATIONS/...`, `docs/LEGAL/...`, `docs/OPERATIONS/...`, `docs/ORGANIZATION/...`, `docs/SECURITY/...`, `docs/STORAGE/...`, `docs/WORKFLOWS/...` | Authoritative domain documentation | Linked from `README.md` & `docs/README.md` | **UPPERCASE** directories mixed with lowercase `docs/architecture/`, `docs/audit/`, `docs/backend/`, etc.; `docs/testing/` mixes `PHASE6_E2E_VERIFICATION_PLAYBOOK.md` and `VERIFICATION_REPORT.md` | Normalize all `docs/*/` subdirectories to **lowercase kebab-case** (`docs/api/`, `docs/branding/`, `docs/database/`, `docs/integrations/`, `docs/legal/`, `docs/operations/`, `docs/organization/`, `docs/security/`, `docs/storage/`, `docs/workflows/`), updating all links in `README.md` & `docs/README.md` |
| `docs/testing/PHASE6_E2E_VERIFICATION_PLAYBOOK.md` | E2E verification playbook | Referenced in `docs/project/project-status.md` | `PHASE6_` versioned prefix | Rename to `docs/testing/E2E_VERIFICATION_PLAYBOOK.md` & update reference |
| `docs/project/changelog.md` | 5-line redirect stub pointing to root `CHANGELOG.md` | 0 internal code refs | Unnecessary duplicate changelog stub | Remove in Phase C after confirming no external bookmarks require it |
| `docs/DATA_DESIGN.md` | 104-line early data design doc | Still references deleted `supabase/schema/` (`01..11`)! | Obsolete references superseded by `docs/database/SCHEMA_ARCHITECTURE.md` & `docs/backend/DATABASE.md` | Archive/merge or remove in Phase C; replace any incoming links with `docs/database/SCHEMA_ARCHITECTURE.md` |
| `docs/deployment/production-checklist.md` | Production pre-flight checklist | Referenced in `docs/README.md` & old docs | Overlaps conceptually with `docs/deployment/PRODUCTION_DEPLOYMENT.md` | Keep both cleanly scoped (rename `production-checklist.md` -> `PRODUCTION_CHECKLIST.md` to match `PRODUCTION_DEPLOYMENT.md`, `ANDROID_RELEASE.md`, `IOS_RELEASE.md`) |

### E. Files & Directories Intentionally Preserved As-Is (Framework/History Constraints)
- **Supabase SQL Migrations (`supabase/migrations/20261204000001_...` – `000017_...`):** Applied live on project `mfsrvtvgjrwrwapkmlxg`; preserving exact timestamps and filenames is mandatory.
- **Next.js App Router Routes & APIs (`admin-web/src/app/**`):** Reserved route filenames (`page.tsx`, `layout.tsx`, `route.ts`), dynamic segments (`[id]`, `[slug]`, `[releaseId]`), and route groups (`(auth)`, `(portal)`, `(public)`, `(user-portal)`) are valid Next.js 15 conventions and must stay intact.
- **Native Platform Trees (`android/`, `ios/`, `macos/`, `windows/`, `linux/`, `web/`):** Required platform build conventions, bundle identifiers, Gradle/Xcode projects, and Android resource directories (`drawable-night-v21`, `splash_emblem_v31.png`, `res/raw/*.wav`) must stay untouched.
- **APK Release Binaries (`admin-web/public/downloads/skavia-v1.0.0*.apk` & `staged-release.json`):** Referenced by `/api/public/distribution`, `PublishReleasePanel.tsx`, and `ReleasesScreen.tsx`; version numbers inside APK artifact filenames are standard artifact versioning.
- **Root Legal & Governance Files (`LICENSE`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `CONTRIBUTING.md`, `COPYRIGHT.md`, `CONTRIBUTORS.md`, `NOTICE`, `CHANGELOG.md`, `README.md`, `pubspec.yaml`, `tsconfig.json`):** Standard open-source/enterprise root filenames.
