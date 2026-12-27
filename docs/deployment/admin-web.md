# Deploy the website and portals

Vercel builds `admin-web` and deploys every push to `main`. The live address is https://skavia-bd.vercel.app. Merging to `main` is a production change.

The server runs in Tokyo (`hnd1`, set in `admin-web/vercel.json`) because the database is there. Another region makes every page slow.

## Before merging

1. The CI checks on the pull request pass.
2. New environment variables exist in Vercel.
3. Needed database changes are already live. See [database and functions](supabase.md).

## After merging

1. Wait until the deployment is ready in Vercel.
2. Open `/api/health`. It answers `"status":"ok"` when the database can be reached.
3. Open the home page, `/download` and one sign-in page.

## Go back

In Vercel, promote the previous deployment. Then revert the change on `main`, or the next push brings it back. Database changes are not reverted.

## Own domains

Point the domains to the project, then set `NEXT_PUBLIC_PUBLIC_HOST`, `NEXT_PUBLIC_SUPERADMIN_HOST`, `NEXT_PUBLIC_ADMIN_HOST` and `ADMIN_ALLOWED_ORIGIN`. Add the domains in Firebase Authentication. Passkeys belong to one domain, so admins must register them again after a change.
