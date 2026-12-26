# Project overview

SKAVIA connects customers in Bangladesh with skilled workers. It has three parts that share one backend.

| Part | Location | Who uses it |
| --- | --- | --- |
| Mobile and desktop app | `lib/` (Flutter) | Customers, workers, businesses, team leaders |
| Public website | `admin-web/src/app/(public)` | Anyone |
| Admin and staff portals | `admin-web/src/app/(portal)`, `(staff-portal)` | Super Admin, Company Admin, Branch Manager, staff |

## What people can do

- **Customer:** find a service, post a requirement, book a worker, pay online or in cash, chat, reschedule, review, and complain.
- **Worker:** publish a profile, answer requests, send quotes, finish a job with the customer's code, and ask for payouts.
- **Business:** run projects with teams, tasks and milestones.
- **Admins and staff:** review workers, handle bookings, disputes, money, support, HR and app releases.

## Business rules

- SKAVIA keeps **15%** of the price. The worker or team receives **85%**. The customer pays **no extra fee**.
- The default lives in `commission_rules` in the database. A rule can be set for a branch or a category, and old bookings keep the rate they were made with.
- The customer gives the 4-digit completion code to the worker **after** checking the work. Entering it completes the job and releases the payment. After five wrong codes the server locks for 15 minutes.
- One admin asks for a payout or refund and a different admin approves it.
- The website and portals contain no AI features. AI helps only in the app, through the `analyze-requirement` function.

## Branches

| Code | Name |
| --- | --- |
| `TECH` | SKAVIA Technical |
| `HOME` | SKAVIA Home |
| `BIZ` | SKAVIA Business |
| `AGRI` | SKAVIA Agriculture |
| `LOGI` | SKAVIA Logistics |
| `DIGI` | SKAVIA Digital |
| `CONS` | SKAVIA Construction |
| `EVNT` | SKAVIA Events |

## Status of outside services

Online payment uses SSLCommerz, and live payments need an approved merchant account. SMS codes need an SMS provider. Worker payouts are sent by hand through a bank or mobile wallet and then recorded in the portal.
