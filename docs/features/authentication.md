# Feature: Authentication & Onboarding

## 1. Overview

The `authentication` module contains the following source-level flows. Provider-console settings and real production sign-in must be verified separately:
- **Cloud OTP:** 6-digit numeric OTP generated through a server-side HMAC-SHA256 challenge and delivered through configured email or SMS providers, followed by Firebase authentication.
- **Google Sign-In:** Flutter and administrator web clients use Firebase Google authentication; the mobile identity sync function mirrors accepted identity data into Supabase.
- **Email & Password Authentication:** Standard direct credentials sign-up and sign-in.
- **Terms & Privacy Consent:** Explicit opt-in checkbox before account creation (`AuthTermsCheckbox`).
- **Dynamic Role Selection:** Interactive role picker with explanatory feature cards for Customer, Specialist (Worker), and Business Client.
- **Delivery Channel Awareness:** Informs users in real-time whether the OTP was dispatched via Email or SMS, with built-in 30-second cooldown and 5-minute expiry timers.

---

## 2. Component Decomposition

- `LoginScreen` (`lib/features/authentication/presentation/screens/login_screen.dart`): Primary entrance with Phone, Email, and Google authentication tabs.
- `PhoneLoginForm` (`lib/features/authentication/presentation/widgets/phone_login_form.dart`): Form accepting a Bangladesh mobile number with optional email delivery input.
- `RegisterScreen` (`lib/features/authentication/presentation/screens/register_screen.dart`): User registration with name, phone, and password inputs (`RegistrationFormFields`).
- `OtpVerificationScreen` (`lib/features/authentication/presentation/screens/otp_verification_screen.dart`): 6-digit pin input with auto-paste, resend countdown timer, and dynamic delivery badge (Email vs SMS).
- `RoleSelectionScreen` (`lib/features/authentication/presentation/screens/role_selection_screen.dart`): Role cards for Customer, Specialist (Worker), and Business Client.
- `AuthRemoteDataSource` (`lib/features/authentication/data/datasources/auth_remote_datasource.dart`): Central orchestrator connecting client Flutter code with the SKAVIA Cloud OTP API, Firebase Auth, and Supabase PostgreSQL.
- `AuthController` (`lib/features/authentication/presentation/controllers/auth_controller.dart`): State controller managing loading states, error handling, OTP session IDs, and active session teardown.

## Google Sign-In production checks

The Flutter client passes the checked-in Google web OAuth client ID as `serverClientId` on native platforms. The web administrator client uses Firebase `GoogleAuthProvider`. A matching code path does not prove that the Firebase/Google Cloud projects are configured or that production sign-in succeeds.

Before announcing Google Sign-In as live, verify in the actual Firebase project:

1. Google is enabled under Firebase Authentication sign-in providers, and the OAuth consent configuration has the correct app name, support email, audience, and publishing state.
2. Every production web host is in Firebase Authentication's authorized domains; popup sign-in and the return URL work on that host.
3. Android package name and the installed/release signing certificate SHA-1/SHA-256 fingerprints match the Firebase Android app registration. Include the CI signing certificate used by the APK distributed to users.
4. The configured web OAuth client ID matches the intended Firebase/Google Cloud project and the ID used by `AuthRemoteDataSource`.
5. A real production-account sign-in succeeds on the website and a signed Android build, then the `sync-firebase-auth` path produces the expected Supabase identity without duplicating the account.

No Firebase Console or Google Cloud Console configuration is embedded in the repository, and no real account handshake is evidenced by this source review. Keep provider secrets out of Git; record only project IDs, client IDs, test date, build, and observed result in the private release evidence.

---

## 3. Server-Side Identity Engine (`admin-web/`)

- `/api/public/auth/phone/send-otp`: Generates HMAC-SHA256 challenge, rate-limits requests, and dispatches OTP via Mailjet SMTP or SMS provider.
- `/api/public/auth/phone/verify-otp`: Validates 6-digit code against HMAC hash, guards against brute-force (max 5 attempts), and derives Firebase bridge credentials.
- `/api/public/auth/email/send-otp`: Standalone email OTP dispatch endpoint.
- `/api/public/auth/email/verify-otp`: Standalone email OTP verification endpoint.
- `/api/admin/invitations`: Super Admin invitation issuance with 32-byte cryptographic single-use tokens and Mailjet invitation email dispatch.
- `/api/public/invitations/verify`: Validates token hash, status, and expiry before displaying onboarding screen.
- `/api/public/invitations/activate`: Cryptographically binds Firebase ID token identity to the invited email, provisioning the `admin_profiles` record.
