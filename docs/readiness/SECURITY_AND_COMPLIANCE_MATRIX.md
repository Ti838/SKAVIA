# Security and Compliance Matrix

**Review date:** 10 December 2026
**Purpose:** Map launch obligations and recognized engineering baselines to evidence SKAVIA should maintain. This is not a legal opinion, audit, certification, or attestation.

## Legal and contractual requirements to confirm

| Area | Relevance | Required action | Current evidence |
|---|---|---|---|
| Bangladesh personal data protection | The official statute database lists the Personal Data Protection Act, 2026 (Act No. 63 of 2026). Scope, current rules, commencement/transitional provisions, controller/processor duties, rights and transfers must be confirmed against SKAVIA's actual data flows. | Bangladesh privacy counsel maps data and roles; confirms current authoritative text/rules; approves notice, legal basis/consent, rights handling, retention, processors, transfers and breach response. | No counsel opinion or completed assessment found. |
| Bangladesh cyber security | The official statute database lists the Cyber Security Act, 2026 (Act No. 81 of 2026) and Cyber Security (Amendment) Act, 2026 (Act No. 99 of 2026). Applicability depends on the service and current rules. | Local counsel confirms current text and any registration, reporting, preservation or operational requirements applicable to SKAVIA. | No counsel opinion or regulator correspondence found. |
| Payments and card data | PCI scope depends on where card data is captured, processed, stored, transmitted and whether the hosted/redirect payment flow meets acquirer criteria. | Ask SSLCommerz/acquiring bank to assign the exact merchant scope and validation route, such as applicable SAQ/AOC or ROC/AOC. Document service-provider responsibilities. | No PCI validation record or acquirer scope letter found. |
| Consumer, worker, tax and marketplace rules | SKAVIA connects consumers, workers, organizations and payments/payouts. Licensing, tax, withholding, worker status and consumer obligations depend on legal form and actual operations. | Bangladesh counsel and tax/accounting advisers approve entity, worker terms, fees/refunds, invoicing, registrations, withholding, payouts and complaint route. | Draft policy text exists; no signed opinion found. |

## Standards and assurance options

| Standard/framework | Purpose | Certificate/attestation? | SKAVIA status |
|---|---|---|---|
| PCI DSS 4.0.1 | Payment account-data security and validation requirements | Merchant validation follows the acquirer-assigned route; not a generic app certificate | No SAQ, AOC, ROC, QSA report or acceptance letter found |
| ISO/IEC 27001:2022 plus Amendment 1:2024 | Organization-level Information Security Management System requirements | Independent certification can be pursued through a certification body; ISO itself does not issue certificates | No ISMS audit or certificate evidence found |
| ISO/IEC 27701 | Privacy Information Management System requirements/guidance | Certification availability and edition depend on current scheme/certifier | Optional until counsel/customer/market scope is known; no assessment found |
| OWASP ASVS 5.0 | Verifiable web/API security requirements | Engineering verification baseline, not a certification | No requirement-level assessment found |
| OWASP MASVS, MASTG v2 and MASWE | Mobile security controls, testing guidance and weakness taxonomy | Engineering verification resources, not a certificate | No mobile threat model or assessment found |
| WCAG 2.2 AA | Web content accessibility target | Assessed through the WCAG conformance model; not an ISO certificate | No conformance report found |
| ISO/IEC 40500:2025 | ISO publication of WCAG 2.2 | Standard publication, not a SKAVIA certificate | Use an applicable accessibility target after legal/customer requirements are checked |
| NIST CSF 2.0 | Voluntary cybersecurity risk-management framework | Not a certification | No current profile or mapped risk register found |
| SOC 2 | AICPA Trust Services Criteria attestation over a defined system boundary | Independent CPA attestation report; not a certification | No report found; pursue only if customers/market require it |
| ISO/IEC 42001:2023 | Organization-level AI management system requirements/guidance | Independent certification can be pursued through a certification body | Optional and risk/contract driven; no assessment found |
| ISO 22301 / ISO 9001 | Business continuity / quality management | Independent organization-level certifications can be pursued | Optional unless law, contracts or risk assessment require them; none found |

## Claims and evidence rule

No certificate, independent security audit, PCI validation, SOC report, accessibility conformance report or regulator approval was found in this checkout. Do not claim “certified,” “compliant,” “audited,” or equivalent until the issuer, scope, covered systems, validity, exclusions and evidence are documented.

Referencing a standard or purchasing it does not make an organization conformant. Select controls based on legal scope, risk, payment-provider requirements and customer contracts.

## Primary references

- [Bangladesh official laws index](https://ictd.gov.bd/pages/laws)
- [Personal Data Protection Act, 2026](https://bdlaws.minlaw.gov.bd/act-details-1692.html?lang=en)
- [Cyber Security Act, 2026](https://bdlaws.minlaw.gov.bd/act-print-1710.html)
- [Cyber Security (Amendment) Act, 2026, Act No. 99](https://bdlaws.minlaw.gov.bd/act-1728.html?lang=en)
- [PCI DSS 4.0.1 publication](https://blog.pcisecuritystandards.org/just-published-pci-dss-v4-0-1)
- [PCI SSC on merchants that outsource all payment processing](https://www.pcisecuritystandards.org/faqs/does-pci-dss-apply-to-merchants-who-outsource-all-payment-processing-operations-and-never-store-process-or-transmit-cardholder-data/)
- [ISO/IEC 27001:2022/Amd 1:2024](https://www.iso.org/standard/88435.html)
- [ISO: it does not conduct certification or issue certificates](https://www.iso.org/contact-iso.html)
- [ISO/IEC 27701](https://www.iso.org/standard/27701.html)
- [OWASP ASVS 5.0](https://asvs.owasp.org/)
- [OWASP Mobile Application Security](https://mas.owasp.org/MASVS/)
- [OWASP MASTG and MASWE updates](https://mas.owasp.org/news/archive/2026/)
- [W3C WCAG 2.2](https://www.w3.org/TR/wcag22/)
- [ISO/IEC 40500:2025](https://www.iso.org/standard/91029.html)
- [NIST Cybersecurity Framework 2.0](https://www.nist.gov/cyberframework)
- [AICPA SOC suite](https://www.aicpa-cima.com/resources/landing/system-and-organization-controls-soc-suite-of-services)
- [Google Play target API requirements](https://developer.android.com/google/play/requirements/target-sdk)

Recheck official references before legal advice, audit, contract or store submission.
