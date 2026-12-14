# SKAVIA V1.0.0 — System Architecture Documentation

**Document Version:** V1.0.0 | **Date:** December 14, 2026 | **Repository Baseline:** Clean-Slate Production (`v1.0.16+2016` / `admin-web 1.0.0`)

---

## 1. Executive Architectural Overview

SKAVIA is a unified, solution-oriented skilled workforce, on-demand service, and escrow financial settlement platform engineered for Bangladesh. It is intentionally architected as a **single multi-branch platform** (not an unrelated multi-tenant SaaS builder) separated cleanly into **three strict product surfaces**:

1. **Public Discovery Website (`admin-web/src/app/(public)/`)** — Public company overview, 8 SKAVIA branches (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`), public service catalog, FAQ, careers, contact form, legal documents, and verified mobile APK download hub. Strictly excludes operational customer/worker/admin dashboards.
2. **Flutter Multi-Platform Client (`lib/`)** — Unified operational mobile/client platform serving Individual Customers, Individual Workers, Business Clients, and Organizations. **Team Leader** is modeled dynamically per project (`team_members.is_team_leader`), never as a detached permanent role.
3. **Enterprise Admin Web Application (`admin-web/src/app/(portal)/` & `(staff-portal)/`)** — **Four strictly isolated administrative portals**: Super Admin, Company Admin, Branch Manager, and Staff Category Portal.

---

## 2. Three-Tier & Edge Architecture

<!-- DIAGRAM:SYSTEM_ARCHITECTURE -->

### 2.1 Technology Stack Summary

| Layer | Technology & Version | Primary Responsibilities |
|---|---|---|
| **Mobile Client** | Flutter 3.47.2 / Dart 3.13.2 (`pubspec.yaml` `1.0.16+2016`) | Feature-first presentation, local caching, offline queue/replay, localization (EN/BN), native OTA installer |
| **Web Frontend & BFF** | Next.js 15 App Router / React 19 / TypeScript 5.8 (`admin-web`) | SSR Public Website, 4 isolated Admin Portals, Zod-validated `/api/*` endpoints, PDF generator |
| **Database & Realtime** | Supabase Cloud PostgreSQL 17 (`ap-northeast-1`) | 38 ordered SQL migrations (`0` db lint defects), 80+ tables, Row-Level Security on every table, immutable triggers & atomic RPCs |
| **Serverless Compute** | 5 Supabase Deno Edge Functions | `analyze-requirement`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`, `send-push-notification`, `sync-firebase-auth` |
| **Identity & Push** | Firebase Auth + FCM (`skavia-113a3`) | End-user identity, Google OAuth, FCM v1 push delivery, paired with PostgreSQL `skavia_uid()` JWT verifier |
| **Admin Session Security** | HMAC-SHA256 `HttpOnly` Cookies + `@simplewebauthn/server` | Surface-locked admin sessions, WebAuthn biometric passkeys, 10-minute Step-Up MFA & recovery codes |

---

## 3. Flutter Mobile Application Architecture (`lib/`)

`lib/` enforces Feature-First Clean Architecture across three internal layers (`data/`, `domain/`, `presentation/`):

- `lib/app/` — App bootstrap (`bootstrap.dart`), central named routes & route guards (`app_router.dart`, `route_guards.dart`), Material 3 light/dark theme tokens (`app_theme_light.dart`, `skavia_surface_tokens.dart`).
- `lib/core/` — Connectivity monitor, offline sync queue/replay (`offline_sync_queue_manager.dart`, `offline_sync_replay_handler.dart`), deterministic AI fallback (`skavia_ai_fallback_engine.dart`), secure token storage, validators, and client PDF invoice builder.
- `lib/shared/` — Reusable buttons, cards, badges, Sakuga micro-interactions, empty/loading/error panels.
- `lib/features/` (16 cohesive domain modules): `authentication`, `customer`, `worker`, `profile`, `matching`, `team_project`, `billing`, `chat`, `notifications`, `reviews`, `ai_assistant`, `app_update`, `diagnostics`, `legal`, `navigation`, `admin`.

---

## 4. Next.js Web Architecture & Surface Isolation (`admin-web/`)

- **Surface Resolution (`server/auth/surface.ts`):** Every `/api/admin/*`, `/api/staff/*`, and portal route verifies compatibility between login portal surface (`superadmin`, `admin`, `staff-portal`, `public`) and the user's database roles (`assertSurfaceRoleCompatibility`).
- **Modular Feature Directories (`admin-web/src/features/`):** Domain UIs (`public-website/`, `admins/`, `branches/`, `workers/`, `customers/`, `verifications/`, `services/`, `bookings/`, `teams/`, `disputes/`, `support/`, `hr/`, `staff/`, `finance/`, `releases/`, `reports/`, `security/`, `settings/`, `legal/`).
- **Modular Persistence Repositories (`admin-web/src/server/db/stores/`):** Focused domain stores (`identity`, `invitations`, `operations-directory`, `operations-dispatch`, `finance`, `governance`, `hr`, `legal-policy`, `passkeys`, `releases`, `releases-telemetry`, `support`) behind `AdminRepository` interface (allowing deterministic Vitest `InMemoryAdminRepository` integration execution without database drift).

---

## 5. Authentication & Authorization Flow

<!-- DIAGRAM:AUTH_FLOW -->

---

## 6. Financial Escrow, Settlement & Maker-Checker Workflow

1. Client initiates SSLCommerz checkout (`create-sslcommerz-session`, idempotency key mandatory, milestone required for project checkout) or Cash-on-Completion (`confirm_cash_on_completion_booking`).
2. `verify-sslcommerz-ipn` validates gateway transaction (`val_id`, `store_id`, `tran_id`, amount, currency `BDT`) before running `complete_payment_transaction()` — creating `15%` SKAVIA fee (`commission_rules`), `85%` worker allocation, double-entry `journal_entries`/`journal_lines`, and immutable sequential `financial_documents`.
3. Completion requires physical 4-digit OTP entry by the worker (`verify_job_otp_and_release_escrow`, 5-attempt lockout) or client milestone approval (`approve_and_release_project_milestone`).
4. Refunds (`prepare_approved_refund` / `settle_approved_refund`) and worker payouts enforce **Dual-Control Maker-Checker** (`maker_user_id <> checker_user_id` + 10-minute Step-Up MFA).

---

## 7. Authoritative Diagram Registry

All editable source diagrams are synchronized under `docs/diagrams/`:
- `system-context.mmd`, `component-diagram.mmd`, `authentication-flow.mmd`, `database-er-diagram.mmd`, `deployment-diagram.mmd`, `workflow-production-ci-pipeline.mmd`, `production-release-and-control-evidence.mmd`, `sequence-booking-otp-escrow.mmd`, `sequence-payout-maker-checker.mmd`, `workflow-dispute-refund-reconciliation.mmd`.
