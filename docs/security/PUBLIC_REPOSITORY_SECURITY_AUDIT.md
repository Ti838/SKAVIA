# SKAVIA — Public Repository Security Audit

## 1. Purpose
Because `Ti838/SKAVIA` is intentionally operated as a **PUBLIC** repository, zero secrets, service-role credentials, keystores, signing passwords, Firebase admin JSONs, or personal contact leaks may reside in tracked source or commit history.

## 2. Working Tree & `.gitignore` Verification (Observed)
| Asset / File | Git Tracked (`git ls-files`) | Protection Rule | Status |
|---|---|---|---|
| `.env` & `admin-web/.env.local` | Not tracked | `.gitignore` | Clean |
| `android/key.properties` | Not tracked | `.gitignore` | Clean |
| `android/*.jks` / `*.keystore` | Not tracked | `.gitignore` | Clean |
| `*.firebase-adminsdk-*.json` | Not tracked | `.gitignore` | Clean |
| `create-sslcommerz-session/index.ts` | Tracked | Personal Gmail/phone fallback removed in Phase E | Clean |
| `admin-web/src/server/config/env.ts` & `email.ts` | Tracked | Personal Gmail SMTP/Resend fallback removed in Phase E | Clean |

## 3. Historical Commit & `.gitleaksignore` Findings (Requires Owner Rotation)
Inspection of `.gitleaksignore` and repository configuration identified historical exposure/ignore markers that cannot be resolved solely by working-tree edits:
1. `huggingface-access-token` fingerprint referencing `lib/app/config/app_config.dart:52` in commit history (`aeea8ff3...`).
2. `generic-api-key` fingerprint referencing `admin-web/.env.example:27` in commit history (`9b878e6a...`).
3. Personal Gmail contact (`timonbiswas33@gmail.com`) remains in git commit history and public support constants where configured by the owner.

**Required Owner Actions (Outside Automated Scope):**
- Revoke/rotate any historical Hugging Face, Groq, OpenRouter, Supabase, SSLCommerz, or SMTP keys ever present in past commits.
- Enable GitHub Secret Scanning + Push Protection on `Ti838/SKAVIA` (Repository Settings -> Code security and analysis).
- Maintain `FIREBASE_SERVICE_ACCOUNT_JSON`, `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `ADMIN_SESSION_SECRET`, `SUPABASE_SERVICE_ROLE_KEY`, and `SMS_*` tokens exclusively in Supabase Secrets, Vercel Environment Variables, and GitHub Actions Secrets.
