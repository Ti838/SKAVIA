# Coding standards

## Everywhere

- One file has one job. Split a file when it covers several concerns, not to reach a number of lines.
- No placeholder screens, invented data or silent failures. Show an empty state or a clear error.
- Text for people is plain, and exists in English and Bengali.
- Fix the cause of a warning. Do not switch the rule off.
- A bug fix comes with a test that fails without it.

## Names

| Kind | Style | Example |
| --- | --- | --- |
| Dart file | snake_case | `booking_timeline_screen.dart` |
| React component | PascalCase | `FinanceScreen.tsx` |
| Hook or module | kebab-case | `use-finance.ts` |
| Migration | time and purpose | `20261227000005_push_every_notification.sql` |
| Edge function | kebab-case | `send-push-notification` |
| Document | kebab-case | `roles-and-permissions.md` |

## Flutter

- Screens do not call Supabase directly when the feature has a data source.
- A feature does not import another feature's private widgets. Shared parts move to `shared/`.
- Dispose controllers, timers and subscriptions. Check `mounted` after waiting.
- Use `dart format lib test`.

## TypeScript

- Strict types. No `any`.
- Check input with a Zod schema.
- Anything in `src/server` must not be imported by browser code.
- Wrap admin handlers in `withAdminRoute` with the narrowest permission.

## Dependencies

Prefer the standard library or an existing package. Before adding one, check its licence, size and upkeep, and add it to [third-party licences](third-party-licenses.md). Run `npm audit` after changing web packages.

## Git

Branch names: `feat/…`, `fix/…`, `refactor/…`, `docs/…`. Commit messages say what changed for the reader. Changes reach `main` through a pull request.
