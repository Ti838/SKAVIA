# Environment variables

Real values are never committed. [`admin-web/.env.example`](../../admin-web/.env.example) and [`.env.example`](../../.env.example) list the names. Production values are kept in Vercel, Supabase and GitHub settings.

## Website and portals (Vercel, or `admin-web/.env.local`)

Names that start with `NEXT_PUBLIC_` are sent to the browser. Everything else stays on the server.

| Name | Required | Purpose |
| --- | --- | --- |
| `NEXT_PUBLIC_FIREBASE_API_KEY`, `_AUTH_DOMAIN`, `_PROJECT_ID`, `_APP_ID` | Yes | Firebase sign-in in the browser |
| `SUPABASE_URL` | Yes | Database address |
| `SUPABASE_SERVICE_ROLE_KEY` | Yes | Full database access for the server. Secret |
| `ADMIN_SESSION_SECRET` | Yes | Signs admin sessions and one-time codes. Secret, at least 32 characters |
| `PRIMARY_SUPER_ADMIN_UID` | Yes | Firebase user ID of the owner account |
| `ADMIN_ALLOWED_ORIGIN` | Yes | Site address that may call the admin API |
| `ADMIN_REQUIRE_MFA`, `ADMIN_INVITE_TTL_HOURS` | No | Sign-in and invitation policy |
| `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY` | No | Public Supabase values |
| `NEXT_PUBLIC_PUBLIC_HOST`, `_SUPERADMIN_HOST`, `_ADMIN_HOST` | No | Set only when each portal has its own domain. `ADMIN_PORTAL_PUBLIC_HOST`, `ADMIN_PORTAL_SUPERADMIN_HOST` and `ADMIN_PORTAL_INTERNAL_HOST` are server-only alternatives |
| `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_IS_SANDBOX` | For payments | Refunds and payment checks. Secret |
| `WEBAUTHN_RP_ID`, `WEBAUTHN_ORIGIN` | No | Passkey domain, when it cannot be read from the request |
| `EMAIL_PROVIDER_PRIORITY`, `SMTP_*`, `RESEND_*`, `BREVO_*` | For email | See [email service](../architecture/email-service.md). Secret |
| `SMS_PROVIDER`, `BULKSMSBD_*`, `SSL_SMS_*`, `GREENWEB_TOKEN`, `SMS_WEBHOOK_*` | For SMS | One SMS provider. Secret |
| `SKAVIA_APK_SIGNING_CERT_SHA256` | No | Fingerprint that an uploaded APK must match |
| `GITHUB_RELEASES_REPO`, `GITHUB_TOKEN` | No | Finds new builds on GitHub. The token only raises the rate limit |
| `PAYOUT_DISBURSEMENT_MODE` | No | `manual_settlement` |
| `NEXT_PUBLIC_ANDROID_APK_URL`, `NEXT_PUBLIC_ANDROID_VERSION`, `NEXT_PUBLIC_IOS_APP_STORE_URL` | No | Download links used when no release is published in the portal |
| `SKAVIA_SUPPORT_EMAIL` | No | Contact address shown to people |
| `ADMIN_LOGS_EPOCH` | No | Hides audit entries older than this date |
| `SKAVIA_TEST_MODE`, `ALLOW_TEST_OTP_BYPASS` | Never in production | Local tests. The code ignores both when `NODE_ENV` is `production` |

## Supabase function secrets

Set with `npx supabase secrets set NAME=value`.

| Name | Used for |
| --- | --- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` | Provided by Supabase |
| `FIREBASE_PROJECT_ID` | Checking Firebase sign-in tokens |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Sending push notifications |
| `GROQ_API_KEY`, `GROQ_MODEL`, `OPENROUTER_API_KEY`, `OPENROUTER_MODEL`, `HUGGINGFACE_TOKEN` | AI help in the app, tried in this order |
| `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_IS_SANDBOX` | Payments |
| `ALLOWED_ORIGINS`, `SKAVIA_WEB_ORIGIN` | Browser origins and return addresses |

## App build values (`--dart-define`)

`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SKAVIA_WEB_ORIGIN`, `SKAVIA_RELEASE_CHANNEL`, `ENABLE_FIREBASE_SUPABASE_JWT`, `SSLCOMMERZ_IS_SANDBOX`, `SSLCOMMERZ_IPN_URL`.

Anything passed this way can be read from the installed app. Never pass a secret.

## Signing values

See [Android release](../build-and-release/android-release.md#signing).
