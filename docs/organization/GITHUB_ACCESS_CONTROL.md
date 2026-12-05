# SKAVIA — GitHub Access Control & Branch Protection Governance

## 1. Observed Live GitHub State (`Ti838/SKAVIA`)
Verified via authenticated `gh api` inspection during Phase A:
- **Repository:** `Ti838/SKAVIA` (`visibility: PUBLIC`)
- **Default Branch:** `main`
- **Collaborators & Permissions:**
  - `Ti838`: `admin` (Repository Owner)
  - `Rakib-96`: `write` (Core Collaborator)
- **`main` Branch Protection:** **NOT CONFIGURED** (`GET /repos/Ti838/SKAVIA/branches/main/protection` returned `HTTP 404`, `rulesets` = `[]`).

## 2. Recommended Owner Actions (`@Ti838`)
Without changing repository visibility (`PUBLIC` preserved) or team membership (`Ti838` + `Rakib-96` preserved), apply these GitHub repository settings explicitly in the GitHub UI or via authorized admin CLI:

1. **Enable Branch Protection / Ruleset on `main`:**
   - Require pull request before merging (`1` approving review from `@Ti838` or `@Rakib-96`).
   - Dismiss stale pull request approvals when new commits are pushed.
   - Require status checks to pass before merging (`build-android-release` / CI unit test + build workflow).
   - Restrict force-pushes and branch deletion on `main`.
2. **Enable Security Features for Public Repositories:**
   - Dependabot alerts & security updates.
   - Secret scanning & Push protection.
   - CodeQL / workflow least-privilege `GITHUB_TOKEN` (`contents: read` unless publishing releases).
3. **Restrict Workflow Secret Access:**
   - Keep `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `SUPABASE_ACCESS_TOKEN`, and `FIREBASE_*` scoped to protected deployment environments/secrets so unapproved fork PRs cannot read secrets.
