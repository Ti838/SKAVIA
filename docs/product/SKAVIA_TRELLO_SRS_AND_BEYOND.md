# SKAVIA — Trello-Ready SRS Fulfillment & Beyond-SRS Master Board

**Baseline SRS:** `SKAVIA_SRS.pdf` (v1.0, SMUCT CSE 3210, 16 Sep 2026)  
**Codebase State:** `Flutter 1.0.0+1` + `Admin Web 1.0.0` + `Supabase` (**39 Migrations**, **5 Edge Functions**)  
**Updated:** December 23, 2026 (includes Dec 15–23 commits up to `a1a1734`)

---

## 1. Quick Overview (Board Summary)

| Category | Total | Verified Done | Partial / Load Pending | Blocked / Owner Approval | Not Built |
|---|---:|---:|---:|---:|---:|
| Functional Requirements (`FR-A01`–`FR-U03`) | 120 | 114 | 4 | 2 | 0 |
| Non-Functional Requirements (`NFR-P01`–`NFR-C01`) | 19 | 11 | 7 | 1 | 0 |
| External Interfaces (Sec 3.3) | 4 | 3 | 1 | 0 | 0 |
| Primary Use Cases (`UC-01`–`UC-15`) | 15 | 14 | 0 | 1 | 0 |
| **Total Baseline SRS** | **158** | **142** | **12** | **4** | **0** |

- **Beyond-SRS Extra Capabilities Built:** **13 Major Modules** (including post-Dec 15 upgrades: Booking Quote Negotiation + Payment Gate, Desktop Loopback Google OAuth + Cold-Restart Session Restore, macOS DMG build, Radar Map raster tiles, Adaptive Desktop/Mobile UI).
- **SRS Sec 6.2 Future Items (Not in V1.0.0):** **6 Items** (honestly tracked in Backlog).

---

## 2. Trello Board Setup Guide

Create **5 Lists (Columns)** on your Trello Board:
1. `✅ SRS Done (Verified)`
2. `🔄 SRS Partial / Needs Load or Verification`
3. `⏸️ Blocked (External Keys / Owner Sign-off)`
4. `🚀 Beyond SRS (Extra Features Built)`
5. `📋 Future Backlog (SRS Sec 6.2)`

Create **5 Labels**:
- 🟢 `SRS-Fulfilled`
- 🟡 `Partial / Unverified`
- 🔴 `Blocked-External`
- 🟣 `Beyond-SRS`
- ⚪ `Future-Roadmap`

Copy each **Card** below directly into Trello (Markdown checklists `- [x]` / `- [ ]` auto-convert into Trello Checklists when pasted into a card's checklist or description).

---

## 3. List 1: `✅ SRS Done (Verified)`

### Card 1: `[FR-A] Authentication & Account Management (10/11 Done)`
**Label:** `SRS-Fulfilled`  
**Description:** Unified user account model with Firebase Auth + Supabase JWT bridge (`skavia_uid()`), multi-role switching, and immutable audit logs.
**Checklist:**
- [x] `FR-A01` Register with email/phone, password, primary role (`register_screen.dart`, `complete_user_onboarding`)
- [x] `FR-A03` Login authentication (`login_screen.dart`, `/api/admin/auth/session`, `/api/staff/auth/login`)
- [x] `FR-A04` Logout & session/token invalidation (`auth_controller.dart`, `user_sessions`)
- [x] `FR-A05` Forgot password reset via verified email (`forgot_password_modal_sheet.dart`)
- [x] `FR-A06` Change password from account settings (`privacy_security_screen.dart`)
- [x] `FR-A07` Admin activate/deactivate user accounts (`/api/admin/{workers,customers,admins}/[id]`)
- [x] `FR-A08` Role-based & mode-based authorization (`app_router.dart`, `rbac.ts`, PostgreSQL RLS)
- [x] `FR-A09` Unified account holding Worker, Customer, Business/Org profiles
- [x] `FR-A10` Switch Client Mode <-> Worker Mode without separate account (`role_switch_bottom_sheet.dart`)
- [x] `FR-A11` Audit log for admin account actions (`audit_logs` table + `audit/logger.ts`)

---

### Card 2: `[FR-B] User & Profile Management (10/10 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-B01` Personal profile CRUD (name, photo, contact)
- [x] `FR-B02` Skill-based Worker Profile + `ProfileCompletionEngine`
- [x] `FR-B03` Individual Customer Profile + saved addresses & geocoding
- [x] `FR-B04` Business Client Profile (corporate contact, trade license)
- [x] `FR-B05` Organization Profile (`organization_profiles`, `organization_members`)
- [x] `FR-B06` Worker portfolio items CRUD (`portfolio_items`)
- [x] `FR-B07` Worker certificates upload & management (`certificates`)
- [x] `FR-B08` Worker availability calendar/slots (`availability_slots`)
- [x] `FR-B09` Own booking, service & project history view
- [x] `FR-B10` Public Worker Profile view via PII-hardened `marketplace_public_profiles`

---

### Card 3: `[FR-C & FR-D] Category, Service & Search (9/10 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-C01` Admin CRUD & disable service categories (`ServicesScreen.tsx`)
- [x] `FR-C02` Admin CRUD & disable services under category
- [x] `FR-C03` Admin create skills & associate with services (24 canonical skills, 18 services, 8 branches)
- [x] `FR-C04` Browsable hierarchical category -> service catalog (`category_catalog_screen.dart`)
- [x] `FR-C05` Worker associate profile with existing skills (`worker_skills`)
- [x] `FR-D01` Search workers/services by skill
- [x] `FR-D02` Search workers/services by category/branch
- [x] `FR-D03` Search workers/services by location / working area
- [x] `FR-D04` Filter by availability, rating, verification status & expected rate

---

### Card 4: `[FR-E & FR-F] Requirement Submission & AI Analysis (11/11 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-E01` Submit requirement (title, desc, category, location, date, budget, files)
- [x] `FR-E02` Unique UUID & initial `Open` status enforced in DB
- [x] `FR-E03` Submitter edit requirement before matching completes
- [x] `FR-E04` Attach supporting files (`project-files` bucket)
- [x] `FR-E05` View history & status of submitted requirements (`my_requirements_sheet.dart`)
- [x] `FR-F01` Natural-language requirement analysis (`analyze-requirement` Edge Function)
- [x] `FR-F02` Classify simple (single-worker) vs complex (multi-skill) requirement
- [x] `FR-F03` Request clarifying info when location/date/skill missing
- [x] `FR-F04` Convert analyzed requirement to structured record (`requirement_analyses`, `requirement_skills`)
- [x] `FR-F05` Manual form-based fallback when AI unavailable (`skavia_ai_fallback_engine.dart`)
- [x] `FR-F06` Prompt guard + taxonomy canonicalization (never fabricate skills/certs)

---

### Card 5: `[FR-G & FR-H] Worker Matching & Individual Services (10/10 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-G01` Rule-based weighted scoring model (`matching_scoring_engine.dart`)
- [x] `FR-G02` Ranked candidate workers per required skill (`match_results`)
- [x] `FR-G03` Exclude unavailable/inactive candidates deterministically
- [x] `FR-G04` Human-readable ranking explanation (`candidate_match_card.dart`)
- [x] `FR-G05` Operations personnel review/adjust candidates before team lock (`TeamsScreen.tsx`)
- [x] `FR-H01` Customer request/book matched worker (`quick_booking_sheet.dart`, `accept_requirement_bid`)
- [x] `FR-H02` Worker accept/reject incoming requests (`incoming_requests_screen.dart`)
- [x] `FR-H03` Track request states (`Requested`, `Accepted`, `Rejected`, `In Progress`, `Completed`, `Canceled`)
- [x] `FR-H04` Worker mark service completed via Arrival/Completion 4-digit OTP handshake
- [x] `FR-H05` Customer confirmation OTP required before escrow release (`verify_job_otp_and_release_escrow`)

---

### Card 6: `[FR-I, FR-J, FR-K, FR-L] Teams, Team Leader, Projects & Tasks (24/24 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-I01`–`FR-I06` Team creation, add/remove members, role assignment, status (`Forming`/`Active`/`Completed`), internal team chat, auto progress %
- [x] `FR-J01`–`FR-J07` Project-scoped Team Leader assignment, roster view, task assignment, progress monitoring, client updates, admin escalation, completion sign-off
- [x] `FR-K01`–`FR-K06` Project creation (`create_project_with_team`), FK linkage, state machine, client progress view, shared project files, client milestone approval
- [x] `FR-L01`–`FR-L05` Task creation, worker task board, deliverable submission (`submit_task_deliverable`), client review/revision (`review_project_task`), task state tracking

---

### Card 7: `[FR-M & FR-N] In-App Communication & Notifications (11/12 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-M01` Client <-> Worker realtime messaging (`chat_room_screen.dart`)
- [x] `FR-M02` Client/Business <-> Project Team Leader messaging
- [x] `FR-M03` Team-internal chat channel (`scope = 'TeamInternal'`)
- [x] `FR-M04` Strict participant-only chat RLS (`fn_protect_conversation_immutable_fields`)
- [x] `FR-M05` Admin support/complaint threaded messaging (`SupportDeskScreen.tsx`, `DisputesScreen.tsx`)
- [x] `FR-N01`–`FR-N06` Push + in-app + email notifications for matching jobs, accept/reject, project/task updates, payments, KYC verification, and disputes (`send-push-notification`)

---

### Card 8: `[FR-O, FR-P, FR-Q] Payments (Core), Earnings & Reviews (11/13 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-O01` Server-computed total = worker amount + identifiable SKAVIA fee (`15%` fee / `85%` worker)
- [x] `FR-O02` Payment state tracking (`Pending`, `Completed`, `Failed`, `Refunded`)
- [x] `FR-O04` Server PDF receipts & client PDF invoices (`/api/public/receipts/[id]/pdf`)
- [x] `FR-P01`–`FR-P04` Separate worker earnings, wallet summary (`total`/`pending`/`available`), itemized history, admin aggregate finance & COA trial balance
- [x] `FR-Q01`–`FR-Q04` Post-completion rating & review RPC, auto reputation score update, public profile display, pre-completion review block

---

### Card 9: `[FR-R, FR-S, FR-T, FR-U] Verification, Disputes, Admin & Reports (18/19 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `FR-R01`–`FR-R04` KYC/NID/certificate submission, audited 60s signed URL admin review, verified badge, per-type tracking
- [x] `FR-S01`–`FR-S05` Complaint submission, status tracking, dispute escalation, resolution settlement RPC, complainant notifications
- [x] `FR-T01`–`FR-T07` Super Admin, Company Admin, Branch Manager portals, category/service/skill CRUD, user activation, platform reports, immutable `audit_logs`
- [x] `FR-U01`–`FR-U02` Live admin dashboard KPIs & branch/category/date filtered exports

---

### Card 10: `[NFR & Use Cases] Security, Integrity, Architecture & Use Cases (25/34 Done)`
**Label:** `SRS-Fulfilled`  
**Checklist:**
- [x] `NFR-S02` RBAC (48 permissions, 12 roles) + RLS enabled on every public table
- [x] `NFR-S04` HTTPS TLS, AES-256, private buckets, 60s signed URLs, zero secrets in mobile client
- [x] `NFR-U01`, `NFR-U02` Role-appropriate dashboards + bilingual feedback helpers
- [x] `NFR-R01`, `NFR-R02` Atomic financial RPCs + deterministic AI fallback mode
- [x] `NFR-M01`, `NFR-SC01` Modular feature-first architecture + dynamic catalog tables
- [x] `NFR-D01`, `NFR-D02` Strict FKs/triggers + shared Zod/Dart/PG validation
- [x] `NFR-PR01` PII masking (`marketplace_public_profiles`) + Step-Up KYC logging
- [x] `UC-01`–`UC-10`, `UC-12`–`UC-15` All primary Use Cases verified (except `UC-11` live payment keys)

---

## 4. List 2: `🔄 SRS Partial / Needs Load or Verification`

### Card 11: `Partial SRS Items & Architectural Evolutions`
**Label:** `Partial / Unverified`  
**Checklist:**
- [ ] `FR-A02` SMS OTP Carrier Keys — Email OTP & Firebase reset are live; BD SMS (`bulksmsbd`/`sslwireless`/`greenweb`) fails closed (`503`) until `SMS_PROVIDER` credentials are added in `.env`
- [ ] `FR-U03` Business Client Mobile Analytics — Live counts, PDF invoices & project progress exist; multi-chart exportable spend summary screen in mobile not built
- [ ] `NFR-S01` & `NFR-S03` Identity Provider Evolution — Built with **Firebase Auth + Supabase JWT bridge (`skavia_uid()`)** instead of literal native Supabase Auth (same cryptographic security)
- [ ] `NFR-C01` Apple Signing Credentials — Android APK/AAB, Windows x64, Linux x64, and macOS DMG workflow/builds exist; App Store signed `.ipa` distribution requires Apple Developer Program secrets
- [ ] `Sec 3.3` External Software Interfaces — Supabase, Firebase, Email live; SSLCommerz in Sandbox; SMS carrier unconfigured

### Card 12: `Implemented — Load & Scale Benchmarks Pending`
**Label:** `Partial / Unverified`  
**Checklist:**
- [ ] `FR-D05` Ranked paginated search — active, needs multi-page scale stress test
- [ ] `FR-N07` Scheduled deadline reminders — hooks active, cron stress unbenchmarked
- [ ] `NFR-P01` & `NFR-P02` Search response time & high-concurrency load benchmark
- [ ] `NFR-A01` Multi-month production SLA uptime telemetry (`/api/health` is `200 OK`)
- [ ] `NFR-SC02` Horizontal scaling threshold benchmark

---

## 5. List 3: `⏸️ Blocked (External Keys / Owner Sign-off)`

### Card 13: `External Merchant & Legal Sign-Offs`
**Label:** `Blocked-External`  
**Checklist:**
- [ ] `FR-O03` & `UC-11` Live SSLCommerz Payment Gateway — Fully coded & tested in Sandbox (`SSLCOMMERZ_IS_SANDBOX=true`); awaiting owner's live Merchant Store ID & Password
- [ ] `FR-O05` Live Bank Refund Execution — Proportional refund allocation & DB settlement verified; live bank refund API awaits live merchant keys
- [ ] `NFR-PR02` Formal Data Protection Sign-Off — Consent ledger (`policy_consent_events`) & Privacy/Terms routes live; requires formal legal counsel/owner sign-off

---

## 6. List 4: `🚀 Beyond SRS (Extra Features Built)`

### Card 14: `B1 — 4 Independent Admin Portals & Granular Staff RBAC`
**Label:** `Beyond-SRS`  
**Notes:** SRS had 3 admin roles; built **4 isolated portals** (`/super-admin-login`, `/company-admin-login`, `/branch-manager-login`, `/staff-login`) with host/surface isolation, `admin_branch_assignments` across 8 branches, and category-scoped staff permissions (`Support`, `Finance`, `Operations`, `HR`, `Technical`, `Marketing`).

### Card 15: `B2 — Hierarchical Admin Invitations & One-Time Bootstrap Lock`
**Label:** `Beyond-SRS`  
**Notes:** Chain-of-command invitations (`Super Admin -> Company Admin -> Branch Manager -> Staff`) with SHA-256 single-use expiring tokens, plus `system_bootstrap_state` permanently locking public primary Super Admin creation after initial setup.

### Card 16: `B3 — WebAuthn FIDO2 Passkeys, Step-Up MFA & Recovery Codes`
**Label:** `Beyond-SRS`  
**Notes:** Hardware-backed FIDO2 biometric passkeys (`@simplewebauthn`), 10-minute Step-Up MFA windows before sensitive finance/APK/governance actions, and single-use SHA-256 backup recovery codes.

### Card 17: `B4 — Double-Entry General Ledger (COA), Maker-Checker & QR PDFs`
**Label:** `Beyond-SRS`  
**Notes:** 12-account Double-Entry Chart of Accounts (`chart_of_accounts`, `journal_entries`, `journal_lines`), 11 sequential document counters, proportional `worker_refund_recovery_ledger`, dual-control `maker_user_id <> checker_user_id` approvals, and public QR-verifiable PDF receipts (`/verify/[token]`).

### Card 18: `B5 — Physical Job Completion OTP & Cash-on-Completion Ledger`
**Label:** `Beyond-SRS`  
**Notes:** 4-digit server-vaulted Arrival/Completion OTP (`service_request_otps`, 5-attempt / 15-min lockout) preventing premature escrow release, plus Cash-on-Completion 15% commission receivables (`worker_commission_ledger`) auto-deducted from future payouts.

### Card 19: `B6 — Signed APK Inspector, In-App OTA Updates & Launch Readiness Gate`
**Label:** `Beyond-SRS`  
**Notes:** TypeScript binary APK parser (`Zip/AXML/v1-v3` signatures) with SHA-256 cert pinning, GitHub Release auto-detection, 1-click staging/rollback, Flutter OTA update bridge, and live readiness telemetry (`/api/admin/releases/readiness`).

### Card 20: `B7 — Multi-Provider Email Failover Chain & Delivery Webhooks`
**Label:** `Beyond-SRS`  
**Notes:** Ordered `SMTP -> Brevo -> Resend` failover, CRLF/HTML sanitization, hourly rate limits, `email_delivery_logs`, and HMAC-verified delivery webhooks.

### Card 21: `B8 — Versioned Legal Policy Management & Consent Ledger`
**Label:** `Beyond-SRS`  
**Notes:** SHA-256 versioned Terms & Privacy (`legal_policy_documents`) + append-only user consent proof (`policy_consent_events`) in Flutter & Web.

### Card 22: `B9 — Live Community Requirement Feed & Competitive Bidding`
**Label:** `Beyond-SRS`  
**Notes:** Interactive Live Job Feed (`live_job_feed_screen.dart`, `post_bids`, `accept_requirement_bid` RPC) for real-time worker discovery and competitive proposals.

### Card 23: `B10 — Booking -> Chat -> Quote Negotiation -> Payment Gate (NEW Dec 20)`
**Label:** `Beyond-SRS`  
**Notes:** Added migration `20261220000001_booking_quotes_and_branch_resolution.sql` & full booking quote negotiation lifecycle (propose/counter/accept quote in chat before unlocking payment gate), negotiation `StatusBadge` variants, and automatic branch resolution.

### Card 24: `B11 — Desktop Loopback Google OAuth, Session Restore & macOS Build (NEW Dec 15–23)`
**Label:** `Beyond-SRS`  
**Notes:** Real localhost loopback Google OAuth (`/desktop-auth`) for Windows & Linux desktop without popups, revocable Supabase desktop session restore on cold restart, `active_mode` persistence across restarts, and macOS DMG release workflow.

### Card 25: `B12 — Offline Queue, Hardware Diagnostics, Radar Map & Bilingual EN/BN + Public Site`
**Label:** `Beyond-SRS`  
**Notes:** Idempotent offline write queue/replay, device hardware/network diagnostics, theme-aware raster tile radar map, real TCP offline detection, adaptive desktop/mobile layouts, full EN/BN localization, and SEO-ready public showcase website.

### Card 26: `B13 — 6 GitHub CI/CD Workflows & OS/Arch Auto-Detection Download Hub`
**Label:** `Beyond-SRS`  
**Notes:** `check-release-consistency.mjs` + 6 workflows (CI, Android APK+AAB, Windows, Linux, iOS, macOS) + direct website download streaming with automatic OS/CPU architecture detection.

---

## 7. List 5: `📋 Future Backlog (SRS Sec 6.2)`

### Card 27: `SRS Section 6.2 Planned Future Enhancements (Not in V1.0.0)`
**Label:** `Future-Roadmap`  
**Checklist:**
- [ ] ML-based Worker Matching & Workforce Optimization (currently deterministic rule-based)
- [ ] ML Price & Duration Forecasting (currently advisory AI text + `commission_rules`)
- [ ] Demand Prediction & Fraud Detection ML (currently live DB counts + manual audit logs)
- [ ] LMS Learning, Training & Certification Courses (currently workers upload existing certs)
- [ ] International Expansion & Multi-Currency (currently strictly BDT & `+880`)
- [ ] Public Apple App Store `.ipa` Distribution (requires Apple Developer Program credentials)
