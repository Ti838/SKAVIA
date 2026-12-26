# DRAFT — SKAVIA Privacy Policy (`SKV-LEGAL-PRIVACY`)

> [!CAUTION]
> **DRAFT ONLY — REQUIRES AUTHORIZED OWNER AND QUALIFIED LEGAL COUNSEL APPROVAL BEFORE PUBLISHING.**  
> Once reviewed and approved, publish cleanly in `Super Admin → Legal Policies (/legal-policies)` so `/privacy` and the mobile app present the signed version.

---

**Policy Code:** `SKV-LEGAL-PRIVACY`  
**Version:** `1.0.0-draft`  
**Jurisdiction:** Bangladesh  
**Status:** Draft (Pending Owner & Legal Review)

## 1. Who We Are
SKAVIA operates a service discovery and skilled workforce platform across eight operational specialization branches (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`), connecting Individual Customers, Individual Workers, Business Clients, and Organizations through the SKAVIA mobile application and internal operations portals.

## 2. Information We Collect
Depending on your role and how you interact with SKAVIA:
- **Account & Authentication Data:** Full name, email address, phone number (where provided), Firebase Authentication identifiers, session logs, and device notification tokens (`fcm_tokens`).
- **Profile & Onboarding Details:** Selected user role, saved service addresses, worker skills, hourly/expected rates, service zones, availability schedules, and portfolio uploads.
- **Verification Documents:** For specialist and business verification workflows, submitted National ID (NID) numbers, document uploads, and certification files stored in private access-controlled buckets (`user-profiles` and verification storage). *Note: Automated third-party government NID API feeds are not enabled; verification is manually reviewed by authorized administrators.*
- **Service, Project & Communication Data:** Service requests, proposals/quotations, milestones, task updates, service/project/support chat messages, file attachments, complaints, and ratings/reviews.
- **Transaction & Settlement Records:** Payment transaction references, gateway status (`SSLCommerz`), invoices, official receipts, worker earnings, payout requests, credit notes, and dispute records. Card/mobile financial credentials entered during checkout are handled on the payment gateway side and are not stored as raw card secrets by SKAVIA.
- **Device Telemetry (Optional):** Hardware, permission health, and network benchmark checks triggered explicitly by user consent inside Device Diagnostics.

## 3. How We Use Information
We process your data exclusively to:
1. Authenticate accounts securely, enforce role and branch access boundaries, and maintain session integrity.
2. Match service requests and project requirements with relevant specialists and teams.
3. Facilitate service/project/support messaging and push notifications.
4. Process checkout verification, split fee accounting (**15%** platform fee, **85%** specialist share, **0%** customer surcharge), and manual specialist payout disbursements.
5. Moderate disputes, investigate support tickets, maintain audit logs, and protect against unauthorized access or fraud.

## 4. AI Assistance Scope
SKAVIA provides AI assistance for service/project requirement structuring, skill suggestions, and contextual guidance via server-side providers. Personal secrets are excluded from model prompts where applicable, and AI outputs never independently authorize payments, escrow release, or permission changes.

## 5. Data Sharing & Third-Party Processors
We share data strictly as needed with:
- **Authorized Marketplace Participants:** Contact details and service location are disclosed to assigned specialists/clients after acceptance/assignment rules apply.
- **Infrastructure & Providers:** Authentication & push messaging (`Firebase`), database & access-controlled file storage (`Supabase`), transactional email delivery, and payment processing (`SSLCommerz`).

## 6. Security Controls
All data flows operate over HTTPS/TLS with server-side RBAC/ABAC authorization, PostgreSQL Row-Level Security (RLS), arrival handshake OTP verification (`verify_job_otp_and_release_escrow`), Maker-Checker approval separation for financial settlements, and immutable security audit logs.

## 7. Data Retention, Account Deletion & User Rights
You may inspect and update your profile, withdraw notifications permission, request account deletion directly inside the SKAVIA mobile app (Account Management / Privacy & Security), or submit complaints and privacy inquiries through in-app support or `[INSERT VERIFIED COMPANY SUPPORT EMAIL]`. Financial receipts, credit notes, and statutory audit logs may be retained as required under applicable accounting and legal obligations.