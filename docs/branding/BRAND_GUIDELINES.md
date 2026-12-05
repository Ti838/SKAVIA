# SKAVIA Brand & Design System Guidelines

## Brand Anchor
- **Name:** `SKAVIA`
- **Tagline:** `Every Skill. Every Opportunity.`
- **Platform Fee Model:** `85% Specialist Payout` / `15% Platform Governance Fee` / `0% Customer Surcharge`
- **Web App Package / Map UA Identifier:** `com.example.skavia` (matching Android `applicationId` & Firebase `google-services.json`)

## Synchronized Color Tokens (Flutter & Next.js)
| Token Role | Light Mode | Dark Mode |
| :--- | :--- | :--- |
| Primary Royal Brand | `#003399` | `#4C86F0` / `#3898EC` |
| Operational Teal | `#0F766E` | `#15E7CA` / `#25C9B3` |
| Canvas Background | `#F8FAFC` | `#070A11` |
| Surface / Card | `#FFFFFF` | `#0E1424` |
| Subtle Surface / Input | `#F1F5F9` | `#141C30` |
| Border Outline | `#E2E8F0` | `#192338` |

## Platform Manifests Verified
- `android/app/src/main/AndroidManifest.xml`: `android:label="SKAVIA"`
- `ios/Runner/Info.plist`: `CFBundleDisplayName` / `CFBundleName` = `SKAVIA`
- `web/index.html` & `web/manifest.json`: `SKAVIA`, theme/background `#003399`
