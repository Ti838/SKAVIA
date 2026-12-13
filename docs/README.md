# SKAVIA Engineering and Operations Documentation

This index separates current operating guidance from historical audits and drafts. Production claims must be supported by dated evidence in the production register.

## Current launch controls

- [Production launch readiness](readiness/PRODUCTION_LAUNCH_READINESS.md) — current repository-backed assessment and release gates.
- [Production evidence register](readiness/PRODUCTION_EVIDENCE_REGISTER.md) — what is present, unknown, or still needs proof.
- [Security and compliance matrix](readiness/SECURITY_AND_COMPLIANCE_MATRIX.md) — applicable law to confirm, standards, and certification/attestation status.
- [Production launch checklist](deployment/PRODUCTION_CHECKLIST.md) — accountable pre-launch gates.
- [Production deployment control](deployment/PRODUCTION_DEPLOYMENT.md) — controlled deploy and rollback practices.
- [Android release procedure](deployment/android-release.md) — GitHub Actions APK workflow and separate Play submission.
- [iOS release procedure](deployment/ios-release.md) — Apple signing, TestFlight and App Store evidence.
- [Production release/evidence diagram](diagrams/production-release-and-control-evidence.mmd) — configured workflow vs. unverified external steps.

## Architecture, backend and operations

- [Project & module architecture](architecture/PROJECT_ARCHITECTURE.md) — complete module map across Flutter, Admin Web, Public Website & Supabase.
- [Codebase structure & naming guide](maintenance/CODEBASE_STRUCTURE.md)
- [Brand and design guidelines](branding/BRAND_GUIDELINES.md)
- [Database schema architecture](database/SCHEMA_ARCHITECTURE.md) — check its migration/table counts against the current schema before relying on them.
- [API and Edge Functions reference](api/API_REFERENCE.md)
- [Security and access control](security/SECURITY_ARCHITECTURE.md)
- [Storage architecture](storage/STORAGE_ARCHITECTURE.md)
- [Business workflows](workflows/BUSINESS_WORKFLOWS.md)
- [External integrations](integrations/EXTERNAL_INTEGRATIONS.md)
- [Operations runbook](operations/OPERATIONS_RUNBOOK.md)

## Legal and governance drafts

- [Terms and privacy alignment draft](legal/TERMS_AND_PRIVACY_ALIGNMENT.md)
- [License review draft](legal/LICENSE_REVIEW_DRAFT.md)
- [Organization profile](organization/ORGANIZATION_PROFILE.md)
- [Ownership and contributors](organization/OWNERSHIP_AND_CONTRIBUTORS.md)

Draft legal documents are not signed counsel advice or final user-facing policy.

## Audits and verification records

The files under audit/ include point-in-time reviews. Read their date and evidence scope; historical statements about live deployment, tests, remote migrations or production readiness are superseded by the current readiness documents unless supported by newer evidence.

- [Current evidence register](readiness/PRODUCTION_EVIDENCE_REGISTER.md)
- [Security and compliance matrix](readiness/SECURITY_AND_COMPLIANCE_MATRIX.md)
- [Feature completion matrix](audit/FEATURE_COMPLETION_MATRIX.md)
- [Security audit](audit/SECURITY_AUDIT.md)
- [Database audit](audit/DATABASE_AUDIT.md)
- [Integration audit](audit/INTEGRATION_AUDIT.md)
- [Historical readiness report](audit/FINAL_PRODUCTION_READINESS_REPORT.md)

## Diagrams

Editable Mermaid diagrams are stored in diagrams/. They are source documents and should be checked against the current implementation before use as evidence.

- [System context](diagrams/system-context.mmd)
- [Component diagram](diagrams/component-diagram.mmd)
- [Authentication flow](diagrams/authentication-flow.mmd)
- [Database ER diagram](diagrams/database-er-diagram.mmd)
- [Deployment diagram](diagrams/deployment-diagram.mmd)
- [Production release and evidence](diagrams/production-release-and-control-evidence.mmd)
- [Production workflow](diagrams/workflow-production-ci-pipeline.mmd)
- [Refund and reconciliation workflow](diagrams/workflow-dispute-refund-reconciliation.mmd)
- [Worker payout maker-checker](diagrams/sequence-payout-maker-checker.mmd)
- [Realtime chat and push](diagrams/sequence-realtime-chat-fcm.mmd)
