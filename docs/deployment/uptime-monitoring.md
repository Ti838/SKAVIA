# Web Availability Monitoring

## Health endpoint

`GET /api/health` returns HTTP 200 with `{"status":"ok","checks":{"database":"ok"}}` when the Next.js route can reach Supabase and query the `branches` table. It returns HTTP 503 with a generic unavailable result when configuration or the database check fails. It does not return secrets, database rows, or exception text.

The endpoint checks the deployed web route and a basic Supabase database query. It does not prove Google/Firebase sign-in, payment callbacks, Edge Function behavior, mobile push delivery, or the full customer journey. Monitor those with separate synthetic checks and provider alerts.

## UptimeRobot setup

Create an HTTP(s) monitor in the UptimeRobot account:

- URL: `https://skavia-bd.vercel.app/api/health`
- Method: GET
- Expected HTTP response: 200
- Interval: 5 minutes on the Free plan, subject to the account's current plan limits
- Alert contacts: add the actual operations owner and at least one backup recipient
- Also add a separate monitor for `https://skavia-bd.vercel.app/` so the public page is checked independently

After creating the monitors, trigger/observe one alert and recovery, record the monitor IDs and notification recipients in the private operations runbook, and confirm alerts reach the on-call owner.

## Important Vercel behavior

UptimeRobot is an availability monitor and alert channel. Do not use periodic requests as a promise that a Vercel Function will stay warm: Vercel Functions scale based on traffic and can scale to zero. A monitor ping may invoke the route but does not guarantee instance residency, latency, or availability of dependent providers.

This repository does not have access to the SKAVIA UptimeRobot account, so no monitor has been created from this code change. Monitor creation, alert recipients, and an observed alert/recovery remain operator evidence to record. UptimeRobot's current interval details are in its [monitoring interval guide](https://help.uptimerobot.com/en/articles/11360876-what-is-a-monitoring-interval-in-uptimerobot); Vercel documents [function scaling and lifecycle](https://vercel.com/docs/functions).
