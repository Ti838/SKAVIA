# Official Technical Documentation Benchmark Review

## 1. Next.js 15 App Router & Vercel Security (`admin-web/`)
- **Reviewed Guidance:** Next.js Security Headers, RSC bundle reduction, `next/image` AVIF/WebP optimization, `next/font` zero-CLS typography, and explicit Server/API authentication checks.
- **SKAVIA Application:**
  - `admin-web/next.config.ts`: Enforces CSP, HSTS, `X-Frame-Options: DENY`, `nosniff`, `Permissions-Policy`, AVIF/WebP image pipelines, and `optimizePackageImports: ['lucide-react']`.
  - `admin-web/src/app/layout.tsx`: Uses self-hosted `next/font/local` (`Plus Jakarta Sans`, `Inter`, `Noto Sans Bengali`) ensuring zero third-party font CLS.
  - `admin-web/src/server/http/guard.ts`: Enforces `withAdminRoute()` authentication, surface role matching, permission verification, branch scoping, and Step-Up MFA server-side on every privileged endpoint.

## 2. Supabase PostgreSQL 17, RLS & Edge Functions (`supabase/`)
- **Reviewed Guidance:** Enable RLS on every exposed table, index RLS filter columns, avoid `service_role` leakage, and verify JWT claims cleanly inside Deno Edge Functions.
- **SKAVIA Application:**
  - 100% of public tables (`80+`) enforce RLS (verified by automated migration tests).
  - Security-definer RPCs pin `SET search_path = pg_catalog, public` and passed `supabase db lint --remote` with zero errors or warnings after migration `20261214000001`.
  - All 5 Edge Functions (`analyze-requirement`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`, `send-push-notification`, `sync-firebase-auth`) run strict caller JWT or IPN signature verification server-side.

## 3. Flutter 3.47 Multi-Platform & Apple Distribution (`lib/`, `android/`, `windows/`, `linux/`, `ios/`, `macos/`)
- **Reviewed Guidance:** Material 3 (`useMaterial3: true`), adaptive breakpoints for mobile/tablet/desktop (`MediaQuery` / `NavigationRail`), signed Android APK/AAB releases, Windows/Linux desktop bundles, and Apple Developer ID code signing + `notarytool` notarization for macOS/iOS.
- **SKAVIA Application:**
  - Signed universal Android APK + Play `.aab` (`1.0.16+2016`), Windows x64 ZIP, and Linux x64 TAR.GZ builds are live on GitHub Release `v1.0.16`.
  - Apple `ios/` and `macos/` configurations (`Info.plist`, Sandbox entitlements, iPad orientations, `release-ios.yml`, `release-macos.yml`) are prepared and gated transparently on Apple Developer signing secrets.
