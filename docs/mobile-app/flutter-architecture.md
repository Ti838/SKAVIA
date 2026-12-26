# Flutter app

One codebase builds Android, iOS, Windows, Linux, macOS and web. Android, Windows and Linux builds are released today.

## Layers

| Folder | Contents |
| --- | --- |
| `lib/app/` | Start-up (`bootstrap.dart`), routes, light and dark themes |
| `lib/core/` | Network and offline queue, local storage, language, location, notifications, presence |
| `lib/shared/` | Widgets, dialogs, empty, error and loading states, motion |
| `lib/features/<name>/` | `data/` reads and writes, `domain/` rules and models, `presentation/` screens and widgets |

## Features

| Feature | Contents |
| --- | --- |
| `authentication` | Start screen, sign-up, sign-in, Google, codes, role choice |
| `navigation` | Main frame, bottom bar, side rail on wide screens |
| `customer` | Home, services, requirements, booking, job feed |
| `worker` | Home, requests, active job, schedule, earnings, profile |
| `team_project` | Projects, teams, tasks, milestones |
| `matching` | Ranking of workers for a requirement |
| `billing` | Checkout, invoices, transactions |
| `chat` | Conversations and attachments |
| `notifications` | Notification list and push messages |
| `reviews` | Reviews, complaints, support |
| `profile` | Account, addresses, identity check, privacy, saved workers |
| `ai_assistant` | Help with describing a requirement |
| `app_update` | Update check, download, checksum, install |
| `diagnostics` | Device and network checks the person starts |
| `legal` | Terms, privacy and consent history |
| `admin` | Locked admin routes |

## Conventions

- **Large screens** are split by concern. The main file holds the state class and `build`. Files next to it (`<screen>_<concern>.dart`) hold mixins through `part`.
- **Text** is written in both languages with `context.pick(en, bn)`, or `pickText` where there is no context. The choice is saved on the device.
- **Colours** come from `context.skavia` so that light and dark themes both work.
- **Wide screens:** from 760 pixels the bottom bar becomes a side rail.
- **Text size:** layouts must work at 320 pixels wide and at 2× text.

## Offline and realtime

`NetworkConnectivityService` watches the connection. Changes that can safely wait go into `OfflineSyncQueueManager` and are replayed when the connection returns. Bookings, chat, notifications and presence update through Supabase Realtime.

## Notifications

The database adds a row to `notifications`, and a trigger calls the push function. The app plays one of four sounds: message, new job, finished job, general. Sounds and vibration can be turned off in the app.

## Updates

The app asks `/api/public/app-update` for the newest published version. It downloads the APK, compares the SHA-256 checksum and opens the Android installer. An update is optional unless the release was published as mandatory.

## Local storage

Preferences and session details are kept with `shared_preferences`. Firebase stores its own sign-in tokens. Passwords and identity numbers are not stored.
