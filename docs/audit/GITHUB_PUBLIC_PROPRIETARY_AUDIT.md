# SKAVIA — GitHub Public Proprietary Repository Audit

**Repository:** `https://github.com/Ti838/SKAVIA.git` (`Ti838/SKAVIA`)
**Confirmed Business Model:** Public visibility for portfolio/transparency; **PROPRIETARY (NOT open-source)**.

## 1. Verified GitHub & Working Tree Audit Findings
1. **Visibility & Collaborators:** `visibility: PUBLIC`; collaborators verified via `gh api`: `Ti838` (`admin`) and `Rakib-96` (`write`). Preserved untouched per policy.
2. **Branch Protection Gap:** `main` branch protection returned `HTTP 404` (`rulesets = []`). Direct pushes without PR reviews are currently unrestricted. **Action recorded in [GITHUB_ACCESS_CONTROL.md](file:///D:/SKAVIA/docs/organization/GITHUB_ACCESS_CONTROL.md).**
3. **Root `LICENSE` Preservation & Notice Conflict:** Root [`LICENSE`](file:///D:/SKAVIA/LICENSE) currently retains its pre-existing MIT notice verbatim (NOT overwritten without owner authorization). Contradictory `"switch repo to PRIVATE"` statements in `LICENSE_REVIEW_DRAFT.md`, `PROPRIETARY_GOVERNANCE_NOTE.md`, `ORGANIZATION_PROFILE.md`, and `SECURITY_AUDIT.md` were reconciled to the **Public Proprietary** policy in Phase E.
4. **Tracked Secrets Hygiene:** `git ls-files` verified zero tracked `.env`, `admin-web/.env.local`, `android/key.properties`, or `android/*.jks` keystore files. However, `.gitleaksignore` suppresses historical commit fingerprints in `lib/app/config/app_config.dart:52` and `admin-web/.env.example:27`, which require credential rotation by the repository owner (`@Ti838`).

## 2. Governance Deliverables Created / Updated
- [PROPRIETARY_PUBLIC_REPOSITORY.md](file:///D:/SKAVIA/docs/legal/PROPRIETARY_PUBLIC_REPOSITORY.md)
- [COPYRIGHT_AND_OWNERSHIP.md](file:///D:/SKAVIA/docs/legal/COPYRIGHT_AND_OWNERSHIP.md)
- [PUBLIC_REPOSITORY_SECURITY_AUDIT.md](file:///D:/SKAVIA/docs/security/PUBLIC_REPOSITORY_SECURITY_AUDIT.md)
- [GITHUB_ACCESS_CONTROL.md](file:///D:/SKAVIA/docs/organization/GITHUB_ACCESS_CONTROL.md)
- [LICENSE_REVIEW_DRAFT.md](file:///D:/SKAVIA/docs/legal/LICENSE_REVIEW_DRAFT.md)
- [PROPRIETARY_GOVERNANCE_NOTE.md](file:///D:/SKAVIA/docs/organization/PROPRIETARY_GOVERNANCE_NOTE.md)
