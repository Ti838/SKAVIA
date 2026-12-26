# System architecture

```mermaid
flowchart LR
  App[Flutter app] -->|sign-in| FB[Firebase Auth]
  Site[Website and portals<br/>Next.js on Vercel] -->|sign-in| FB
  App -->|data, realtime, files| SB[(Supabase<br/>PostgreSQL, Storage)]
  App -->|codes, updates, documents| Site
  Site -->|service role| SB
  App --> EF[Edge functions]
  EF --> SB
  EF --> SSL[SSLCommerz]
  EF --> AI[AI providers]
  SB -->|new notification| EF
  EF --> FCM[Firebase Cloud Messaging] --> App
```

## Parts

| Part | Technology | Responsibility |
| --- | --- | --- |
| App | Flutter 3.47, Dart 3.13 | Everything customers, workers and businesses do |
| Website and portals | Next.js 15, React 19, TypeScript | Public pages, admin portals, staff portal, server API |
| Database | PostgreSQL 17 on Supabase | 114 tables, row-level security, business rules in functions |
| Edge functions | Deno on Supabase | Payments, push notifications, AI help, sign-in sync |
| Identity | Firebase Auth | One user ID across the app, the website and the database |
| Hosting | Vercel | Deploys the website from `main` |

## Rules that shape the design

1. **The database decides.** The app is not trusted. Row-level security and database functions enforce who may read or change a record.
2. **Money moves on the server.** A payment counts only after the server confirms it with SSLCommerz.
3. **Admin work happens on the web.** Admin routes in the app stay locked and send people to the portal.
4. **Actions leave a trace.** Admin changes are written to an audit log that cannot be edited.

## Following one booking

1. The app calls `create_booking_request`.
2. The database checks the request, stores it and adds a notification.
3. A trigger calls `send-push-notification`, which reaches the worker's phone.
4. The worker accepts or sends a quote. The customer pays online or chooses cash.
5. The customer checks the work and shares the code. `verify_job_otp_and_release_escrow` completes the job.

[Business workflows](business-workflows.md) covers this in more detail. Source files for larger diagrams are in [`docs/diagrams`](../diagrams).
