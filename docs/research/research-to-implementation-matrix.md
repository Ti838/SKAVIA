# Research-to-Implementation & Verification Matrix

| Research Finding | Target Layer | Concrete SKAVIA Implementation | Verification Proof |
|---|---|---|---|
| **IPN + Order Validation Cross-Check (SSLCommerz)** | Edge Function + SQL RPC | `supabase/functions/verify-sslcommerz-ipn/index.ts` + `complete_payment_transaction` | `finance-execution.test.ts`, `db lint` clean (0 errors) |
| **Zero Secret Exposure on Mobile Client** | Env & Build Consistency | Server keys strictly on Vercel & Supabase Edge Functions; `.env.example` checked | `check-release-consistency.mjs`, `gitleaks` |
| **Strict 3-Product & 4-Portal Surface Isolation** | Web Middleware + Server Guards | `portal-guard.ts`, `withAdminRoute`, retired user web routes redirected to `/download` | `admin-api-security.test.ts`, `surface-invitation-passkey.test.ts` |
| **Multi-Platform Device/Arch Recommendation UX** | Public Web Hooks & Release Engine | `use-device-detection.ts`, `DeviceCompatibilityCard.tsx`, `release-validator.ts` | `device-detection.test.ts`, `app-releases.test.ts` |
| **RLS Coverage Across Every Exposed Table** | PostgreSQL 17 Schema | All `80+` tables under `supabase/migrations/` have `ENABLE ROW LEVEL SECURITY` | `migrations-rls-and-docs.test.ts` |
| **Self-Hosted Zero-CLS Typography & Security Headers** | Next.js Config & Layout | `layout.tsx` (`next/font/local`) + `next.config.ts` (CSP, HSTS, XFO, AVIF/WebP) | Live Playwright Chromium console/layout/image check |
| **Offline-Capable Field Workflow** | Flutter Core | `offline_sync_queue_manager.dart`, `SkaviaAiFallbackEngine`, cached OpenFreeMap | `flutter analyze` + `flutter test` |
