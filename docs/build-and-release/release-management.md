# Release management

## Version numbers

`X.Y.Z+BUILD`, for example `1.0.5+9`.

- `Z` for fixes, `Y` for new features, `X` for changes that break older versions.
- `BUILD` always goes up. The app compares this number to find updates.
- The tag is `vX.Y.Z`.
- The website has its own version in `admin-web/package.json` and is live as soon as `main` is deployed.

## Two steps

1. **GitHub release:** the workflow builds the files. People are not told.
2. **Portal:** the Super Admin publishes the version. The website and the app offer it from that moment.

The portal reads the APK's package name, version, checksum and certificate, and refuses a file with a different certificate or a lower build number.

## Optional or mandatory

An optional update can be postponed. A mandatory update, or a build below the minimum supported number, blocks the app until it is updated. Use it only for security problems or when the old version cannot work.

## When something is wrong

Suspend the release in the portal, or publish the previous one again. Android does not install a lower build number over a higher one, so people who already updated need a new version with a higher number.

## Rules for published releases

- Do not replace a file in a published release. Its checksum is stored in the portal. Make a new version.
- Do not delete a release that the portal still points to.
- Write the notes for people who use the app, and keep `CHANGELOG.md` in step.
