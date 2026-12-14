# SKAVIA — Beyond-SRS Additional Features & Engineering Enhancements Report

**Comparison Baseline:** `SKAVIA_SRS.pdf` (Version 1.0, 16 September 2026)  
**Production Implementation:** SKAVIA V1.0.0 Ecosystem (`Flutter 1.0.16+2016` / `Admin Web 1.0.0` / `Supabase 38 Migrations`)

---

## 1. Purpose & Separation Guarantee

In strict adherence to V1.0.0 audit governance, this document captures **only features, architectural upgrades, security controls, financial subsystems, and tooling built beyond the original baseline SRS** (`SKAVIA_SRS.pdf`). None of these enhancements inflate the baseline SRS compliance score.

---

## 2. Implemented Capabilities Beyond the Original Baseline SRS

### 2.1 Four Independent Admin Portals & Granular Staff Category Permissions
- **Beyond SRS:** The original SRS outlined 3 admin roles (`Super Admin`, `Company Admin`, `Branch Manager`). V1.0.0 implements **4 independent Admin Portals** with strict surface/host isolation and separate login experiences:
  - `/super-admin-login` -> `superadmin` surface (Owner-locked primary governance)
  - `/company-admin-login` -> `admin` surface (Company-wide operations)
  - `/branch-manager-login` -> `admin` surface (Strict `admin_branch_assignments` branch isolation across 8 SKAVIA branches)
  - `/staff-login` -> `staff-portal` surface (`/staff`, category-scoped operational staff across Support, Finance, Operations, HR, Technical, Marketing — enforcing granular `permissions` via `staff_permission_assignments` history, never category names alone).
- **Modules:** `admin-web/src/server/auth/{portal-guard.ts,surface.ts,rbac.ts}`, `20261212000001_admin_invitation_hierarchy.sql`, `20261212000002_staff_categories_and_permissions.sql`.

### 2.2 Hierarchical Cryptographic Admin Invitations & Fresh Bootstrap Lock
- **Beyond SRS:** Enforces chain-of-command invitation authority (`Super Admin -> Company Admin -> Branch Manager -> Staff`) with SHA-256 hashed single-use expiring tokens, atomic invitation acceptance, duplicate guard (`20261212000007`), revocation, and immutable audit entries.
- **One-Time Owner Bootstrap Gate:** Migration `20261213000001` introduced `system_bootstrap_state` and `bootstrap_primary_super_admin_atomic(...)`, permanently locking public primary Super Admin provisioning once `is_completed = TRUE`.

### 2.3 WebAuthn FIDO2 Biometric Passkeys, Step-Up MFA & Recovery Codes
- **Beyond SRS:** Added hardware-backed FIDO2 passkey authentication (`@simplewebauthn/browser` & `@simplewebauthn/server`), 10-minute Step-Up MFA windows (`webauthn_challenges`, `admin_passkeys`) required before sensitive financial approvals, APK release signing changes, or admin governance actions, plus single-use SHA-256 hashed backup recovery codes and active session revocation.

### 2.4 Double-Entry General Ledger, Chart of Accounts & Cryptographic Financial Documents
- **Beyond SRS:** Expanded basic SRS payment tracking into an enterprise financial accounting engine (`20261213000001`, `financial-ecosystem-service.ts`):
  - **12-Account Double-Entry COA (`chart_of_accounts`)**, immutable balanced `journal_entries` & `journal_lines`.
  - **11 Atomic Sequential Document Counters (`document_sequences`)** issuing tamper-evidenced `financial_documents`, `financial_document_line_items`, and `financial_document_events`.
  - **Proportional Refund Recovery Ledger (`20261205000024`):** Automatically computes platform vs worker share (`20261212000003`) and recovers settled refund portions from future verified earnings (`worker_refund_recovery_ledger`).
  - **Dual-Control Maker-Checker Approvals:** High-risk payouts, refunds, and custom commission adjustments enforce `maker_user_id <> checker_user_id` + Step-Up MFA.
  - **Verification-Backed Public PDFs:** Server-generated PDFs at `/api/public/receipts/[id]/pdf` and `/api/public/documents/[id]/pdf` with QR verification token URLs (`/verify/[token]`).

### 2.5 Physical Job Completion Handshake OTP & Cash-on-Completion Commission Ledger
- **Beyond SRS:** Added physical presence proof via server-vaulted 4-digit OTP (`service_request_otps`, `trg_require_verified_job_otp_for_completion`) with 5-attempt / 15-minute lockout (`verify_job_otp_and_release_escrow`), preventing premature completion claims or self-released escrow. Cash-on-Completion bookings (`confirm_cash_on_completion_booking`) record immutable 15% commission receivables (`worker_commission_ledger`) automatically deducted from future online payouts.

### 2.6 Signed APK Inspection Engine, In-App OTA Update System & Launch Readiness Gate
- **Beyond SRS:** Super Admin `/releases` (`ReleasesScreen.tsx`, `apk-inspector.ts`, `ReleaseReadinessPanel.tsx`) parses uploaded APK binaries cleanly in TypeScript (`Zip/AXML/APK Signature Scheme v1/v2/v3`), extracts manifest SDK/package/versionCode metadata, enforces Signing Certificate SHA-256 pinning, auto-detects GitHub Releases (`github-latest/route.ts`), supports 1-click staging/rollback, and drives Flutter OTA update checks (`app_update` feature + native Android installer bridge) & live integration readiness telemetry (`/api/admin/releases/readiness`).

### 2.7 Multi-Provider Email Orchestration Chain & Delivery Webhooks
- **Beyond SRS:** Centralized email delivery (`admin-web/src/server/services/email.ts`) orchestrates ordered failover across `SMTP -> Brevo -> Resend` with HTML escaping, CRLF injection blocking, per-recipient hourly rate limits, idempotent logging (`email_delivery_logs`), and HMAC-verified provider delivery webhooks (`/api/public/webhooks/email`).

### 2.8 Versioned Legal Policy Management & Immutable User Consent Ledger
- **Beyond SRS:** Migration `20261205000025` & `LegalPoliciesScreen.tsx` allow versioned publishing of Terms of Service and Privacy Policy (`legal_policy_documents` with `content_sha256`), surfaced on public legal routes and recorded via append-only consent proof (`policy_consent_events`) inside Flutter (`legal_consent_service.dart`).

### 2.9 Live Community Requirement Feed & Competitive Bidding (`post_bids`)
- **Beyond SRS:** Extended private requirement intake into an interactive Live Job Feed (`live_job_feed_screen.dart`, `post_bids`, `accept_requirement_bid` RPC) supporting real-time worker discovery and competitive proposals.

### 2.10 Offline Write Queue, Hardware Diagnostics & Bilingual EN/BN Localization
- **Beyond SRS:**
  - **Offline Sync Engine:** `offline_sync_queue_manager.dart` and `offline_sync_replay_handler.dart` queue/replay safe idempotent actions on transient network loss.
  - **Device Diagnostics Module:** `lib/features/diagnostics/` checks hardware capabilities, permissions, and network reachability transparently before critical field jobs.
  - **Bilingual EN / Bangla (`bn`):** Complete localization across Flutter (`l10n.yaml` + ARB) and Admin Web (`LanguageContext.tsx`).
  - **Public Discovery Website:** Separate SEO-ready public showcase across Home, About, SKAVIA Home/Technical Branches, Service Catalog, Business Solutions, Careers, FAQ, Contact, and Download Hub (`admin-web/src/app/(public)`).

### 2.11 Multi-Platform CI/CD & Cross-Platform Release Workflows
- **Beyond SRS:** Automated consistency gate (`scripts/check-release-consistency.mjs`) + 6 GitHub Actions workflows (`ci.yml`, `build-android-release.yml` APK+AAB, `release-windows.yml`, `release-linux.yml`, `release-ios.yml`, `release-macos.yml`) paired with auto OS/CPU architecture detection & compatibility warnings (`use-device-detection.ts`, `DeviceCompatibilityCard.tsx`) on `/download` and `/#download`.

---

## 3. Clarification vs SRS Section 6.2 "Future Enhancements"

To maintain absolute honesty, the following **SRS Section 6.2 planned future items** remain outside V1.0.0 scope (or only partially assisted):

| SRS Sec 6.2 Future Item | V1.0.0 Status | Explanation |
|---|---|---|
| Advanced AI/ML Worker Matching & Workforce Optimization | Rule-based Deterministic Engine Only | Matching uses deterministic weighted scoring (`MatchingScoringEngine`), not trained ML models. |
| AI Price & Duration Estimation | Advisory AI Text Only | `analyze-requirement` extracts category/skills/urgency; pricing uses `commission_rules`, not ML forecasting. |
| Demand Prediction & Fraud Detection ML | Not Implemented | Operational dashboards report actual database counts & manual audit logs (`SecurityScreen`). |
| Learning, Training & Certification Ecosystem | Not Implemented | Workers upload existing certificates (`FR-B07`); no LMS course delivery module exists. |
| International Expansion & Multi-Currency | Not Implemented | Currency is strictly **BDT** (`tax_configurations`, `SSLCommerz v4`, `+880` phone normalization). |
| Public Mobile/Desktop Distribution Beyond Android | Live Windows/Linux + Gated Apple | Android APK/AAB + Windows x64 + Linux x64 live on GitHub Release `v1.0.16` & `/download`; iOS/macOS require Apple Developer Program credentials. |
