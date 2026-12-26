# Design system

**Name:** SKAVIA. **Line:** Every Skill. Every Opportunity.

## Where the values live

| Platform | Files |
| --- | --- |
| App | `lib/app/theme/`: `app_colors.dart`, `app_typography.dart`, `app_dimensions.dart`, `skavia_surface_tokens.dart` |
| Website and portals | `admin-web/src/app/globals.css` |

Change a colour there, never in a screen. `tests/unit/theme-contrast.test.ts` checks contrast on the website.

## Type

Plus Jakarta Sans for headings, Inter for text, Noto Sans Bengali for Bengali. All fonts ship with the app and the website.

## Principles

- Colours and the ribbon shape come from the logo.
- One main action per screen.
- Status is shown with a word as well as a colour.
- Touch targets are at least 48 pixels in the app.
- Both themes are complete. Neither is an afterthought.

## Motion

Short movements of about 160 to 240 ms that explain a change. When the device asks for reduced motion, `SakugaMotion.isReduced(context)` turns them off.

## Screen sizes

Phones use the bottom bar. From 760 pixels the app uses a side rail, with labels from 1120. Reading text stays in a limited width.
