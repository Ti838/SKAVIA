# Deploy the database and functions

Nothing here is automatic. Each command changes production.

## Database

```powershell
npx supabase link --project-ref <project-ref>
npx supabase migration list --linked
npx supabase db push --linked --dry-run
npx supabase db push --linked
```

Make a backup first. `node database/scripts/export-backup.mjs` writes a read-only snapshot of key tables. The free Supabase plan has no point-in-time recovery.

Apply the migration before the website or app version that needs it.

## Functions

```powershell
npx supabase functions deploy send-push-notification
npx supabase secrets list
```

`secrets list` shows names and digests, not values. After a change, check the function's log in the Supabase dashboard.

## Order for a change that touches everything

1. Migration
2. Edge functions
3. Website, by merging to `main`
4. App release

Older app versions stay in use for weeks. A migration must not break them.
