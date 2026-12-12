# SKAVIA Production Launch Readiness

> **Historical snapshot:** This page predates the 12 December end-to-end review and contains older release and migration facts. Use [End-to-End Production Review](END_TO_END_PRODUCTION_REVIEW.md) for current evidence and rollout order.

**Review date:** 12 December 2026

**Decision:** Hold full customer launch. The Android artifact exists and this checkout has fresh local Admin Web verification, but Super Admin publication, new Admin/HR schema rollout, physical-device checks, provider transaction validation, recovery evidence, and independent assurance remain open.

## Current verification

- GitHub Actions run [48742574755](https://github.com/Ti838/SKAVIA/actions/runs/48742574755) passed and created signed universal Android release [v1.0.12](https://github.com/Ti838/SKAVIA/releases/tag/v1.0.12), build `2012`, package `com.example.skavia`. APK SHA-256: `8d4e8e1348c585ca89754208d6e7a5e9fe4d63c75ba8148edad2c73baa22fea8`.
- The production [app-update API](https://skavia-bd.vercel.app/api/public/app-update?platform=android&channel=stable&build=2009&version=1.0.9) returned HTTP 200 on 11 December but still reports published stable version `1.0.6+7`. GitHub upload does not publish the release registry. Super Admin must inspect and publish `1.0.12+2012` before the website or existing app will offer it.
- Production aggregate checks show `0` open service requirements and `0` available specialist profiles. The Feed and map must therefore show genuine empty states until real work and approved specialist profiles exist. No demo records were inserted.
- A separate aggregate check on 10 December recorded 2 users, 2 customer profiles, 5 sessions, 71 audit logs, 6 releases, and 117 release events. Those counts mean the database is not empty even though the marketplace counts above are zero. No individual production records were read.
- Supabase migration history through `20261205000025` and the five changed Edge Function deployments were verified in the earlier provider check. The GitHub Android artifact `v1.0.12` did not change database schema; the current checkout adds two Admin/HR migrations which are not deployed.
- On 12 December, the local Admin Web suite passed 101/101 tests; TypeScript typecheck, ESLint, and optimized Next.js production build passed. The build generated 86 static pages. These results cover the current checkout only; no Vercel deployment or production source SHA was verified.
- The current checkout adds migrations `20261212000001` and `20261212000002` for admin invitation workspaces and employee-category/permission records. They have only received source-level review; they have not been applied or tested against local, staging, or production Supabase.
- Admin portal login entry points now include `/super-admin-login`, `/company-admin-login`, and `/branch-manager-login`; the Branch Manager home route checks that role on the server. The portals still share the AdminShell structure and authentication implementation.
- Dart analysis for the changed map, authentication, Feed, and catalog files reports no issues. The GitHub release workflow compiled and signed the APK. Physical-device sign-in persistence, map rendering, and Feed behavior have not been exercised in this review.

## Fixes included in the Android source

- Wait for Firebase's restored sign-in state before the app selects its first route, then synchronize session claims before the authenticated app opens. This targets the repeated sign-in shown in the supplied screenshot; verify it on the installed build after publication.
- Keep Feed transport/session failures distinct from a real empty Feed. The production Feed still has no open requirements, so an empty state is expected when the connection succeeds.
- Replace unverified catalog prices/listings with database-backed published content. Unapproved service entries and prices must not be presented as customer offers.
- Replace CARTO's key-dependent map tiles with cached OpenFreeMap vector styles and a keyless, attributed OpenStreetMap fallback. The preview and full map use the same renderer. OpenFreeMap documents its public styles as requiring no API key; it is still an external public service without a SKAVIA uptime commitment ([OpenFreeMap quick start](https://openfreemap.org/quick_start/), [project documentation](https://github.com/hyperknot/openfreemap)). A failed map connection now exposes a retry action.
- Remove unsupported onboarding claims about guaranteed nationwide coverage, verified/online specialists, zero unauthorized entry, and escrow. Keep product claims tied to verifiable operations.

These changes improve the visible and client-side behavior. They do not create marketplace inventory, verify a physical device, or prove that an external service, payment provider, or account configuration is operational.

## Production status by area

| Area | Evidence | Current status |
|---|---|---|
| Web and public API | Production Vercel health/distribution routes returned HTTP 200 in earlier provider checks; local current checkout passed build/typecheck/tests | Reachable previously; local source changes are not deployed; authenticated workflows, rollback and production source SHA still need evidence |
| Supabase | Migrations through `20261205000025` and five changed function deployments were checked earlier; two additive Admin/HR migrations are now in the local checkout | New migrations have not been applied; backup/restore evidence and staging validation remain required |
| Authentication | Firebase restore ordering and claims synchronization are addressed in source | Real device/browser login, Google provider configuration, and session persistence after restart still require verification |
| Feed and map | Honest loading/error/empty behavior; no active request/profile rows in the checked aggregate | Real results appear only when valid production records exist; map also depends on internet and external tile services |
| Service catalog | Only approved published database content and approved public prices should be exposed | Do not advertise a service or fixed price until an administrator publishes verified data |
| Android build | Signed `1.0.12+2012` universal APK and checksum recorded above | GitHub release ready; Super Admin publication and physical-device upgrade/install checks are pending |
| Android identity | Source package ID is `com.example.skavia`; current published release record pins signer `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1` | Admin release inspector must confirm the new APK's signer matches before publication; Play Console identity also needs owner confirmation |
| Payments and refunds | SSLCommerz integration source and 15% / 85% / 0% model exist | Merchant activation, real callback/reconciliation, payouts, and full/partial refund transaction evidence are missing |
| Security, privacy, and recovery | Source and draft operational documents exist | Independent penetration test, incident exercise, legal review, managed backup/restore evidence, and access review remain open |
| Certifications | No in-scope ISO, SOC 2, PCI validation, or accessibility certificate/report was found in the checked repository | Do not claim a certification or conformance until an issuer/assessor provides evidence for the actual system and scope |
| iOS and app stores | Flutter iOS source exists | No signed iOS build, store review, or release evidence is verified |

## Required next steps

1. Review and commit the intended source changes. Confirm CI passes and record the source SHA before deployment.
2. Validate both new Admin/HR migrations in a non-production Supabase project. Establish a verified production backup and restore path before applying them to the live project; existing aggregate evidence shows production data exists.
3. Deploy compatible Admin Web code and apply the approved additive migrations. Smoke-test Super Admin → Company Admin → Branch Manager → Staff invitations, activation, branch scope, and permission revocation.
4. In Super Admin Release Management, import the detected GitHub `v1.0.12+2012` build. Review package ID, version/build, APK checksum, and the actual signing-certificate fingerprint. Publish to the intended stable channel only when the certificate matches the pinned production lineage.
5. Recheck the public app-update API and website download metadata. They must return `1.0.12+2012` and the APK checksum above. If not, users still receive the old published version.
6. Install the APK on a physical Android device. Sign in once, fully close and reopen the app, and confirm it restores the same account. Then check Feed loading/error/empty states, light/dark map tiles, retry behavior, and language switching.
7. Publish only real verified services, public prices, specialist profiles, and open requirements through authorized admin workflows. Do not seed illustrative customer-facing records to make screens look populated.
8. Confirm the legal entity, domain ownership, support operation, Android store identity, payment merchant status, and required privacy/consumer/tax obligations with the appropriate owners and advisers.
9. Complete provider sandbox/live transaction checks, refund idempotency/reconciliation, security assessment and retest, accessibility review, incident runbook, alert delivery, and signed go/no-go decision.

## Certification and launch claims

Do not add ISO, SOC 2, PCI, or WCAG certification language based on code, a workflow, or a self-assessment. Record issuer, scope, version, assessment period, exclusions, and evidence before making a claim. Payment integration code alone is not merchant activation or PCI validation.

Related references: [production evidence register](PRODUCTION_EVIDENCE_REGISTER.md), [security and compliance matrix](SECURITY_AND_COMPLIANCE_MATRIX.md), [production checklist](../deployment/PRODUCTION_CHECKLIST.md), [Android release pipeline](../operations/MOBILE_RELEASE_PIPELINE.md), and [release control diagram](../diagrams/production-release-and-control-evidence.mmd).
