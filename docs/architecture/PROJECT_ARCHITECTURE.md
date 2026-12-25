# SKAVIA — Complete Project & Module Architecture

## 1. System Overview & Product Separation

SKAVIA is structured into three strictly bounded deliverables connected by a shared PostgreSQL 17 (Supabase) and Firebase infrastructure:

1. **Public Website (`admin-web/src/app/(public)` + `src/features/public-website/`)**
   - Company overview, branches (`/our-branches`, `/branches/home`, `/branches/technical`), public service catalog (`/services-catalog`), walkthrough (`/how-it-works`), mobile app distribution (`/download`), careers (`/careers`), contact (`/contact`), and versioned legal policies (`/privacy`, `/terms`).
   - Strictly excludes user accounts, bookings, chat, wallets, or admin consoles.
2. **Flutter Mobile Application (`lib/`)**
   - Complete operational client (`1.0.0+1`, `applicationId = com.example.skavia`) serving Individual Customers, Individual Workers, Business Clients, Organizations, and Project Team Leaders.
3. **Admin Web Application (`admin-web/`)**
   - Internal company operations separated into four independent portals:
     - **Super Admin** (`/super-admin-login` → `/super-admin`)
     - **Company Admin** (`/company-admin-login` → `/company-admin`)
     - **Branch Manager** (`/branch-manager-login` → `/branch-manager`, branch-scoped)
     - **Unified Staff Portal** (`/staff-login` → `/staff`, permission-gated by staff category and RBAC permissions; admins access HR oversight at `/hr`)

---

## 2. Flutter Mobile Application (`lib/`)

Uses Feature-First Clean Architecture (`data/`, `domain/`, `presentation/`):

| Layer / Module | Purpose & Responsibilities |
|---|---|
| `lib/app/` | `bootstrap.dart`, `app.dart`, GoRouter & route guards (`router/`), Material 3 tokens (`theme/`), environment config (`config/app_config.dart`). |
| `lib/core/` | Table names (`constants/`), offline sync queue & connectivity (`network/`), push notifications, localization, app lock, AI fallback & live client (`services/`), encrypted & local storage (`storage/`), PDF invoices, validators & OTP helpers (`utils/`). |
| `lib/shared/` | Cross-feature UI primitives (`widgets/`), Sakuga motion system (`motion/`), dialogs (`dialogs/`), empty/error/shimmer states (`empty_states/`, `error_states/`, `loaders/`), role enums (`enums/`). |
| `features/authentication/` | Firebase Phone/Email/Google sign-in, OTP verification, role onboarding, session exchange. |
| `features/customer/` | Customer/Business dashboards, service discovery, post requirement wizard, quick booking, matching & live job feed. |
| `features/worker/` | Worker dashboard, skills/rate/zone profile edit, incoming requests, active job OTP execution, earnings & withdrawals. |
| `features/team_project/` | Enterprise/Organization B2B projects, milestone tracking, task board, team discovery & roster management. |
| `features/matching/` | Client-side overlap & availability scoring engine (`MatchingScoringEngine`) paired with persisted DB skill matches. |
| `features/billing/` | Checkout escrow summary, SSLCommerz gateway WebView handoff, invoice rendering & transaction history. |
| `features/chat/` | Real-time Supabase service/project conversations, message history & attachment triggers. |
| `features/reviews/` | Service ratings, specialist reputation views & customer/worker complaints. |
| `features/notifications/` | In-app notification center synchronized with FCM pushes. |
| `features/profile/` | Account management, saved addresses, NID KYC submission, privacy/security settings, Help/FAQ & About SKAVIA. |
| `features/ai_assistant/` | Structured requirement intake & smart assistance backed by `SkaviaAiService` (`analyze-requirement` Edge Function + safe fallback). |
| `features/app_update/` | OTA release check against `/api/public/app-update`, SHA-256 verification & native Android APK install bridge. |
| `features/diagnostics/` | Consent-based hardware/network diagnostics & permission telemetry. |
| `features/legal/` | Versioned legal policy acceptance history & sheet. |
| `features/navigation/` | Main responsive scaffold, bottom navigation & role switcher (`AppRoleMode`). |
| `features/admin/` | Fail-closed web-only lock routes redirecting mobile admin attempts back to user flows. |

---

## 3. Admin Web & Public Website (`admin-web/src/`)

### App Router (`src/app/`)
- `(public)/`: Thin Next.js page entrypoints delegating to `features/public-website/screens/*`.
- `(auth)/`: Portal-specific login pages (`/super-admin-login`, `/company-admin-login`, `/branch-manager-login`, `/staff-login`), invitation activation (`/activate`, `/staff-activate`), and `/access-denied`.
- `(portal)/`: Protected admin pages wrapped in shared `AdminShell` (`super-admin`, `company-admin`, `branch-manager`, `dashboard`, `admins`, `branches`, `services`, `bookings`, `teams`, `customers`, `workers`, `verifications`, `disputes`, `finance`, `support`, `releases`, `reports`, `security`, `settings`, `legal-policies`, `notifications`).
- `(staff-portal)/`: Unified permission-gated `/staff` workspace and `/hr` admin HR oversight view.
- `api/`: Grouped into `/api/admin/*`, `/api/staff/*`, `/api/hr/*`, `/api/public/*`, and `/api/health`.

### Modular Feature Domains (`src/features/`)
- `public-website/`:
  - `data/`: `public-site-data.ts`, `services-catalog-data.ts`
  - `components/`: `PublicPageShell.tsx`, `PublicThemeProvider.tsx`, `HeroAtmosphere.tsx`, `CinematicAtmosphereCanvas.tsx`, `CinematicStoryModal.tsx`, `PublicEcosystemSections.tsx`, `PublicWorkflowSections.tsx`, `SmartphoneDeviceMockup.tsx`, `DeviceCompatibilityCard.tsx`, `DownloadQrCode.tsx`
  - `screens/`: Page-level screens (`PublicWebsiteScreen.tsx`, `AboutScreen.tsx`, `BranchesOverviewScreen.tsx`, `BranchHomeScreen.tsx`, `BranchTechnicalScreen.tsx`, `ServicesCatalogScreen.tsx`, `ServiceDetailScreen.tsx`, `HowItWorksScreen.tsx`, `DownloadHubScreen.tsx`, `ContactScreen.tsx`, `CareersScreen.tsx`, `BusinessSolutionsScreen.tsx`, `ExperienceScreen.tsx`, `FaqScreen.tsx`, `SpecialistsScreen.tsx`)
  - `hooks/`: `use-device-detection.ts`
- `finance/`: Coordinates Maker-Checker dual-control ledger and composes modular sub-components under `finance/components/` (`MakerRequestForm.tsx`, `ApprovalQueuePanel.tsx`, `PayoutRefundQueues.tsx`, `FinanceAuditRecordsSection.tsx`).
- Remaining portal modules (`admins`, `auth`, `bookings`, `branches`, `customers`, `dashboard`, `disputes`, `hr`, `legal`, `notifications`, `portals`, `releases`, `reports`, `security`, `services`, `settings`, `staff`, `support`, `teams`, `verifications`, `workers`) encapsulate client state and feature UI cleanly per domain.

### Backend Domain Services & Persistence (`src/server/`)
- `config/`: Runtime environment validator (`env.ts`).
- `auth/`: Firebase JWT verification (`firebase-jwt.ts`), signed HTTP-only admin & staff sessions (`session.ts`, `staff-session.ts`), WebAuthn passkeys (`webauthn.ts`), RBAC/ABAC evaluators (`rbac.ts`), surface & portal isolation (`surface.ts`, `portal-guard.ts`), crypto tokens (`crypto-tokens.ts`).
- `http/`: Origin validation (`origin.ts`) and route guard helpers (`guard.ts`).
- `db/`: Domain record interfaces (`records.ts`), `AdminRepository` contract (`repository.ts`), `store-factory.ts`, `supabase-store.ts`, and focused store implementations under `db/stores/` (`base`, `identity-store`, `invitations-store`, `passkeys-store`, `governance-store`, `hr-store`, `operations-directory-store`, `operations-dispatch-store`, `finance-store`, `legal-policy-store`, `releases-store`, `releases-telemetry-store`, `support-store`).
- `payments/` & `finance/`: SSLCommerz refund integration (`sslcommerz-refund.ts`), payout adapter (`payout-adapter.ts`), CSV export scoping (`export-store.ts`), PDF receipts (`pdf-receipt.ts`).
- `releases/`: Signed APK binary metadata inspector (`apk-inspector.ts`), validation (`release-validator.ts`), cached public distribution snapshots (`distribution-snapshot.ts`, `public-release-snapshot.ts`).
- `public/`: Cached live public service/branch snapshot (`public-live-snapshot.ts`).
- `services/`: Email (`email.ts` via Brevo/Resend/SMTP) and SMS OTP (`sms-otp.ts`).
- `audit/`: Structured security/mutation audit logger (`logger.ts`).

---

## 4. Database & Edge Functions (`supabase/`)

- **Migrations (`supabase/migrations/`)**: 35 sequential PostgreSQL 17 SQL migrations (`20261204000001`–`20261212000009`) defining RLS policies, triggers, completion code verification, escrow ledger atomicity, maker-checker constraints, and archive controls.
- **Edge Functions (`supabase/functions/`)**:
  1. `analyze-requirement`
  2. `create-sslcommerz-session`
  3. `send-push-notification`
  4. `sync-firebase-auth`
  5. `verify-sslcommerz-ipn`
- **Seeds & Maintenance**: `supabase/seed.sql` and `supabase/scripts/reset_test_data.sql`.

---

## 5. Build, Deployment, Testing & Development Workflow

- **Operational Scripts (`scripts/`)**:
  - `scripts/start-admin-web.cmd` — local Next.js dev server helper (`127.0.0.1:3001`).
  - `scripts/deploy-release.ps1` — builds signed Android release APK (`flutter build apk --release --target-platform android-arm,android-arm64`) and outputs SHA-256 checksum.
- **Web Verification (`admin-web/`)**:
  - `npm run typecheck` · `npm run lint` · `npm test` (Vitest unit & API integration) · `npm run build` · `npm run test:e2e` (Playwright desktop + mobile).
- **Mobile Verification (root)**:
  - `flutter analyze --no-pub lib test` · `flutter test --no-pub`.
- **Deployment Targets**:
  - **Web**: Deployed to Vercel (`skavia-bd.vercel.app`) automatically from `main`.
  - **Android OTA**: GitHub Actions `.github/workflows/build-android-release.yml` on `v*.*.*` tags or Super Admin upload via `/releases`.
  - **Database**: Managed & synced via Supabase CLI (`supabase migration list --linked`).