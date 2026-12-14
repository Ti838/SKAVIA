# Industry Research — Skilled Workforce, Admin & Protected-Payment Platforms

## 1. Service Marketplace Trust & Completion Controls
Industry research across hyperlocal managed service marketplaces (Urban Company, Thumbtack, TaskRabbit patterns) highlights four primary trust failures and their proven mitigations:
1. **Unverified Worker Onboarding:** High upfront friction loses supply, while unverified supply breaks marketplace safety. Proven mitigation: split identity/category onboarding from gated background/NID verification with transparent progress state.
2. **Pre-Payment & Ghosting Anxiety:** Customers fear paying before delivery; workers fear completing work without payment. Proven mitigation: gateway-backed protected payments (`EscrowHeld`) with milestone release and dual-confirmation handoffs.
3. **Premature / Disputed Job Completion:** Verbal "done" claims trigger support chargebacks. Proven mitigation: server-verified physical arrival/completion proof (4-digit Job OTP + photo/milestone evidence).
4. **Off-Platform Leakage:** Workers and clients bypass portals unless in-app dispute protection, receipts, and ratings depend on verified platform checkout.

## 2. Enterprise Operational & Financial Portals
Research across Stripe, Wise, Zendesk, and Linear operational models establishes:
- **Dense Tabular Financial Accountability:** Monospace currency alignment, strict state-only color pills, and dual-control maker-checker workflows prevent accidental or fraudulent disbursements.
- **Contextual Support Splitting:** Keeping internal escalation notes separated from customer messages while linking complaints directly to underlying booking/payment references speeds resolution without leaking internal audits.
- **Strict Role & Branch Isolation:** Operational staff access must derive from explicit permission grants (`permissions`) rather than job-title labels alone.
