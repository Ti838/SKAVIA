# SKAVIA — Authoritative Codebase Structure & Naming Guide

## 1. Repository Architecture Tree

```text
SKAVIA/
├── .github/workflows/                 # Multi-platform CI/CD (ci.yml, build-android-release.yml, release-ios.yml, release-windows.yml, release-macos.yml)
├── admin-web/                         # Next.js 15 App Router Public Website & 4 Admin Portals
│   ├── public/
│   │   ├── images/                    # Brand assets (kebab-case)
│   │   └── videos/                    # Public product walkthrough media
│   ├── src/
│   │   ├── app/
│   │   │   ├── (auth)/                # Role-specific logins, invitation activations, access-denied
│   │   │   ├── (portal)/              # Protected Super Admin, Company Admin & Branch Manager Console
│   │   │   ├── (public)/              # Public website routes (home, about, our-branches, services-catalog, download, contact, legal)
│   │   │   ├── (staff-portal)/        # Unified permission-gated Staff Portal (/staff) & Admin HR Console (/hr)
│   │   │   └── api/                   # /api/admin/*, /api/staff/*, /api/hr/* & /api/public/*
│   │   ├── components/                # Shared React UI primitives (brand, navigation, sakuga, shell, theme, ui)
│   │   ├── features/                  # Domain feature modules:
│   │   │   ├── public-website/        # Modular public site: data/, components/, screens/, hooks/
│   │   │   ├── finance/               # Maker-checker ledger + modular components/
│   │   │   └── ...                    # admins, auth, bookings, branches, customers, dashboard, disputes, hr, legal, notifications, portals, releases, reports, security, services, settings, staff, support, teams, verifications, workers
│   │   ├── lib/                       # api-client, contracts, design-tokens, l10n, sakuga, types
│   │   └── server/                    # audit, auth, config, db/ (records.ts, repository.ts, stores/), http, payments, public, releases, services
│   └── tests/                         # Domain-named Vitest unit/integration & Playwright E2E suites
├── android/ | ios/ | macos/ | windows/ | linux/ | web/   # Native Flutter platform targets
├── assets/                            # Mobile images/ and sounds/ (snake_case)
├── docs/                              # Engineering, backend, security, deployment, diagrams & maintenance docs
│   ├── architecture/                  # PROJECT_ARCHITECTURE.md, system-overview, portal routing & specs
│   ├── branding/                      # BRAND_GUIDELINES.md & REFERENCE_ANALYSIS.md
│   ├── reports/                       # 8 Formal V1.0.0 PDFs + Editable Markdown Sources
│   └── ...                            # api/, backend/, database/, deployment/, development/, diagrams/, features/, financial-system/, integrations/, legal/, maintenance/, operations/, organization/, project/, security/, storage/, testing/, workflows/
├── lib/                               # Flutter Mobile Client (Feature-First Clean Architecture)
│   ├── app/                           # bootstrap.dart, app.dart, config/, router/, theme/
│   ├── core/                          # constants/, extensions/, network/, services/, storage/, utils/
│   ├── features/                      # 16 domain feature modules (data/, domain/, presentation/)
│   ├── l10n/                          # Localization ARB & generated Dart files
│   └── shared/                        # Design system widgets, Sakuga motion, dialogs, empty/error states
├── scripts/                           # Operational CLI & CI scripts (start-admin-web.cmd, deploy-release.ps1, check-release-consistency.mjs)
├── supabase/                          # Supabase PostgreSQL 17 Backend
│   ├── functions/                     # 5 Deno Edge Functions
│   ├── migrations/                    # 36 sequential timestamped SQL migrations
│   └── scripts/                       # Database maintenance scripts (reset_test_data.sql)
└── test/                              # Flutter unit & widget test suite (31 files)
```

---

## 2. Enforced Naming Conventions by Ecosystem

| Stack / Directory | Folder Rule | File Rule | Examples |
| :--- | :--- | :--- | :--- |
| **Flutter (`lib/`, `test/`)** | `lowercase_with_underscores` | `lowercase_with_underscores.dart` (`PascalCase` classes) | `worker_profile_remote_datasource.dart`, `checkout_escrow_screen.dart` |
| **Next.js Components** | `lowercase-kebab-case` | `PascalCase.tsx` (`app/` routes keep reserved `page.tsx`, `layout.tsx`, `route.ts`) | `FinanceScreen.tsx`, `MakerRequestForm.tsx`, `CareersScreen.tsx` |
| **Next.js Server/Lib/Hooks/Tests** | `lowercase-kebab-case` | `lowercase-kebab-case.ts` | `use-device-detection.ts`, `records.ts`, `migrations-rls-and-docs.test.ts` |
| **Web Static Assets (`admin-web/public/images/`)** | `lowercase-kebab-case` | `lowercase-kebab-case.png` | `skavia-logo.png`, `google-logo.png` |
| **Mobile Assets (`assets/`)** | `lowercase_with_underscores` | `snake_case.*` | `skavia_logo.png`, `urgent_dispatch.wav` |
| **Documentation (`docs/`)** | Strictly `lowercase-kebab-case` | Reference docs UPPERCASE `.md` (`PROJECT_ARCHITECTURE.md`); guides/diagrams `kebab-case` | `docs/security/SECURITY_ARCHITECTURE.md`, `docs/diagrams/user-journey.mmd` |
| **Supabase (`supabase/`)** | `kebab-case` Edge dirs | Timestamped `YYYYMMDDHHMMSS_<desc>.sql` | `supabase/functions/send-push-notification/index.ts` |