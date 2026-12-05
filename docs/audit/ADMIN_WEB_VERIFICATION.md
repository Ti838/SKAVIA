# SKAVIA — Admin Web Verification Report

**Application Root:** `D:\SKAVIA\admin-web` (Next.js 15.5.29, TypeScript, Tailwind, Vitest)

## 1. Automated Verification Results (Observed Post-Edit)
- **TypeScript (`npm run typecheck`):** `tsc --noEmit` — **0 errors** (Exit 0)
- **ESLint (`npm run lint`):** `eslint . --max-warnings=0` — **0 errors, 0 warnings** (Exit 0)
- **Automated Test Suite (`npm run test`):** `vitest run` — **17 test files passed, 79 tests passed, 0 failed, 0 skipped** (Exit 0)
  - Includes `migrations-rls-and-docs.test.ts` (`18` contiguous migrations verified + RLS on all tables), `release-distribution-readiness.test.ts`, `production-completeness-parity.test.ts`, `database-security-hardening.test.ts`, `finance-execution.test.ts`, `rbac-abac.test.ts`, `admin-api-security.test.ts`, `surface-invitation-passkey.test.ts`.
- **Production Build (`npm run build`):** `next build` — **Compiled cleanly, 0 lint/type warnings, 66/66 static/SSG pages generated, all dynamic App Router & API routes compiled** (Exit 0; requires network access for `fonts.googleapis.com` and non-sandbox `.next` directory permissions on Windows).

## 2. Phase E Hardening Applied to `admin-web`
1. **Public NID Submission Route (`/api/public/user/nid-verification`):** Updated `sanitizeAttachmentRef` to allow caller-scoped `user-profiles/${callerUid}/...` storage paths alongside legacy `verifications/`/`documents/` and HTTPS refs, matching `SupabaseOperationsDirectoryStore.createVerificationSignedUrl()`.
2. **Phone/Email OTP Auth Bridges (`/api/public/auth/{phone,email}/verify-otp`):**
   - `phone/verify-otp`: Enforces server-side `409` rejection when `existingUser.email` does not end with `@skavia.internal` (preventing email/Google account takeover or collision via phone OTP bridge).
   - `email/verify-otp`: Preserves existing `'verified'`, `'pending'`, and `'submitted'` KYC states on `users.verification_status`.
   - Note: Transitioning off `derivePhoneBridgeCredentials` to single-use Firebase Custom Tokens (`createCustomToken`) remains queued pending `FIREBASE_SERVICE_ACCOUNT_JSON`.
3. **Error Sanitization & Sender Fallback Hygiene:**
   - Removed raw `error.message` exposure on HTTP 500 in `withAdminRoute` (`guard.ts`) and HTTP 401 in `GET /api/public/portal`.
   - Replaced personal Gmail fallback (`timonbiswas33@gmail.com`) in `env.ts` (`smtpFrom`) and `email.ts` (`RESEND_FROM`) with non-personal `noreply@skavia-bd.vercel.app`, and `security@skavia.com` in `admin-web/.env.example` with `security@skavia.example`.
4. **Public Website Truthfulness & Zero-Fake Cleanup:**
   - Removed `"SKAVIA Technologies"` in `PublicFooter.tsx` & `layout.tsx`, removed `"Google Maps street tiles"` and runtime `new Date().toISOString()` fallback on `INITIAL_DISTRIBUTION.publishedAt` in `public-site-data.ts`, replaced `"atomic bank escrow"` and `"guaranteed weekly bank or MFS settlements"` / `"100% On Time"` with accurate SSLCommerz + Job OTP completion + manual Finance Maker-Checker settlement descriptions across `PublicFooter.tsx`, `AboutScreen.tsx`, `HowItWorksScreen.tsx`, `FaqScreen.tsx`, `ExperienceScreen.tsx`, `SpecialistsScreen.tsx`, `DownloadHubScreen.tsx`, `ServicesCatalogScreen.tsx`, `CinematicStoryModal.tsx`, `PublicWorkflowSections.tsx`, `callback/route.ts`, and `(public)/{experience,faq,how-it-works}/page.tsx`.

## 3. Not Live-Verified (Blocked / Gated)
- Live Playwright/Chromium browser UI test against deployed Vercel `https://skavia-bd.vercel.app` (requires live server run + authenticated credentials).
- Live SMTP / Resend / BD SMS gateway delivery (requires live provider credentials).
