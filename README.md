# SKAVIA — Every Skill. Every Opportunity.

<p align="center">
  <img src="assets/images/skavia_logo.png" alt="SKAVIA Logo" width="220"/>
</p>

<p align="center">
  <strong>Accountable On-Demand Services, Skilled Workforce Management &amp; Escrow Financial Settlement</strong><br>
  <em>Full-stack mobile, web portal, and PostgreSQL 17 platform for verified technical maintenance, turnkey contracting, and structured worker payouts across 8 specialization branches.</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.47.2-02569B?logo=flutter&logoColor=white" alt="Flutter"/>
  <img src="https://img.shields.io/badge/Dart_SDK-3.13.2-0175C2?logo=dart&logoColor=white" alt="Dart SDK"/>
  <img src="https://img.shields.io/badge/Web_Console-Next.js_15_App_Router-000000?logo=nextdotjs&logoColor=white" alt="Next.js 15"/>
  <img src="https://img.shields.io/badge/Database-Supabase_PostgreSQL-3ECF8E?logo=postgresql&logoColor=white" alt="Supabase PostgreSQL"/>
  <img src="https://img.shields.io/badge/Edge_Functions-5_Active-64748B" alt="Edge Function source"/>
  <img src="https://img.shields.io/badge/Payment-SSLCommerz_Integration_Source-64748B" alt="SSLCommerz integration source"/>
</p>

---

## Release status

See [Master Documentation Index](docs/SKAVIA_DOCUMENTATION_INDEX.md), [Final Release Readiness Report](docs/reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md), [SRS Compliance Report](docs/reports/SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.md), and [Production Launch Checklist](docs/deployment/PRODUCTION_CHECKLIST.md). GitHub Actions produces signed Android APKs & Play Store AABs; Play Console, App Store, and live commercial payment cutover require final owner steps.

The repository currently declares the Android application ID `com.example.skavia`. Confirm the actual Play Console listing and signing lineage before publishing an update.

---

## Project Overview

**SKAVIA** is a multi-role skilled workforce and turnkey services platform designed for the Bangladesh market across **8 specialization branches** (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`) and **7 roles** (Individual Customer, Worker, Business Client / Organization, Team Leader, Branch Manager, Company Admin, Super Admin).

Core product controls represented in the database, Edge Function, TypeScript, and Dart source (production deployment must be verified separately):
1. **Completion code:** The customer shares a private 4-digit code only after checking the finished work. Entering it completes the job and releases the payment. The server allows five wrong attempts, then locks for 15 minutes.
2. **85/15 Escrow & Commission Invariant:** `15%` platform fee (`commission_rules.platform_fee_percent = 0.1500`), `85%` specialist / team pool allocation, and `0%` customer surcharge.
3. **AI Requirement Intake & Real Skill Matching:** Edge Function (`analyze-requirement`) + persisted `requirement_analyses` & `requirement_skills` + real `worker_skills` overlap ranking via `MatchingScoringEngine`.
4. **Realtime Messaging & Push Dispatch:** Participant-validated `conversations` / `messages` streams backed by `send-push-notification` Edge Function and `FcmPushService` (`fcm_tokens`).
5. **Maker-Checker Financial Governance:** Dual-control Step-Up MFA + Maker != Checker approval workflow for payouts and refunds, plus branch-scoped reconciliation.

---

## System Architecture

See editable Mermaid source diagrams in [docs/diagrams/](docs/diagrams/) and the [documentation index](docs/SKAVIA_DOCUMENTATION_INDEX.md). The production diagrams distinguish repository configuration from external deployment state that has not been verified.

---

## Source Code Directory Structure

```
SKAVIA/
├── lib/                               # Flutter Mobile Client Source
│   ├── main.dart                      # Application entrypoint
│   ├── app/                           # App config, GoRouter/AppRouter & Material 3 themes
│   ├── core/                          # Storage, FCM push, connectivity, sync queue, AI service
│   ├── shared/                        # Design system tokens, Sakuga FX, widgets, empty/error states
│   └── features/                      # Modular feature domains (auth, billing, chat, customer,
│                                      # diagnostics, matching, navigation, notifications,
│                                      # profile, reviews, team_project, app_update, worker, admin)
│
├── admin-web/                         # Next.js 15 Web Platform (Public Website & 4 Admin Portals)
│   ├── src/app/                       # (auth), (portal), (public), (staff-portal), api/
│   ├── src/features/                  # Domain UI features, 4 portals & public-website
│   ├── public/                        # Brand images/ and public videos/ (APKs served via Supabase Storage / GitHub Releases)
│   └── tests/                         # 30 Vitest suites & Playwright E2E suite
│
├── supabase/                          # Supabase PostgreSQL 17 Backend
│   ├── migrations/                    # 43 sequential SQL migrations
│   ├── functions/                     # 5 Deno Edge Functions
│   └── seed.sql                       # Reference catalog, 8 branches, 48 permissions, 15% commission rule
│
├── scripts/                           # Helper CLI scripts (start-admin-web.cmd, deploy-release.ps1)
├── test/                              # Flutter Automated Test Suite (40 test files)
└── docs/                              # Lowercase kebab-case Engineering, Maintenance & Diagram Docs (20 .mmd)
```

For full module boundaries and directory layout, see [docs/architecture/PROJECT_ARCHITECTURE.md](docs/architecture/PROJECT_ARCHITECTURE.md) and [docs/maintenance/CODEBASE_STRUCTURE.md](docs/maintenance/CODEBASE_STRUCTURE.md).

---

## Quick Start & Verification

### 1. Flutter Mobile App
```powershell
flutter pub get --suppress-analytics
flutter analyze --no-pub lib test
flutter test --no-pub
```

### 2. Next.js Admin Web (`admin-web/`)
```powershell
cd admin-web
npm ci
npm run typecheck
npm run lint
npm test
npm run build
```

---

## Documentation Index

| Area | Document |
| :--- | :--- |
| **Documentation Hub (All Indexes & 20 Diagrams)** | [docs/SKAVIA_DOCUMENTATION_INDEX.md](docs/SKAVIA_DOCUMENTATION_INDEX.md) |
| **Organization & Contributors** | [docs/organization/ORGANIZATION_PROFILE.md](docs/organization/ORGANIZATION_PROFILE.md) |
| **Proprietary & Visibility Note** | [docs/organization/PROPRIETARY_GOVERNANCE_NOTE.md](docs/organization/PROPRIETARY_GOVERNANCE_NOTE.md) |
| **Legal Review Draft (Pending Sign-Off)** | [docs/legal/LICENSE_REVIEW_DRAFT.md](docs/legal/LICENSE_REVIEW_DRAFT.md) |
| **Branding & Design Tokens** | [docs/branding/BRAND_GUIDELINES.md](docs/branding/BRAND_GUIDELINES.md) |
| **Database Schema (72 Tables / PG 17)** | [docs/database/SCHEMA_ARCHITECTURE.md](docs/database/SCHEMA_ARCHITECTURE.md) & [docs/backend/DATABASE.md](docs/backend/DATABASE.md) |
| **API & Edge Functions Reference** | [docs/api/API_REFERENCE.md](docs/api/API_REFERENCE.md) & [docs/backend/API.md](docs/backend/API.md) |
| **Security & Access Control** | [docs/security/SECURITY_ARCHITECTURE.md](docs/security/SECURITY_ARCHITECTURE.md) & [docs/backend/SECURITY.md](docs/backend/SECURITY.md) |
| **Storage & File Metadata** | [docs/storage/STORAGE_ARCHITECTURE.md](docs/storage/STORAGE_ARCHITECTURE.md) & [docs/backend/STORAGE.md](docs/backend/STORAGE.md) |
| **Business Workflows** | [docs/workflows/BUSINESS_WORKFLOWS.md](docs/workflows/BUSINESS_WORKFLOWS.md) & [docs/backend/WORKFLOWS.md](docs/backend/WORKFLOWS.md) |
| **External Integrations Matrix** | [docs/integrations/EXTERNAL_INTEGRATIONS.md](docs/integrations/EXTERNAL_INTEGRATIONS.md) |
| **Verification & Test Summary** | [docs/testing/VERIFICATION_REPORT.md](docs/testing/VERIFICATION_REPORT.md) |
| **Production Deployment Guide** | [docs/deployment/PRODUCTION_DEPLOYMENT.md](docs/deployment/PRODUCTION_DEPLOYMENT.md) |
| **Operations Runbook** | [docs/operations/OPERATIONS_RUNBOOK.md](docs/operations/OPERATIONS_RUNBOOK.md) |
| **Codebase Structure & Naming Standard** | [docs/maintenance/CODEBASE_STRUCTURE.md](docs/maintenance/CODEBASE_STRUCTURE.md) & [docs/maintenance/CLEANUP_AND_RESTRUCTURE_LOG.md](docs/maintenance/CLEANUP_AND_RESTRUCTURE_LOG.md) |
| **Stage A Audits & Cleanup Reports** | [docs/reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md](docs/reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md) & [docs/maintenance/CLEANUP_AND_RESTRUCTURE_LOG.md](docs/maintenance/CLEANUP_AND_RESTRUCTURE_LOG.md) |

---

## Maintainers & Governance

- **Repository:** `https://github.com/Ti838/SKAVIA`
- **Organization Reference:** `bita-studio` (`https://github.com/bita-studio`)
- **Maintainers:** Timon Biswas (`@Ti838`, `timonbiswas33@gmail.com`) & Golam Rakib (`@Rakib-96`)
- **License Status:** Governed by [LICENSE](LICENSE) (see [COPYRIGHT.md](COPYRIGHT.md), [CONTRIBUTORS.md](CONTRIBUTORS.md), [NOTICE](NOTICE), and legal review draft [docs/legal/LICENSE_REVIEW_DRAFT.md](docs/legal/LICENSE_REVIEW_DRAFT.md)).
