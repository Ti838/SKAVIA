# SKAVIA — Authoritative Codebase Structure & Naming Guide

## 1. Repository Architecture Tree

```text
SKAVIA/
├── .github/workflows/                 # CI/CD workflows (build-android-release.yml)
├── admin-web/                         # Next.js 15 App Router Public Website & 4 Admin Portals
│   ├── public/
│   │   ├── images/                    # Brand assets (kebab-case: bita-studio-logo, google-logo, skavia-emblem, skavia-logo)
│   │   └── videos/                    # Public product walkthrough media
│   ├── src/
│   │   ├── app/
│   │   │   ├── (auth)/                # Role-specific logins, invitation activations, access-denied
│   │   │   ├── (portal)/              # Protected Super Admin, Company Admin & Branch Manager Console
│   │   │   ├── (public)/              # Public website (home, about, our-branches, services-catalog, download, contact, legal)
│   │   │   ├── (staff-portal)/        # Unified permission-gated Staff Portal (/staff) & Admin HR Console (/hr)
│   │   │   └── api/                   # /api/admin/*, /api/staff/*, /api/hr/* & /api/public/*
│   │   ├── components/                # Shared React UI components (brand, navigation, sakuga, shell, theme, ui)
│   │   ├── features/                  # Domain feature modules + portals/ + public-website/ (hooks/use-device-detection.ts)
│   │   ├── lib/                       # api-client, contracts, design-tokens, l10n, sakuga, types
│   │   └── server/                    # audit, auth, config, db/stores, http, payments, releases, services
│   └── tests/                         # Domain-named Vitest unit/integration & Playwright E2E suites
├── android/ | ios/ | macos/ | windows/ | linux/ | web/   # Native Flutter platform targets
├── assets/                            # Mobile images/ and sounds/ (snake_case)
├── docs/                              # Lowercase kebab-case documentation tree
│   ├── api/                           # API & Edge Functions reference
│   ├── architecture/                  # System overview, C4 & role specs
│   ├── audit/                         # Repository, DB, security, integration & dependency audits
│   ├── backend/                       # PostgreSQL, migrations, RLS, storage & workflow specs
│   ├── branding/                      # Brand guidelines & cross-platform dark/light tokens
│   ├── database/                      # 72-table PostgreSQL 17 schema architecture
│   ├── deployment/                    # Android, iOS, production deployment & pre-flight checklist
│   ├── development/                   # Onboarding, coding guidelines & troubleshooting
│   ├── diagrams/                      # 20 verified UTF-8 Mermaid (.mmd) architecture & sequence diagrams
│   ├── features/                      # Functional domain specs
│   ├── integrations/                  # External provider readiness matrix
│   ├── legal/                         # Draft legal & privacy alignment notes (owner confirmation required)
│   ├── maintenance/                   # Naming/folder audits, rename mapping, codebase structure & cleanup reports
│   ├── operations/                    # Super Admin, finance & pg_cron operational runbook
│   ├── organization/                  # Verified org, ownership & repository visibility governance notes
│   ├── project/                       # Status metrics, roadmap & third-party licenses
│   ├── security/                      # Auth, RBAC, Step-Up MFA & RLS architecture
│   ├── storage/                       # Supabase buckets & file_metadata ownership docs
│   ├── testing/                       # E2E verification playbook & test report
│   └── workflows/                     # End-to-end business lifecycle docs
├── lib/                               # Flutter Mobile Client (Clean Feature-First Architecture)
│   ├── app/                           # bootstrap.dart, app.dart, config/, router/, theme/
│   ├── core/                          # constants/ (including database_tables.dart), extensions/, network/, services/, storage/, utils/
│   ├── features/                      # 15 domain feature modules (no empty scaffold dirs)
│   ├── l10n/                          # Localization ARB & generated Dart files
│   └── shared/                        # Design system widgets, Sakuga FX, dialogs, empty/error states
├── supabase/                          # Supabase PostgreSQL 17 Backend
│   ├── functions/                     # 5 Deno Edge Functions (analyze-requirement, create-sslcommerz-session, send-push-notification, sync-firebase-auth, verify-sslcommerz-ipn)
│   ├── migrations/                    # 35 sequential timestamped migrations
│   └── scripts/                       # Maintenance SQL helpers (reset_test_data.sql)
└── test/                              # Domain-named Flutter unit & widget tests (30 files)
```

---

## 2. Enforced Naming Conventions by Ecosystem

| Stack / Directory | Folder Rule | File Rule | Examples |
| :--- | :--- | :--- | :--- |
| **Flutter (`lib/`, `test/`)** | `lowercase_with_underscores` | `lowercase_with_underscores.dart` (`PascalCase` classes) | `worker_profile_remote_datasource.dart`, `checkout_escrow_screen.dart` |
| **Next.js Components** | `lowercase-kebab-case` | `PascalCase.tsx` (`app/` routes keep reserved `page.tsx`, `layout.tsx`, `route.ts`) | `FinanceScreen.tsx`, `CustomerPortalScreen.tsx` |
| **Next.js Server/Lib/Hooks/Tests** | `lowercase-kebab-case` | `lowercase-kebab-case.ts` | `use-device-detection.ts`, `migrations-rls-and-docs.test.ts` |
| **Web Static Assets (`admin-web/public/images/`)** | `lowercase-kebab-case` | `lowercase-kebab-case.png` | `skavia-logo.png`, `google-logo.png` |
| **Mobile Assets (`assets/`)** | `lowercase_with_underscores` | `snake_case.*` | `skavia_logo.png`, `urgent_dispatch.wav` |
| **Documentation (`docs/`)** | Strictly `lowercase-kebab-case` | Reference docs UPPERCASE `.md` (`API_REFERENCE.md`); guides/diagrams `kebab-case` | `docs/security/SECURITY_ARCHITECTURE.md`, `docs/diagrams/user-journey.mmd` |
| **Supabase (`supabase/`)** | `kebab-case` Edge dirs | Timestamped `YYYYMMDDHHMMSS_<desc>.sql` | `supabase/functions/send-push-notification/index.ts` |
