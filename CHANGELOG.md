# Changelog

All notable changes to the **SKAVIA** platform are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Mobile privacy and release readiness
- Use the scoped public marketplace profile projection for anonymous specialist discovery and quick booking.
- Select explicit worker-profile columns for authenticated customer and worker reads.
- Reserve Android build `1.0.15+2015` for these post-`1.0.14` changes so the in-app updater can deliver them as a distinct release.

### Admin Web invitation and branch reliability
- Added explicit `Failed` invitation lifecycle state and `202 Accepted` delivery responses when email transport is unavailable or fails.
- Preserved manual activation links for failed-delivery invitations and added role-specific post-activation login routing.
- Corrected invitation email wording to identify the actual inviter instead of implying that all invitations come from the primary Super Admin.
- Added migration `20261212000006_admin_invitation_lifecycle_hardening.sql` for atomic administrative activation, duplicate-open-email protection, and branch validation.
- Included failed-delivery invitations in duplicate-open-email protection and the security overview; migration `20261212000007_admin_failed_invites_unique_scope.sql` is applied in production.
- Corrected branch-management copy to describe the canonical eight-branch SKAVIA structure.
- Moved anonymous mobile worker discovery to the active-profile view and revoked anonymous reads from the `worker_profiles` base table with migration `20261212000008_worker_profile_public_read_hardening.sql`.
- Corrected stale portal-routing, email-service, and API-reference documentation; refreshed desktop/mobile portal E2E assertions and added Staff login coverage.
- Unified language and theme controls across the four portal entry experiences; improved Staff/HR login and workspace accessibility, responsive layouts, and Bengali localization, including Staff TOTP MFA handling.
- Removed the in-login portal chooser so each role enters through its own dedicated login route.
- Bundled the Bengali font locally to avoid the external-font CSP violation; expanded portal E2E coverage for desktop and mobile.
- Fixed the primary Super Admin workspace-assignment drawer so its protection notice and responsive checkbox form no longer compete for horizontal space.

### Admin Web record retention
- Added reversible archive/restore controls for inactive invitations, resolved support tickets, and pending approval, payout, and refund requests; archive actions retain audit history and ticket messages.
- Kept archived pending finance requests in KPI totals and payout/refund exports; completed payments, receipts, credit notes, and immutable audit records remain untouched.
- Required permission, branch scope, and recent step-up authentication for archive actions; archived invitation links and support conversations cannot be reactivated or replied to without restoration.
- Added migration `20261212000009_reversible_archive_controls.sql` for archive metadata, indexes, and support-ticket requester protections.

### Admin Web authorization hardening
- Scoped payment receipt and credit-note exports to the administrator's authorized payment branches.
- Enforced branch scope atomically when updating contact-inquiry status.
- Required recent Firebase authentication before issuing a step-up window, including during session exchange.
- Required a valid step-up window before passkey enrollment and enforced step-up options even on routes without a separate permission key.

### Verification
- Admin Web: TypeScript, ESLint, Vitest (21 files / 109 tests), Playwright (12 desktop/mobile executions), and Next.js production build (93 routes/pages) passed. Real authentication and MFA were not exercised.
- Reviewed all 59 Admin Web API route files; fixed four concrete branch-scope and recent-authentication issues with regression tests.
- Flutter: static analysis passed and all 232 tests passed.
- Production Supabase: local and remote migration history match through `20261212000009_reversible_archive_controls.sql`.
- Production health, Android distribution, and app-update endpoints returned HTTP 200; health reports `status=ok` and `checks.database=ok`.
- Signed Android `1.0.15+2015` candidate built locally with the production signer; physical-device verification and stable publication remain pending.

### External blockers
- Physical Android upgrade and runtime behavior have not been tested; no phone or emulator was connected.
- iOS is not published and has no configured App Store URL.
- SSLCommerz sandbox/live transactions, callback/refund reconciliation, backup restore, uptime alert delivery, and legal/independent assurance remain unverified.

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
