# DRAFT — Terms of Service & Privacy Alignment (Requires Legal Confirmation)

> [!CAUTION]
> **DRAFT ONLY — REQUIRES OWNER & LEGAL COUNSEL SIGN-OFF.**

## Verified Technical Behavior vs. Policy Claims
To guarantee zero misrepresentation in user-facing legal copy:
1. **Commission & Payout Terms:** Platform fee is **15%**, specialist payout allocation is **85%**, and payout disbursement currently operates as **manual admin settlement verification** (`AUTO_PAYOUT_UNCONFIGURED` in `payout-adapter.ts`).
2. **Verification Claims:** Onboarding collects NID and submitted verification certificates under private storage (`verification-documents` / `user-profiles`). Automated government NID API integration and third-party police-clearance feeds are **not** connected and have been removed from UI promises.
3. **Dispute & Escrow Handling:** Payments settled through `verify-sslcommerz-ipn` are held before completion release and subject to branch-scoped admin dispute moderation and Maker-Checker refund approvals.
4. **Data Deletion & Support Contact:** Unverified `@skavia.com` emails and unconfigured `16524` hotlines were replaced with `timonbiswas33@gmail.com` and in-app complaint routes (`AppRoutes.submitComplaint`).
