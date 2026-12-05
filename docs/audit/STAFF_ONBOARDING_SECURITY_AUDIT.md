# SKAVIA — Staff Onboarding Security Audit

**Current Classification:** **NOT IMPLEMENTED** (Internal Staff onboarding does not exist yet; Admin onboarding via `admin_invitations` is **PARTIALLY IMPLEMENTED**).

## 1. Reusable Security Patterns vs. Current Admin-Invitation Defects That Must Be Fixed Before Staff Reuse
If SKAVIA adapts the existing `admin_invitations` cryptographic pattern (`crypto-tokens.ts` + `token_hash UNIQUE` + Firebase email binding + `audit_logs`) for Staff invitations, the following verified security defects **must be resolved first**:

1. **Non-Atomic Single-Use Activation Race (TOCTOU):** `invitations-store.ts:157-162` (`updateInvitationState`) filters only on `invitation_id` without a DB conditional status guard (`WHERE status IN ('Invited','Delivered','Opened')`), and `/api/public/invitations/activate` allows concurrent `'SetupInProgress'` races.
2. **Client-Side Role/Branch/Dept Anti-Tampering:** `admin_invitations` correctly persists `role_name`, `assigned_branch_ids`, and `permission_profile` server-side at creation time (not trusting browser values on `/activate`), **but fails to verify that `assigned_branch_ids` exist and are active in `public.branches`** at creation (`invitations-store.ts:77-94`).
3. **`PendingApproval` Expiry Masking Bug:** `hydrateInvitations()` (`invitations-store.ts:30-32`) marks `PendingApproval` invites as `Expired` after `expires_at`, blocking Super Admin final approval (`invitations/[id]/route.ts:61`).
4. **Missing Duplicate Invitation / Account Prevention:** Multiple live invitations can currently be generated for the same `lower(email)`.
5. **Email Verification Check:** `firebase-jwt.ts:61-66` does not inspect `payload.email_verified`; for strict onboarding, server verification should enforce verified mailbox ownership (plus avoid logging or returning raw invitation tokens once `EMAIL_PROVIDER` is configured).
6. **Employee Lifecycle State Machine Missing:** States `INVITED -> INVITATION_ACCEPTED -> ONBOARDING_PENDING -> ACTIVE -> ON_LEAVE -> SUSPENDED -> RESIGNED -> TERMINATED` with automatic `user_sessions` revocation on `SUSPENDED` / `RESIGNED` / `TERMINATED` do **not exist**.
