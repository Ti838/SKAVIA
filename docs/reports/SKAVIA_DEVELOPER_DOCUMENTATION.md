# SKAVIA V1.0.0 — Developer Documentation & Onboarding Manual

**Target Engineers:** Mobile (Flutter/Dart), Web/BFF (Next.js/TypeScript), Database (PostgreSQL/Supabase)

---

## 1. Verified Prerequisites

| Tool | Verified Version / Requirement | Notes |
|---|---|---|
| **Flutter SDK / Dart** | `3.47.2` / `3.13.2` | Required for `lib/`, `test/`, APK/AAB builds |
| **Node.js & npm** | Node `22.x` (`admin-web`) | Single package manager (`package-lock.json`) |
| **Java JDK** | OpenJDK `17` (Temurin) | Required by Android Gradle / `jarsigner` |
| **GitHub CLI & Vercel CLI** | Authenticated `gh`, `vercel` | Release automation & deployment checks |
| **Supabase CLI** | `npx supabase` | Migration status & Edge Function deploys |

---

## 2. Environment Separation Rules (Zero Client Secret Exposure)

- **Flutter Client (`.env.example` / `.env.local`):** Contains strictly public client parameters (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SKAVIA_WEB_ORIGIN`, Firebase client options). Must **never** declare `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_STORE_ID`, or `SUPABASE_SERVICE_ROLE_KEY`.
- **Admin Web Server (`admin-web/.env.example`):** Holds server-only credentials (`SUPABASE_SERVICE_ROLE_KEY`, `ADMIN_SESSION_SECRET` >= 32 chars, `PRIMARY_SUPER_ADMIN_UID`, `SSLCOMMERZ_*`, `SMTP_*` / `BREVO_API_KEY` / `RESEND_API_KEY`, `SMS_PROVIDER`). Automated tests fail builds if secrets leak into client templates.

---

## 3. Repository Structure & Module Conventions

```text
SKAVIA/
├── .github/workflows/    # 5 CI & multi-platform release workflows
├── admin-web/            # Next.js 15 App Router (Public Site + 4 Admin Portals)
│   ├── src/app/          # (public), (auth), (portal), (staff-portal), api/
│   ├── src/features/     # Modular UI screens per domain
│   ├── src/server/       # Auth, RBAC, DB stores/, finance, releases, email, sms
│   └── tests/            # Vitest unit/integration & Playwright E2E tests
├── database/             # Clean-state scripts, backup exporter, catalog & schema types
├── docs/                 # Master Index, 8 PDFs/Reports, Backend Docs, 21 Diagrams
├── lib/                  # Flutter Clean Architecture (app/, core/, shared/, features/)
├── scripts/              # deploy-release.ps1, start-admin-web.cmd, check-release-consistency.mjs
├── supabase/             # 36 ordered SQL migrations, seed.sql, 5 Deno Edge Functions
└── test/                 # 31 Flutter unit & widget test files
```

---

## 4. Verified Local Verification Commands

### Release Consistency Check
```powershell
node scripts/check-release-consistency.mjs
```

### Admin Web (`admin-web/`)
```powershell
cd admin-web
npm ci
npm run typecheck
npm run lint
npm test
npm run build
```

### Flutter Mobile (`d:\SKAVIA`)
```powershell
flutter pub get --suppress-analytics
flutter analyze --no-pub lib test
flutter test --no-pub
```

### Android Local Release Check
```powershell
.\scripts\deploy-release.ps1
```

---

## 5. Architecture Rules & Common Pitfalls

1. **Preserve 3-Product Boundaries:** Never add end-user customer or worker dashboards to `admin-web/(public)`. Operational customer/worker/business/org workflows belong exclusively in Flutter (`lib/`).
2. **Never Bypass `withAdminRoute`:** Every `/api/admin/*` route must invoke `withAdminRoute()` with explicit `permission`, `requireStepUp`, and `primarySuperAdminOnly` flags where applicable.
3. **Database Changes Only via Sequential Migrations:** Add additive timestamped `.sql` files in `supabase/migrations/`; never create competing schema scripts. Every new table must execute `ALTER TABLE ... ENABLE ROW LEVEL SECURITY;`.
4. **No Mock Data in Production Paths:** Empty dashboards render honest empty states (`StatePanels`, empty Flutter widgets), never fabricated transactions or synthetic workers.
