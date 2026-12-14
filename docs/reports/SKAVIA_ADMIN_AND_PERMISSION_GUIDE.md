# SKAVIA V1.0.0 — Admin Operations & Permission Governance Guide

**Product Scope:** Four strictly separated Web Portals (`admin-web`) | **Security:** HMAC Session + Role/Branch ABAC + Step-Up WebAuthn/TOTP MFA

---

## 1. Portal Hierarchy & Four Independent Portals

SKAVIA enforces strict separation across four operational tiers:
**Primary Super Admin** → **Company Admin** → **Branch Manager** → **Staff**

| Portal | Login Route | Surface Key | Operational Scope & Restrictions |
|---|---|---|---|
| **1. Primary Super Admin** | `/super-admin-login` | `superadmin` | Exclusive owner access: Company Admin invitations, Multi-Platform App Releases & Signing Pin, Security Incidents, System Settings, Audit Logs, Launch Readiness Panel, Global Financial Override. |
| **2. Company Admin** | `/company-admin-login` | `admin` | Company-wide branch oversight, Branch Manager invitations, KYC approvals, services catalog, HR & finance operations (`primarySuperAdminOnly` routes return `403`). |
| **3. Branch Manager** | `/branch-manager-login` | `admin` | Restricted strictly to branches mapped in `admin_branch_assignments`. Can invite/manage branch Staff and manage branch bookings, teams, workers, expenses & tickets. Cross-branch access blocked server-side (`403`) & by RLS. |
| **4. Staff Portal** | `/staff-login` | `staff-portal` (`/staff`, `/hr`) | Category-scoped internal team portal (Customer Support, Finance & Accounts, Operations, HR & Recruitment, Technical Support, Marketing). Permissions derived strictly from granular `permissions` & `staff_permission_assignments` — never by category title alone. |

---

## 2. Cryptographic Invitation Chain & Onboarding

1. Inviter holds authority only one tier downward (`admin.invite` / `staff.invite` validated against caller role and branch scope).
2. System creates an invitation with a high-entropy token stored exclusively as a **SHA-256 hash**, 24-hour default TTL (`ADMIN_INVITE_TTL_HOURS`, max 168h), single-use nonce, and unique active-scope index (`20261212000007`).
3. Email dispatches through failover chain (`SMTP -> Brevo -> Resend`) containing the one-time activation link (`/activate` or `/staff-activate`).
4. Invitee authenticates via Firebase Auth matching the invited email; backend executes atomic activation RPC (`activate_staff_invitation` / admin acceptance trigger) setting explicit `roles`, `permissions`, `admin_branch_assignments`, and `audit_logs` without trusting client parameters.

---

## 3. RBAC / ABAC Permission Model (`48` Permissions, `12` Roles)

Key enforcement invariants verified in `admin-web/tests/unit/rbac-abac.test.ts` and `admin-api-security.test.ts`:
- **Never Trust Client Claims:** Every API handler wraps requests in `withAdminRoute` (`admin-web/src/server/http/guard.ts`), validating the HMAC `skavia_admin_session` cookie, active `user_sessions` row, `admin_profiles.permission_version`, portal surface match, required `permission`, and branch overlap.
- **Step-Up MFA Gate:** Critical mutations (`/api/admin/admins/*`, `/api/admin/releases/*/action`, `/api/admin/finance/payouts/*/settle`, `/api/admin/finance/refunds/*/reconcile`, `/api/admin/security/settings`) require active `step_up_expires_at > NOW()` (WebAuthn Passkey or Firebase TOTP/re-auth or single-use recovery code).
- **Maker-Checker Dual Control:** Finance payout settlement, refund reconciliation, and commission rule changes prohibit self-approval (`maker_user_id <> checker_user_id`).

---

## 4. Owner Pre-Launch Operational Sequence in Admin Portal

1. Sign in via `/super-admin-login` (`tmarlT1I0EZ0qtFq53vDGPHst1m1`).
2. Navigate to `/settings` -> enroll hardware/biometric **WebAuthn Passkey** and generate offline **Recovery Codes**.
3. Confirm Firebase Auth Console retains only the verified Primary Super Admin account (remove remaining 4 test accounts in Firebase Console -> Authentication -> Users).
4. Open `/releases` -> **`Launch Readiness & Platforms`** tab to audit live status of Database, Email, Payment (`SSLCommerz`), SMS, Domain, Signing Pin, and Multi-Platform workflows.
5. Invite initial Company Admin (`/admins`) and Branch Managers across operational hubs before opening public worker/customer registration.
6. Switch **Legal Policies** (`/legal-policies`) after qualified counsel review and update company VAT BIN once issued (`tax_configurations`).
