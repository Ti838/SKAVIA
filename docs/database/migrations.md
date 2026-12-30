# Database migrations

There are 66 migrations. They run in the order of their names.

## Rules

1. Never edit, rename or delete a migration that has been applied. Add a new one.
2. Name it `YYYYMMDDHHMMSS_what_it_does.sql`, later than the newest file.
3. Write it so that running it twice does no harm: `IF NOT EXISTS`, `CREATE OR REPLACE`.
4. Turn on row-level security for each new table and add its policies in the same file.
5. Set `search_path` on every `SECURITY DEFINER` function, and revoke `EXECUTE` from people who should not call it.
6. Do not add a second way to join two tables, such as another foreign key to `users` or a table whose primary key is two foreign keys. The API then refuses the join. Run `node scripts/check-live-joins.cjs` after each change to the live database.
7. Never put accounts, sample people or secrets in a migration or in `seed.sql`.

## Add a migration

1. Create the file and write the change.
2. Run the web tests. They check the migration chain and row-level security.
3. Compare with the live project: `npx supabase migration list --linked`.
4. Make sure a recent backup exists.
5. Apply it: `npx supabase db push --linked`.
6. Deploy code that needs the change after the change is live.

There is no automatic rollback. To undo a change, write a new migration that reverses it.

## Files

| Version | Change |
| --- | --- |
| `20261204000001` | extensions and helpers |
| `20261204000002` | identity roles and sessions |
| `20261204000003` | branches and service catalog |
| `20261204000004` | admin governance |
| `20261204000005` | organizations and profiles |
| `20261204000006` | requirements feed and matching |
| `20261204000007` | bookings projects teams and milestones |
| `20261204000008` | messaging notifications reviews and disputes |
| `20261204000009` | finance escrow ledger and payouts |
| `20261204000010` | releases webhooks and jobs |
| `20261204000011` | functions and triggers |
| `20261204000012` | indexes and rls policies |
| `20261204000013` | storage buckets and policies |
| `20261204000014` | storage feed read and trigger hardening |
| `20261204000015` | fix sr protect trigger security invoker |
| `20261204000016` | break rls mutual recursion |
| `20261204000017` | production completeness and security hardening |
| `20261205000018` | chat scoping and review integrity |
| `20261205000019` | security hotfixes receipts and ticketing |
| `20261205000020` | internal departments staff recruitment hr |
| `20261205000021` | comprehensive security and settlement fixes |
| `20261205000022` | internal workspace assignments |
| `20261205000023` | review submission integrity |
| `20261205000024` | proportional refund recovery |
| `20261205000025` | versioned legal policy consent |
| `20261211000001` | verified service publication |
| `20261212000001` | admin invitation hierarchy |
| `20261212000002` | staff categories and permissions |
| `20261212000003` | refund custom commission shares |
| `20261212000004` | custom commission cash messages |
| `20261212000005` | security advisor hardening |
| `20261212000006` | admin invitation lifecycle hardening |
| `20261212000007` | admin failed invites unique scope |
| `20261212000008` | worker profile public read hardening |
| `20261212000009` | reversible archive controls |
| `20261213000001` | financial ecosystem ledger documents and bootstrap |
| `20261213000002` | multi platform app releases |
| `20261214000001` | fix rpc db lint integrity |
| `20261220000001` | booking quotes and branch resolution |
| `20261223000001` | dashboard metrics and search rpcs |
| `20261223000002` | user presence and privacy |
| `20261224000001` | ai conversations and messages |
| `20261226000001` | protect certificate and kyc review fields |
| `20261227000001` | reschedule saved workers and blocks |
| `20261227000002` | fix inactive field guards |
| `20261227000003` | guard new organizations |
| `20261227000004` | cancel while payment is due |
| `20261227000005` | push every notification |
| `20261228000001` | categories for every branch |
| `20261228000002` | one link between workers and users |
| `20261229000001` | organization security and project access |
| `20261229000002` | organization invitations and role rpcs |
| `20261229000003` | allow organization active mode |
| `20261229000004` | single direct conversation per pair |
| `20261229000005` | restore complete user onboarding for app |
| `20261229000006` | open company desk conversation rpc |
| `20261230000002` | booking payment rules |
| `20261230000003` | organization flow |
| `20261230000004` | payout and team split |
| `20261231000001` | portal fixes |
| `20261231000002` | team project fixes |
| `20261231000003` | app fixes |
| `20261231000004` | commission and placeholder |
| `20261231000005` | no duplicate requests |
| `20261231000006` | role journey fixes |
| `20261231000007` | company desk thread |

`seed.sql` adds roles, permissions, branches, categories and the 15% rule. `scripts/reset_test_data.sql` clears a **test** database and refuses to run unless a session setting allows it.
