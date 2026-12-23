# SKAVIA — Mobile Four-Role Completion Matrix

**Date:** 2026-12-23 | **Version:** `1.0.1+2`

| Role | Workflows & Screens | Backend / RPCs | Automated Status | Hardware / Live Status |
|---|---|---|---|---|
| **Customer** | Auth, Onboarding, Role Selection, 8 Branches (`CORP->BIZ`), AI Intake, Matching, Radar Map, Booking→Chat→Quote Negotiation→Escrow Checkout, 4-digit Arrival OTP, Review, Complaint, Support, Invoices, Privacy | `create_booking_request`, `booking_quotes`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`, `PresenceService` | **PASS** | **BLOCKED** (Live SSLCommerz & physical device) |
| **Worker** | Profile, Skills, Availability, Portfolio, NID Verification, Incoming Requests, Active Job, Arrival OTP Sheet, Live Wallet (`get_worker_wallet_summary`), Payouts (`request_worker_payout`), `15/85/0%` split, Presence (`Online/Away/Busy/DND/Offline` separate from `is_available`) | `worker_profiles`, `worker_skills`, `get_worker_wallet_summary`, `request_worker_payout`, `upsert_user_presence` | **PASS** | **BLOCKED** (Physical device) |
| **Business** | `AppRoleMode.enterprise`, Business Profile, Verification, Project Creation (`CreateProjectDialog`), Team Assembly, Bookings, Milestone Escrow, Invoices, Financial History | `organization_profiles`, `projects`, `teams`, `payments`, `invoices` | **PASS** | **BLOCKED** (Physical device) |
| **Team Leader** | Team Discovery, Team Roster, Member Management, Task Assignment (`assign_task_screen.dart`), Task Board (`task_board_screen.dart`), Progress Tracking, Chat, Presence | `teams`, `team_members`, `tasks`, `conversations`, `get_user_presence` | **PASS** | **BLOCKED** (Physical device) |
