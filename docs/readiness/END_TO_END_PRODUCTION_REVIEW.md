# SKAVIA End-to-End Production Review

**Review date:** 12 December 2026

**Environment:** Production Vercel project and linked Supabase project `mfsrvtvgjrwrwapkmlxg`

**Decision:** Hold the schema hardening rollout until Android `1.0.14+2014` is built and published as a mandatory release. This review does not certify launch readiness.

## Scope and evidence

This review covers the checked-out web, Flutter, database migration, public release, and deployment configuration. It uses public API responses and provider metadata; no customer records, secret values, or payment credentials were read. No production rows were deleted or changed during the review.

| Area | Verified evidence | Status |
|---|---|---|
| Web source | ESLint, TypeScript typecheck, and optimized Next.js build pass. Build prerenders 92 pages; six high-traffic public pages use 30-second ISR. | Local code passes; deployment of these edits is pending. |
| Web speed | Public release snapshots cache for 30 seconds. Publish, suspend, rollback, and archive actions invalidate that cache. | Implemented locally; confirm live route timings after deployment. |
| Mobile source | Targeted Dart analyzer reports no issues in the changed profile, NID, dashboard, and earnings files. | Source check passes; Android package build is pending GitHub Actions. |
| Current Android distribution | Production update/distribution APIs reported Android `1.0.13+2013`, signed with the pinned production certificate fingerprint; iOS is unpublished. | Live evidence predates this source update. |
| Supabase schema | Linked migration history is applied through `20261212000004`. Dry-run lists only `20261212000005_security_advisor_hardening.sql` as pending. | Migration has not been applied. The dry-run checks order only; it is not a PostgreSQL execution test. |
| Supabase functions | The earlier production check saw the auth sync, payment, AI, and push functions deployed. | Provider versions must be rechecked after rollout. |
| Payments | SSLCommerz sandbox store-creation email was supplied. Secret names are configured, but secret values/mode were not read and no transaction was run. | Sandbox/live merchant setup and callback verification remain unproven. |
| Sign-in persistence | Source waits for Firebase's restored auth state before routing. | Must be verified by force-closing and reopening the published app on a real phone. |
| Maps/feed | The app uses real Supabase data and OpenFreeMap fallback; the screenshots show no active specialists/posts and CARTO tiles without a key. | No device is attached; map credentials/tiles and live feed behavior remain unverified. |
| Certifications | No third-party certificate or audit evidence was supplied. | Do not claim ISO, PCI DSS, SOC 2, or other certification. |
| Monitoring | No UptimeRobot or equivalent probe was verified. | Availability alerting remains a manual operational setup. |

## Changes prepared

- Public home, about, branch, download, and service-catalog routes use 30-second ISR; public release metadata uses a shared 30-second cache.
- Release mutations invalidate the public release cache so a published or rolled-back release becomes visible without waiting for expiry.
- Mobile private profile reads now use `get_my_private_profile()`; booking phone access is scoped to accepted/in-progress requests and the counterpart's sharing preference.
- Migration `20261212000005` narrows client reads on `public.users`, introduces the private profile/contact RPCs, tightens membership helper RPCs, and hardens the advisor findings. It is a schema/permission change, not a data cleanup.
- The Android version is set to `1.0.14+2014`. The workflow builds only on a `v*.*.*` tag or manual dispatch; a successful GitHub Actions run and Super Admin publication are still required.

## Rollout map

```mermaid
flowchart LR
  Web[Customer and admin web] --> Vercel[Vercel pages and API]
  App[Android app] --> Vercel
  Vercel --> Supabase[Supabase Auth, Postgres, Edge Functions]
  Supabase --> Pay[SSLCommerz]
  Source[GitHub source tag] --> Actions[Signed Android build]
  Actions --> Registry[Super Admin release registry]
  Registry --> Update[Website download and app update API]
  Update --> App
```

## Required order

1. Push the reviewed source and confirm Vercel deploys the same commit.
2. Create the `v1.0.14` tag and wait for the signed APK build and checksum to complete successfully.
3. In Super Admin, inspect package ID, version/build, signer fingerprint, mandatory-update setting, and APK checksum; publish `1.0.14+2014` to stable.
4. Confirm the public distribution and update APIs return the published build. Existing users must receive the mandatory update before the client-column grants change.
5. Apply migration `20261212000005` without reset/seed/cleanup flags; recheck migration history, grants, RLS, and the security advisor.
6. On a physical Android device, verify sign-in survives force-close/reopen, profile/NID view, booking contact consent, chat, feed, map tiles, and mandatory update flow.
7. Verify SSLCommerz sandbox checkout, IPN validation, duplicate callback behavior, and refund reconciliation with documented test transactions before enabling live merchant keys.

## Remaining launch gates

- A clean tagged APK build, Super Admin publication, API metadata match, and actual install/upgrade verification.
- Production migration execution and post-migration checks; no production data cleanup is authorized by this report.
- Real device testing for authentication persistence, feed, map, profile, contact-sharing, and update flows.
- SSLCommerz transaction, callback, refund, and reconciliation verification; confirm whether credentials are sandbox or live without exposing their values.
- Uptime monitoring and alert routing.
- Legal review and evidence for any certification claim. An app can follow security controls without being certified.
