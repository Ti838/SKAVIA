# SKAVIA — Project Reverse Engineering (Phase 0)

**Audit Date:** 2026-12-23  
**Repository:** `d:\SKAVIA` (branch `main`, HEAD `ee2d16a`, version `1.0.1+2`)

## 1. Repository Structure & Surfaces
- **Flutter Client (`lib/`, `test/`):** Multi-role mobile/desktop application (`1.0.1+2`, Flutter 3.47.2, Dart 3.13.2). Supports Customer, Worker, Business, and Team Leader roles; admin mobile routes fail closed via `ProtectedAdminRoute` (`enforceWebOnlyAdminLock = true`).
- **Next.js Web Platform (`admin-web/`):** Next.js 15.2.3 App Router (`react` 19, Tailwind CSS 4) hosting:
  - **Public Website (`src/app/(public)/`):** Discovery, branches, services catalog, download hub, legal/contact/FAQ.
  - **4 Isolated Admin Portals (`src/app/(auth)/`, `src/app/(portal)/`, `src/app/(staff-portal)/`):** Super Admin, Company Admin, Branch Manager, and Internal Staff/HR.
- **Supabase Backend (`supabase/`):** PostgreSQL 17 with 40 sequential migrations (`20261204000001` through `20261223000001`), 5 Deno Edge Functions (`analyze-requirement`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`, `send-push-notification`, `sync-firebase-auth`), and `seed.sql`.
- **CI/CD & Distribution (`.github/workflows/`, `.vercel/`):** 6 GitHub Actions workflows (`ci.yml`, `build-android-release.yml`, `release-ios.yml`, `release-linux.yml`, `release-macos.yml`, `release-windows.yml`) and Vercel project `admin-web` (`prj_0L7zwDASVxNgo7QG68fnOmdcajKP`, domain `skavia-bd.vercel.app`).

## 2. Baseline Verification Evidence
- `admin-web`: `tsc --noEmit` (0 errors), `eslint . --max-warnings=0` (0 warnings), `vitest run` (26 files / 127 tests passed).
- `flutter`: `flutter analyze --no-pub lib test` (0 issues), `flutter test --no-pub` (251 tests passed).
- Vercel Production (`dpl_2QYngVJv6NcJogcQBER6aHjST5Ru`): `READY`, 0 runtime errors in last 7 days (`get_runtime_errors`).

## 3. Confirmed Findings & Gaps
| ID | Area | Finding | Severity |
|---|---|---|---|
| F-01 | Public Website | Only 2 of 8 branches (`HOME`, `TECH`) have dedicated branch landing pages; `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT` link to generic `/services-catalog` or `/business`. `CORP`->`BIZ` legacy alias missing. | High |
| F-02 | Public Website | Missing dedicated public pages required by governance: `/pricing`, `/refund-policy`, `/community-guidelines`, and `/become-a-worker` / `/trust-safety` / `/help` aliases. | High |
| F-03 | SEO & Sitemap | `sitemap.ts` omits the 6 missing branch landing pages and new policy/pricing routes; `HeroSection` branch pills all link to `/services-catalog` instead of `/branches/[code]`. | Medium |
| F-04 | Performance / Observability | Vercel `webAnalytics` is disabled (`enabledAt: null`), `functionDefaultRegions` is `iad1` (US East), and `@vercel/otel` tracing is not yet wired. `CinematicAtmosphereCanvas` runs client-side animation on home hero. | Medium |
| F-05 | External Credentials (Blocked) | Live SSLCommerz (`SSLCOMMERZ_IS_SANDBOX=true`), BD SMS carrier (`SMS_PROVIDER`), Apple signing certs, Play Store package ID (`com.example.skavia`), and 4 Firebase test users require owner action. | External |
