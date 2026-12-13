# DRAFT — SKAVIA Terms & Conditions (`SKV-LEGAL-TERMS`)

> [!CAUTION]
> **DRAFT ONLY — REQUIRES AUTHORIZED OWNER AND QUALIFIED LEGAL COUNSEL APPROVAL BEFORE PUBLISHING.**  
> Once reviewed and approved, publish cleanly in `Super Admin → Legal Policies (/legal-policies)` so `/terms` and the mobile app present the signed version.

---

**Policy Code:** `SKV-LEGAL-TERMS`  
**Version:** `1.0.0-draft`  
**Jurisdiction:** Bangladesh  
**Status:** Draft (Pending Owner & Legal Review)

## 1. Platform Scope
SKAVIA provides mobile applications (`com.example.skavia`) for customers, workers, business clients, and organizations alongside internal administration portals. The public website provides company information and app discovery only.

## 2. Accounts, Roles & Onboarding
- Users must provide accurate registration details and maintain account confidentiality.
- Admin and Staff accounts (`Super Admin`, `Company Admin`, `Branch Manager`, `Staff`) are strictly invitation-only via verified one-time links (`Admin Invitation Hierarchy`). Public admin registration is prohibited.
- `Team Leader` is a project-specific responsibility assigned to an eligible specialist, not an administrative role.
- SKAVIA reserves the right to suspend accounts violating safety, verification, or lawful-use standards.

## 3. Service Requests, Proposals & Arrival Verification
- Customers and Business/Organization Clients may submit service/project requests and select specialist quotations or assigned teams.
- On-site service execution utilizes a cryptographically verified arrival handshake OTP vaulted in PostgreSQL with attempt rate limits to record physical arrival prior to completion confirmation.

## 4. Payments, Platform Commission & Payouts
- **Pricing & Commission Model:** Unless overridden by an explicit approved branch/category rule recorded on the booking, SKAVIA applies a **15%** platform service fee deducted from the specialist allocation (**85%** specialist share) with **0%** customer surcharge added on top of agreed pricing.
- **Payment Settlement:** Payments initiated through the checkout flow are validated server-side via payment gateway webhooks/verification (`SSLCommerz`).
- **Protected Funds & Releases:** Customer payments are held prior to completion confirmation and branch-scoped dispute resolution.
- **Worker Withdrawals:** Specialist payout disbursements currently operate through authorized Maker-Checker financial approval and manual settlement verification recorded with external transfer references (`MFS/Bank`).

## 5. Disputes, Cancellations & Refunds
- Either party may raise a booking dispute with supporting details.
- Authorized administrators review evidence and record dispute resolutions; approved refunds queue through dual-control Maker-Checker approval and are processed against the gateway transaction record, generating auditable credit notes where settled.

## 6. Acceptable Use & AI Disclaimers
- Users may not circumvent platform payment flows, falsify verification documents, abuse messaging/ticketing, or attempt unauthorized API/branch access.
- AI suggestions assist with requirement structuring and guidance only and do not form binding quotes, financial approvals, or legal guarantees.

## 7. Governing Law & Support
These terms are intended to be governed by the laws of Bangladesh, subject to final legal review of corporate entity registration details (`[INSERT REGISTERED COMPANY LEGAL NAME]`), address (`[INSERT REGISTERED OFFICE ADDRESS]`), and official support contact (`01779976858` / `[INSERT VERIFIED SUPPORT EMAIL]`).