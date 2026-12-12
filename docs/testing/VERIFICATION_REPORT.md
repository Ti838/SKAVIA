# SKAVIA Verification Report

## Production checks

- The Vercel deployment for application commit
  `2b8bc83fbcfc3870c1bffeb706199054ac955db1` completed successfully.
- Production `/api/health` returned `status: ok` and
  `checks.database: ok`.
- The commit-specific Vercel deployment URL redirects unauthenticated requests
  to Vercel SSO. The protection behavior was verified, but the Vercel project
  settings were not directly inspected.
- Supabase migrations `20261212000006`,
  `20261212000007_admin_failed_invites_unique_scope.sql`, and
  `20261212000008_worker_profile_public_read_hardening.sql` are recorded.
- The failed-invitation-aware unique index is active, and a production
  read-only check found zero duplicate email groups among open invitations.
- The production branch inventory remains eight active codes:
  `AGRI`, `BIZ`, `CONS`, `DIGI`, `EVNT`, `HOME`, `LOGI`, and `TECH`.
- Anonymous `SELECT` on `worker_profiles` is denied. Anonymous `SELECT` on
  `marketplace_public_profiles` and `published_services` remains granted for
  public directory and service-catalog use.
- The Supabase performance advisor reported no issues.
- The security advisor continues to report two ERROR-level
  security-definer-view findings (`marketplace_public_profiles` and
  `published_services`) and 32 WARN-level authenticated-executable
  security-definer-function findings. A source-derived review identified 33
  authenticated-executable `SECURITY DEFINER` RPCs, so the production warning
  count could not be fully reconciled. No concrete exploitable RPC
  authorization issue was found in that review. The two view projections are
  documented and intentionally preserve the limited active-profile/public-
  service behavior.
- A route-by-route review covered 59 Admin API routes and found four
  medium-severity authorization/authentication gaps. Commit `2b8bc83`
  addresses branch scoping for finance exports and contact-inquiry updates,
  rejects stale Firebase authentication for step-up, and requires step-up
  before passkey enrollment.
- Five-sample production smoke timings were 0.489–1.881 s for `/` (median
  0.748 s) and 1.035–1.938 s for `/api/health` (median 1.062 s). These
  measurements are not a load test or an SLO benchmark.
- After that deployment, production `/api/health` returned HTTP 200 with
  `status: ok` and `checks.database: ok`.

## Local verification

- Admin Web typecheck: passed.
- Admin Web ESLint: passed with zero warnings.
- Admin Web Vitest: 21 files and 106 tests passed.
- Admin Web production build: passed; 92 routes/pages generated.
- Admin Web Playwright: 12 desktop/mobile executions passed, covering the four portal login entries and unauthenticated workspace redirects.
- Portal UI: shared theme/language controls, separate role-specific login routes without a portal chooser, responsive Staff/HR login and workspace, Bengali localization, and local font assets were manually inspected. At 390px viewport width, the Staff login had no horizontal overflow.
- Local Firebase configuration is unavailable; real login and MFA flows were not exercised.
- Flutter static analysis: no issues found.
- Flutter tests: 232 passed.

The local Playwright server does not have public Supabase configuration. The
E2E suite therefore verifies the documented unavailable-policy state on
`/privacy` and `/terms`; it does not verify published legal-policy content.
Production health was checked separately.

## Pending validation and owner input

1. Perform an end-to-end invitation email/activation test only in the
   confirmed isolated staging environment and after verifying email delivery
   is sandboxed. The staging URL and delivery mode have not been confirmed;
   no production test email has been sent.
2. Perform live finance/escrow/support workflow checks only in that isolated
   environment. Automated authorization tests do not replace workflow checks.
3. Reconcile the production security-advisor count (32 warnings) with the
   source-derived RPC set (33 authenticated-executable `SECURITY DEFINER`
   functions), and continue tracking the two documented view findings.
