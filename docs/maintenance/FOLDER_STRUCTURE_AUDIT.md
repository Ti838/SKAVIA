# SKAVIA — Folder Structure Audit (Phase A)

> **Scope:** `456` non-generated directories across `D:\SKAVIA` inspected recursively on `2026-12-04`.

---

## 1. Current Top-Level Directory Tree (Condensed Domain View)

```text
D:\SKAVIA
├── .github/workflows/                 # GitHub Actions (build-android-release.yml)
├── admin-web/                         # Next.js 15 App Router Web & Admin Console (273 files)
│   ├── public/
│   │   ├── downloads/                 # Release APK fallbacks & staged-release.json
│   │   ├── images/                    # Web brand/UI logos (mixed snake/kebab case)
│   │   └── sounds/                    # EMPTY (residual from Stage B cleanup)
│   ├── src/
│   │   ├── app/                       # (auth), (portal), (public), (user-portal), api/
│   │   ├── components/                # brand, navigation, sakuga, shell, theme, ui
│   │   ├── features/                  # 17 domain UI feature folders + portals/ + public-website/
│   │   ├── lib/                       # api-client, contracts, design-tokens, l10n, sakuga, types
│   │   └── server/                    # audit, auth, config, db/stores, http, payments, releases, services
│   └── tests/                         # e2e, helpers, integration, unit (Vitest + Playwright)
├── android/ | ios/ | macos/ | windows/ | linux/ | web/   # Native Flutter platform targets
├── assets/                            # Mobile images/ and sounds/
├── docs/                              # Documentation Hub (MIXED UPPERCASE & lowercase folders!)
│   ├── API/ | BRANDING/ | DATABASE/ | INTEGRATIONS/ | LEGAL/ | OPERATIONS/ | ORGANIZATION/ | SECURITY/ | STORAGE/ | WORKFLOWS/
│   └── architecture/ | audit/ | backend/ | deployment/ | development/ | diagrams/ | features/ | maintenance/ | project/ | testing/
├── lib/                               # Flutter Mobile Client (345 Dart files)
│   ├── app/                           # bootstrap, app, config, router, theme
│   ├── core/                          # constants, extensions, network, services, storage, utils (+ EMPTY errors/)
│   ├── data/tables/                   # Forwarding shim database_tables.dart only
│   ├── features/                      # 15 feature-first domains (+ 18 EMPTY sub-layer skeleton folders)
│   ├── l10n/                          # Localization ARB + generated/
│   └── shared/                        # dialogs, empty_states, enums, error_states, loaders, models, motion, screens, widgets
├── supabase/                          # PostgreSQL 17 backend (34 files)
│   ├── functions/                     # 4 Deno Edge Functions (kebab-case)
│   ├── migrations/                    # 17 ordered SQL migrations (01..17)
│   └── scripts/                       # CLI helper scripts (reset_test_data.sql)
└── test/                              # Flutter test suite (28 files in unit/ + widget_test.dart)
```

---

## 2. Structural & Folder Naming Issues Found

### Critical Cross-Platform Risk (`docs/` Casing Collision)
1. **Windows vs. Linux Case Sensitivity Hazard:** `docs/` currently mixes 10 **UPPERCASE** directory names (`API`, `BRANDING`, `DATABASE`, `INTEGRATIONS`, `LEGAL`, `OPERATIONS`, `ORGANIZATION`, `SECURITY`, `STORAGE`, `WORKFLOWS`) with 10 **lowercase** directories (`architecture`, `audit`, `backend`, `deployment`, `development`, `diagrams`, `features`, `maintenance`, `project`, `testing`).
   - During the previous milestone, `docs/TESTING/VERIFICATION_REPORT.md` landed inside `docs/testing/` on case-insensitive NTFS while sibling folders stayed uppercase. On Linux CI runners or web static hosts, `docs/TESTING` vs `docs/testing` resolves as different directories if links mix cases.
   - **Fix:** Normalize every `docs/*` subdirectory to lowercase `kebab-case` (e.g., `docs/api/`, `docs/database/`, `docs/security/`, `docs/testing/`) while using descriptive UPPERCASE `.md` filenames inside documentation sections where established.

### Redundant Empty Directories (`20` Verified Empty Folders)
| Folder Path | Reason Empty | Recommendation |
| :--- | :--- | :--- |
| `admin-web/public/sounds/` | 4 unused `.wav` files removed in Stage B | Delete empty folder in Phase C |
| `lib/core/errors/` | Unused `app_exception.dart` & `failure.dart` removed in Stage B | Delete empty folder in Phase C |
| `lib/features/admin/data/repositories/` | Empty Clean Architecture scaffold | Delete empty folder in Phase C |
| `lib/features/admin/domain/repositories/` | Empty Clean Architecture scaffold | Delete empty folder in Phase C |
| `lib/features/authentication/data/models/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/authentication/data/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/authentication/domain/entities/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/authentication/domain/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/chat/presentation/controllers/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/customer/data/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/customer/domain/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/navigation/domain/models/` | `app_role_mode.dart` removed in Stage B | Delete empty folder (+ empty `lib/features/navigation/domain/`) in Phase C |
| `lib/features/navigation/presentation/controllers/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/reviews/presentation/controllers/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/team_project/data/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/team_project/domain/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/team_project/presentation/controllers/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/worker/data/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/worker/domain/repositories/` | Empty scaffold | Delete empty folder in Phase C |
| `lib/features/worker/presentation/controllers/` | Empty scaffold | Delete empty folder in Phase C |

### Redundant Wrapper Hierarchy (`lib/data/`)
- `lib/data/` exists solely to hold `lib/data/tables/database_tables.dart`, which is a 2-line re-export of `lib/core/constants/database_tables.dart`. Consolidating the 27 imports directly onto `core/constants/database_tables.dart` allows safely removing the redundant `lib/data/` folder in Phase C.

### Flutter Feature Folder Names (`snake_case` vs `kebab-case`)
- Folders `lib/features/ai_assistant`, `lib/features/app_update`, `lib/features/team_project`, `lib/shared/empty_states`, `lib/shared/error_states` use `snake_case`.
- In Dart/Flutter packages, **`snake_case` folder names are idiomatic** (avoiding hyphen/underscore friction with Dart package import URIs and matching all `*_*.dart` files). Attempting to convert Dart source folders to kebab-case would diverge from standard Flutter style without architectural benefit. We recommend **preserving Dart `snake_case`** for `lib/` subdirectories while enforcing **strict `lowercase-kebab-case`** for `docs/`, `admin-web/`, and `supabase/functions/`.
