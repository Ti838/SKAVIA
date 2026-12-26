# Troubleshooting

## App

**"App not installed" when updating.** The installed app was signed with another key, for example a debug build. Remove it and install the release. Data that was not saved to the account is lost.

**The release build stops with "Release signing config is missing".** Add `android/key.properties`. See [signing](../build-and-release/android-release.md#signing).

**No push notifications.** Check notification permission, battery saving for SKAVIA, and that the phone has Google services. Then read the log of `send-push-notification` in Supabase. A 401 means the hook secret in the database and the function differ.

**Google sign-in fails on Android.** The SHA-1 and SHA-256 of the signing key must be registered in Firebase, and `google-services.json` must be current.

**A list is empty but should not be.** A row-level security policy probably refused the rows. Check that the person has the right role and that the query filters by their ID.

**Yellow and black stripes in a layout.** Text in a `Row` needs `Flexible` or `Expanded`.

## Website and portals

**A 503 answer.** A required variable is missing or the database cannot be reached. Open `/api/health` and the Vercel log.

**The portal keeps asking for a passkey.** The confirmation lasts 10 minutes. Passkeys work only on the domain where they were registered.

**An invited admin is refused with Google.** The Google address must be exactly the invited one, and the invitation must be activated.

**A new build does not show up under App releases.** The workflow run was not published, or GitHub's rate limit was reached. Set `GITHUB_TOKEN` to raise the limit.

**The website still offers the old version.** The version must be published in the portal. The public data is cached for a short time.

## Tests

**A web test times out when everything runs together.** Run the file alone: `npx vitest run tests/unit/<file>`. If it passes, the computer was overloaded.

**Playwright cannot start.** Run `npm run build` and `npx playwright install chromium` first.
