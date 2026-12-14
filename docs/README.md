# SKAVIA V1.0.0 — Master Documentation Index

**Baseline Release:** Flutter App `1.0.16+2016` | Web Platform `1.0.0` | Supabase Production `mfsrvtvgjrwrwapkmlxg` (38 Migrations, 5 Edge Functions)

---

## 1. Official V1.0.0 PDF & Markdown Deliverables (`docs/reports/`)

| Document Title | Formal PDF Deliverable | Editable Markdown Source | Audience |
|---|---|---|---|
| **SRS Compliance & Fulfillment Report** | [SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.pdf](reports/SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.pdf) | [SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.md](reports/SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.md) | Owner, Auditors, QA |
| **Beyond-SRS Additional Features Report** | [SKAVIA_BEYOND_SRS_ADDITIONAL_FEATURES_REPORT.pdf](reports/SKAVIA_BEYOND_SRS_ADDITIONAL_FEATURES_REPORT.pdf) | [SKAVIA_BEYOND_SRS_ADDITIONAL_FEATURES_REPORT.md](reports/SKAVIA_BEYOND_SRS_ADDITIONAL_FEATURES_REPORT.md) | Owner, Product, Engineering |
| **System Architecture Documentation** | [SKAVIA_SYSTEM_ARCHITECTURE_DOCUMENTATION.pdf](reports/SKAVIA_SYSTEM_ARCHITECTURE_DOCUMENTATION.pdf) | [SKAVIA_SYSTEM_ARCHITECTURE_DOCUMENTATION.md](reports/SKAVIA_SYSTEM_ARCHITECTURE_DOCUMENTATION.md) | Architects, Developers |
| **Database Architecture Documentation** | [SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.pdf](reports/SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.pdf) | [SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.md](reports/SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.md) | DBAs, Backend Engineers |
| **Admin & Permission Guide** | [SKAVIA_ADMIN_AND_PERMISSION_GUIDE.pdf](reports/SKAVIA_ADMIN_AND_PERMISSION_GUIDE.pdf) | [SKAVIA_ADMIN_AND_PERMISSION_GUIDE.md](reports/SKAVIA_ADMIN_AND_PERMISSION_GUIDE.md) | Owner, Super Admin, Staff |
| **Deployment & Release Guide** | [SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.pdf](reports/SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.pdf) | [SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.md](reports/SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.md) | DevOps, Release Managers |
| **Developer Documentation** | [SKAVIA_DEVELOPER_DOCUMENTATION.pdf](reports/SKAVIA_DEVELOPER_DOCUMENTATION.pdf) | [SKAVIA_DEVELOPER_DOCUMENTATION.md](reports/SKAVIA_DEVELOPER_DOCUMENTATION.md) | Mobile & Web Engineers |
| **Final Release Readiness Report** | [SKAVIA_FINAL_RELEASE_READINESS_REPORT.pdf](reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.pdf) | [SKAVIA_FINAL_RELEASE_READINESS_REPORT.md](reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md) | Company Owner, Executive Sign-Off |

*Note: Original approved baseline specification remains preserved unmodified at [`SKAVIA_SRS.pdf`](../SKAVIA_SRS.pdf).*

---

## 2. Core Technical & Operational Guides

- **Architecture & Structure:** [Project Architecture](architecture/PROJECT_ARCHITECTURE.md) · [Codebase Structure](maintenance/CODEBASE_STRUCTURE.md) · [Cleanup Log](maintenance/CLEANUP_AND_RESTRUCTURE_LOG.md) · [Portal Routing](architecture/PORTAL_ROUTING_ARCHITECTURE.md) · [Centralized Email](architecture/CENTRALIZED_EMAIL_SERVICE.md)
- **Backend & Database:** [Database Reference](backend/DATABASE.md) · [Migrations Guide](backend/MIGRATIONS.md) · [Storage Buckets](backend/STORAGE.md) · [API & Edge Functions](backend/API.md) · [Security Architecture](backend/SECURITY.md) · [Workflows](backend/WORKFLOWS.md) · [Database Catalog](../database/docs/MODULES_CATALOG.md) · [RLS Matrix](../database/security/RLS_AND_PRIVILEGES_MATRIX.md)
- **Financial & Ledger System:** [Financial Architecture](financial-system/FINANCIAL_ARCHITECTURE.md) · [Financial Ecosystem Report](financial-system/FINAL_FINANCIAL_ECOSYSTEM_DELIVERY_REPORT.md)
- **Deployment & Multi-Platform Releases:** [Production Checklist](deployment/PRODUCTION_CHECKLIST.md) · [Production Deployment](deployment/PRODUCTION_DEPLOYMENT.md) · [Android Release](deployment/android-release.md) · [iOS Release](deployment/ios-release.md) · [macOS & Apple](deployment/MACOS_AND_APPLE_MOBILE_SUPPORT.md) · [Windows Desktop](deployment/WINDOWS_DESKTOP_SUPPORT.md) · [Mobile Pipeline](operations/MOBILE_RELEASE_PIPELINE.md)
- **Synchronized Mermaid Diagrams (`docs/diagrams/`):** [System Context](diagrams/system-context.mmd) · [Component Diagram](diagrams/component-diagram.mmd) · [Authentication Flow](diagrams/authentication-flow.mmd) · [Database ER Diagram](diagrams/database-er-diagram.mmd) · [Deployment Diagram](diagrams/deployment-diagram.mmd) · [CI/CD Pipeline](diagrams/workflow-production-ci-pipeline.mmd) · [Release Control Evidence](diagrams/production-release-and-control-evidence.mmd) · [Escrow/Payout Maker-Checker](diagrams/sequence-payout-maker-checker.mmd) · [Refund & Reconciliation](diagrams/workflow-dispute-refund-reconciliation.mmd)
- **Industry Research & Benchmarks:** [Research Index](research/README.md) · [Competitor Matrix](research/competitor-analysis.md) · [Bangladesh Compliance](research/bangladesh-market-considerations.md) · [Feature Gap Analysis](research/feature-gap-analysis.md)
- **Governance & Legal Drafts:** [Organization Profile](organization/ORGANIZATION_PROFILE.md) · [Ownership & Contributors](organization/OWNERSHIP_AND_CONTRIBUTORS.md) · [Terms & Privacy Alignment](legal/TERMS_AND_PRIVACY_ALIGNMENT.md) · [Privacy Policy Draft](legal/PRIVACY_POLICY_DRAFT.md) · [Terms of Service Draft](legal/TERMS_OF_SERVICE_DRAFT.md)
