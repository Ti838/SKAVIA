# SKAVIA — Security & Performance Final Report

**Audit Date:** 2026-12-23  
**Scope:** Web (`admin-web`), Mobile (`lib/`), Supabase PostgreSQL (`mfsrvtvgjrwrwapkmlxg`), Vercel (`prj_0L7zwDASVxNgo7QG68fnOmdcajKP`)

## 1. Security Posture (Verified)
- **Web Headers (`admin-web/next.config.ts`):** `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Strict-Transport-Security`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`, `CSP` configured.
- **4-Surface Portal Isolation:** Public website (`/`), Super Admin (`/super-admin-login`), Company Admin (`/company-admin-login`), Branch Manager (`/branch-manager-login`), and Staff/HR (`/staff-login`) are separated; unauthenticated `/dashboard`, `/super-admin`, `/company-admin`, `/branch-manager`, and `/hr` redirect to login without exposing portal chrome.
- **Admin Authentication:** HTTP-only signed `ADMIN_SESSION_COOKIE`, WebAuthn Passkeys (`@simplewebauthn/server`), Step-Up MFA, single-use expiring admin/staff invitations, and Maker-Checker dual control (`Maker != Checker`) for payouts and refunds.
- **Database & RLS (`mfsrvtvgjrwrwapkmlxg`):** `supabase db lint --remote` returned `0` schema errors; 40/40 migrations synced; RLS enforced across public tables; `SECURITY DEFINER` RPCs pin `search_path`.
- **Flutter Mobile Security:** Firebase Auth restores durable session before Supabase init (`lib/app/bootstrap.dart`); admin mobile routes fail closed via `ProtectedAdminRoute` (`enforceWebOnlyAdminLock = true`).

## 2. Performance & Infrastructure Findings
- **Next.js Bundle & Caching:** `next build` compiled 105/105 routes (`First Load JS shared by all: 103 kB`); `optimizePackageImports: ['lucide-react']` and `avif`/`webp` image formats enabled; public pages use `revalidate = 30` + `unstable_cache`; `CinematicAtmosphereCanvas` respects `prefers-reduced-motion` and pauses offscreen via `IntersectionObserver`.
- **Database Query Optimization:** `get_admin_dashboard_metrics` single-round-trip RPC and composite indexes (`idx_payments_status_branch`, `idx_service_requests_branch_status`, `idx_maker_checker_approvals_status_branch`, `idx_verifications_status_created`) verified in migration `20261223000001`.
- **Vercel Configuration (`prj_0L7zwDASVxNgo7QG68fnOmdcajKP`):**
  - `fluid`: `true` (active).
  - `functionDefaultRegions`: `["iad1"]` (US East). **Recommendation:** Update to `["sin1"]` (Singapore) or `["bom1"]` (Mumbai) to minimize RTT to Bangladesh users and APAC Supabase PostgreSQL.
  - `webAnalytics`: `enabledAt: null`. **Recommendation:** Enable Vercel Web Analytics for real-user Core Web Vitals (LCP, INP, CLS, TTFB) and add `@vercel/otel` in `admin-web/src/instrumentation.ts` for Vercel Tracing spans.
  - **Runtime Errors:** `get_runtime_errors` (last 7 days) = `0` errors.
