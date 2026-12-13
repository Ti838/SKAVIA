# Changelog

All notable changes to the **SKAVIA** platform are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

## [1.0.0] - 2026-12-13

### Cleanup, modular architecture & build optimization
- Enforced strict three-product separation across the SKAVIA ecosystem:
  - **Public Website (`admin-web`)**: Removed retired web user-portal routes (`/portal-login`, `/customer`, `/customer-portal`, `/worker`, `/worker-console`, `/business-portal`, `/team-leader`) and unused `/api/public/portal` and `/api/public/team-leader` endpoints; middleware redirects retired URLs cleanly to `/download` without forwarding query parameters. Added the public `/our-branches` directory linked in navigation, footer, and `sitemap.xml`.
  - **Admin Web (`admin-web`)**: Consolidated into four independent portals (`/super-admin`, `/company-admin`, `/branch-manager`, and unified `/staff`). `/staff-login` routes exclusively to `/staff`, displaying the staff member's category, work area, granted permissions, shift schedules, and permission-gated HR & Recruitment workspace tab without separate department portals. Removed `/system-admin` (redirected to `/security`).
  - **Flutter Mobile (`lib/`)**: Remains the complete user-facing platform (`1.0.16+2016`, `applicationId = com.example.skavia`). Updated feed post sharing link from retired `/worker-console` to `/download`.
- Organized repository into clean domain-modular boundaries:
  - Moved operational scripts into `scripts/` (`start-admin-web.cmd`, `deploy-release.ps1`) and moved `REFERENCE_ANALYSIS.md` into `docs/branding/`.
  - Grouped `admin-web/src/features/public-website/` cleanly into `data/`, `components/`, `screens/`, and `hooks/` (removed dead `LegalDocumentScreen.tsx`, extracted `CareersScreen.tsx` out of App Router).
  - Decomposed `FinanceScreen.tsx` into modular UI components under `admin-web/src/features/finance/components/` (`MakerRequestForm`, `ApprovalQueuePanel`, `PayoutRefundQueues`, `FinanceAuditRecordsSection`).
  - Extracted database record interfaces into `admin-web/src/server/db/records.ts` from `repository.ts`.
  - Removed 95.4 MB of obsolete static `1.0.6+7` APKs and `staged-release.json` from `admin-web/public/downloads/`, stale logs, `test-results/`, orphaned hook `use-active-portal-refresh.ts`, and root `tsconfig.json`.
- Updated `admin-web/next.config.ts` (`images.formats: ['image/avif', 'image/webp']`, `experimental.optimizePackageImports: ['lucide-react']`) and ran non-breaking `npm audit fix` (resolved `websocket-driver` advisory).
- Added `SKAVIA_SUPPORT_EMAIL=` to `admin-web/.env.example`, added `docs/architecture/PROJECT_ARCHITECTURE.md`, synchronized `README.md`, `docs/README.md`, `docs/maintenance/CODEBASE_STRUCTURE.md`, and `docs/api/API_REFERENCE.md`, and enriched JSDoc/Dartdoc comments on security, RBAC, and AI client modules.

### Mobile privacy, admin reliability & authorization hardening
- Scoped public marketplace worker discovery to active views, restricted base-table reads, and added atomic admin invitation lifecycle & reversible archive controls across migrations `20261212000006`–`20261212000009`.
- Scoped payment/credit-note exports and contact-inquiry updates to authorized branches; required recent Firebase auth for step-up windows and passkey enrollment.

### Verification
- **Admin Web**: `npm run typecheck`, `npm run lint` (`--max-warnings=0`), `npm test` (Vitest: 21 files / 110 tests passed), `npm run build` (Next.js 15.5.29: 86 routes/pages, 103 kB shared First Load JS, 35 kB middleware), and `npm run test:e2e` (Playwright: 12/12 desktop & mobile tests passed). Real MFA and interactive admin login sessions were not exercised in headless E2E.
- **Flutter**: `flutter analyze --no-pub lib test` passed with 0 issues; `flutter test --no-pub` passed 232/232 tests; `.\scripts\deploy-release.ps1` built signed release APK `1.0.16+2016` (`48.62 MB`, SHA-256 `b58e253fe0f0e68dc53c617d3ee081e171efb52778c5ee94ec503cffcbac68e4`).
- **Supabase & Security**: All 35 local/remote migrations aligned (`20261204000001`–`20261212000009`); 5 Edge Functions active; `gitleaks` found 0 leaked secrets; `osv-scanner` found 0 advisories in `pubspec.lock`.

### External blockers
- Physical Android device install/upgrade testing (no phone/emulator attached).
- iOS App Store publication (`NEXT_PUBLIC_IOS_APP_STORE_URL` unset).
- Live SSLCommerz transactions/reconciliation and SMS provider keys (`SMS_PROVIDER` unconfigured on Vercel).

## [1.0.14] - 2026-12-12

### Security and reliability
- Restrict mobile `users` table reads to public display columns and provide a caller-bound private-profile RPC.
- Return booking contact phone numbers only for accepted or in-progress requests when the other participant has opted in.
- Scope SECURITY DEFINER membership and profile RPCs to the authenticated user or an authorized administrator.
- Pin security function search paths and remove API-role access from the DDL-only RLS helper.

### Performance
- Cache public release lookups and render frequently visited public pages with 30-second ISR.
- Invalidate release metadata caches after publish, suspend, rollback, or archive actions.

### Release status
- Signed Android build `1.0.14+2014` is published at [GitHub Releases](https://github.com/Ti838/SKAVIA/releases/tag/v1.0.14) and remains the current stable production version. Signed candidate `1.0.15+2015` is prepared locally; physical-device checks and production registry publication are still pending.
- Database migration `20261212000005` was applied to production after `1.0.14+2014` was verified current, stable, and mandatory; post-migration table, column, RLS, and RPC permission checks passed.

## [1.0.10] - 2026-12-11

### Fixed
- Restore the persisted Firebase account before routing on cold launch, and synchronize Firebase authorization claims before the first Supabase RLS feed request.
- Stop treating missing Supabase configuration as an empty Feed; show an actionable sign-in/connection error instead.
- Use OpenStreetMap tiles when no registered CARTO basemap key is configured, with visible attribution and an app-identifying User-Agent.
- Describe worker map pins and distances as approximate service-area information, and remove unsupported nationwide, online-presence, OTP-security, and escrow guarantees from onboarding.
- Align app version fallbacks and release metadata with Android build `1.0.10+2010`.

## [1.0.11] - 2026-12-11

### Changed
- Replace the public OSM raster fallback with OpenFreeMap vector tiles, persistent disk caching, and native light/dark styles without an API key.
- Display map attribution from the loaded style and OpenStreetMap data sources.
- Align release metadata with Android build `1.0.11+2011`.

## [1.0.12] - 2026-12-11

### Fixed
- Migrate the landing-page map preview to the same cached OpenFreeMap vector renderer as the full map.
- Add visible source attribution and an inline retry action to the map preview.
- Align release metadata with Android build `1.0.12+2012`.

## [1.2.0] - 2026-12-04

### Added
- **Migration 17 & Complete Backend Hardening:** Added `public.requirement_analyses`, `public.file_metadata`, `worker_profiles` payout destination columns, strict `reviews` uniqueness and `reputations.completed_jobs` trigger synchronization, chat participant validation (`can_users_converse`), message immutability & recipient read-receipt protection (`fn_protect_message_immutable_fields`), and hourly `pg_cron` challenge cleanup (`skavia_purge_expired_challenges_hourly`).
- **Push Notification Pipeline:** Added `send-push-notification` Edge Function (`supabase/functions/send-push-notification/index.ts`), integrated `firebase_messaging` (`^15.1.3`) and `FcmPushService` (`fcm_tokens` upsert + foreground/background message handling).
- **Skill-Based AI Matching:** Persisted `requirement_skills` and `requirement_analyses` from `PostRequirementScreen` / `CustomerRemoteDataSource`, fetched live `worker_skills`, and scored real skill overlap in `MatchingScoringEngine`.
- **20 Verified Mermaid Diagrams & Complete Engineering Documentation:** Added full organization/legal drafts (`docs/organization/*`, `docs/legal/*`), branding/schema/API/security/storage/workflow/operations docs, and 20 `.mmd` diagrams (`docs/diagrams/`).

### Changed
- **Admin Web Security & Portal Boundaries:** Tightened `assertAuthorized` to block `targetBranchId: null` on Branch Manager mutations, enforced branch scoping in `/api/admin/services`, `/api/admin/finance/approvals`, `/api/admin/finance/payouts/[id]/settle`, and `runReconciliation()`, moved end-user portals out of AdminShell into `(user-portal)`, and flagged manual payout mode as `AUTO_PAYOUT_UNCONFIGURED`.
- **Flutter Real Backend Sync & Error Propagation:** Fixed `ChatRemoteDataSource` silent catches, resolved `worker_profiles.user_id` on `WorkerProfileDetailScreen`, reverted optimistic failures cleanly in `ProjectDashboardScreen`, wired `ProjectShowcaseScreen` task progress, populated `TeamDiscoveryScreen` filters dynamically from Supabase `skills`, logged uploads into `file_metadata`, and renamed `SimulatedCheckoutScreen` to `CheckoutEscrowScreen`.
- **Brand, Domain & Claim Normalization:** Harmonized `85% specialist / 15% fee` splits across all web & mobile copy, replaced unowned `.com` defaults with env-driven hosts, removed unverified helpline/address/certificate claims, aligned `AndroidManifest.xml`, `Info.plist`, `web/manifest.json`, and Flutter/Next dark surface tokens.

### Removed
- Executed audited Stage B cleanup: removed stale `supabase/schema/`, duplicate docs, unused mock/audio files, unused `LanguageSwitcher.tsx`, `app_role_mode.dart`, 42 verified unused `.dart` files, and build caches (`docs/maintenance/REMOVED_FILES.md`).

---

## [1.1.0] - 2026-11-20

### Added
- **Complete Bilingual (English & Bengali) Public Ecosystem (`admin-web`):**
  - Full localization across all 8 internal specialization branches (Home, Agriculture, Technical, Logistics, Digital, Business, Construction, Events).
  - Bilingual 3-phase workflow tabs (Understand, Assemble, Deliver) and 6-stage end-to-end service lifecycle.
  - Bilingual worker onboarding roadmap and mobile application feature breakdown.
  - Fully translated Frequently Asked Questions (FAQ) accordion and corporate support desk contact information.
  - Localized legal documentation (`/privacy` and `/terms`) with dual-script English and Bengali policy terms.
- **Executive Authentication Gateway (`LoginScreen.tsx`):**
  - High-aesthetic branded interface with ambient mesh lighting, responsive surface toggle between Company Admin and Super Admin.
  - 1-click FIDO2 WebAuthn biometric / hardware passkey authentication with instant fallback to Google Workspace SSO and email/password.
  - Multi-Factor Authentication (TOTP MFA) challenge modal and emergency single-use recovery code workflow.
  - In-header theme toggle and seamless language switcher.
- **Enhanced Security Portals (`AccessDeniedScreen.tsx` & `ActivateInvitationScreen.tsx`):**
  - Refined 403 fail-closed RBAC boundary alert card with dual-language navigation cues.
  - Streamlined administrative invitation onboarding and credential verification workflow.

### Changed
- **Unified Theme Persistence:**
  - Synchronized administrative `TopBar` theme preferences with public `skavia-theme` storage, ensuring seamless dark/light/system mode continuity across public pages and admin console.
- **Public Site Data Refactoring:**
  - Converted static English data structures in `public-site-data.ts` into parameterized localized getters (`getSpecializationBranches`, `getWorkflowTabs`, `getLifecycleSteps`, `getWorkerOnboardingSteps`, `getMobileFeatures`, `getFaqItems`).

---

## [1.0.0] - 2026-11-20

### Added
- **Device Detection & Compatibility Intelligence:**
  - Real-time client-side device, OS, browser, CPU concurrency, screen resolution, DPR, and network telemetry on download portal (`admin-web`).
  - Automatic architecture recommendation: highlights ARM64 (`arm64-v8a`) for modern 5G/4G devices and ARMv7 (`armeabi-v7a`) for legacy 32-bit devices with "★ Recommended for your device" badge.
  - Dedicated iOS guidance card with one-click redirect to responsive Web Portal (PWA).
  - Desktop transfer guidance and QR compatibility mode.
- **On-Device Flutter Diagnostics Engine (`lib/features/diagnostics/`):**
  - Full feature-first mobile diagnostics dashboard (`device_diagnostics_screen.dart`).
  - Safe hardware telemetry: manufacturer, model, OS release, SDK int, supported ABIs without persistent hardware identifiers (zero IMEI, zero serials).
  - Operational permissions health audit: Camera, Location (GPS service check without logging coordinates), and Notifications.
  - Microphone status explicitly tagged as `notApplicable` ("Feature not used by SKAVIA") to prevent invalid permission requests.
  - Round-trip edge ping latency probe classifying connections into 5G/Ultra-Fast, 4G LTE/High-Speed, or Standard.
  - Startup benchmark stopwatch and UI frame raster smoothness monitoring.
  - Privacy-preserving redacted JSON report export with explicit user consent dialog.
- **In-App Release & Update System:**
  - Native Android installer handoff via `MethodChannel` (`skavia/app_installer`) using `androidx.core.content.FileProvider`.
  - Cryptographic SHA-256 binary integrity verification prior to installation.
  - Flexible update triggers: startup check, foreground resume throttling, and manual checking in Settings.
  - Non-blocking optional update banner/dialog and blocking mandatory update screen.

### Changed
- **Comprehensive Clean Architecture Refactoring:**
  - Completely decomposed monolithic Dart files across `features/authentication`, `features/customer`, `features/worker`, `features/billing`, `features/team_project`, `features/profile`, and `shared/widgets/`.
  - Reduced oversized 1,200+ line files into modular, single-responsibility files (100–250 lines for pages, 30–150 lines for widgets).
  - Replaced hardcoded dummy mock data with typed domain repositories and real state services.
  - Centralized theme architecture into decoupled `AppThemeLight` and `AppThemeDark` modules.
- **Vercel Build Stabilization (`admin-web`):**
  - Replaced failing `next/font/google` loader for `Noto_Sans_Bengali` with robust Google Fonts `@import` stylesheet, resolving deployment crash.
  - Excluded `.vercel/**` from ESLint checks.

### Fixed
- Fixed layout overflows (`RenderFlex`) on small 320dp screens across all authentication, worker profile, team discovery, and diagnostic screens with 1.5x and 2.0x text scaling.
- Fixed deprecated color opacity methods (`withOpacity`) in favor of modern Flutter `withValues(alpha: ...)`.
- Fixed multiple undefined getter warnings on `AppColors` and unconstrained flex children.

### Security
- Enforced strict zero-trust boundary: all client inputs validated through PostgreSQL Row-Level Security (RLS) policies and Edge Functions.
- Eliminated persistent device identifier collection (no IMEI, no MAC address, no Android serial query).
- Sealed admin console access via WebAuthn/Passkey registration, session encryption, and role-based access control.
