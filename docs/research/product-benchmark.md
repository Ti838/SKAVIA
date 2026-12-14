# SKAVIA Product Benchmark & Rejection Decisions

## Adopted Industrial Standards
1. **Strict 3-Product Separation:** Public marketing/download discovery website vs. unified Flutter operational app vs. 4 isolated Web Admin Portals (never duplicating customer operational dashboards onto the marketing site).
2. **Protected-Payment State Machine (`EscrowHeld` -> `Released` / `Disputed`):** Anchored to server-side gateway validation + physical arrival OTP / client milestone approval.
3. **Granular Staff Category Authorization:** Support, Finance, Operations, HR, Technical, and Marketing categories operate from one unified `/staff` workspace governed by explicit SQL permissions (`staff_permission_assignments`).
4. **System-Aware Multi-Platform Download Hub:** Matches browser OS, version, and CPU architecture (`/download`, `/#download`) to verified GitHub Release assets with SHA-256 checksums and honest hardware/signing warnings for Apple and legacy 32-bit platforms.

## Deliberately Rejected Patterns (Avoiding Feature Bloat & Compliance Risk)
- **Multi-Tenant SaaS Tenant Builder:** Rejected — SKAVIA operates as one unified Bangladesh company with 8 internal specialization branches (`HOME` through `EVNT`).
- **Permanent "Team Leader" Role Type:** Rejected — Team Leader is dynamically scoped per project (`team_members.is_team_leader`), avoiding privilege escalation across unrelated projects.
- **Client-Side AI Pricing Promises:** Rejected — AI remains strictly advisory (`estimated_budget: null`), preventing hallucinated quotes or binding financial commitments.
- **Fake "In-App Demo SMS OTP" Channel:** Rejected — Removed demo bypasses; unconfigured carrier keys fail cleanly with HTTP `503` while Email OTP works live.
- **Custodial Unregulated Wallet Balance:** Rejected — Platform avoids presenting internal software accounting credits as licensed deposit-taking; settlement aligns with SSLCommerz gateway acquiring & Trust-cum-Settlement rules.
