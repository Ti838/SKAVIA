# Operations

## Daily

- **Verifications:** open documents, then approve or reject.
- **Disputes and Support:** answer open items.
- **Finance:** a second admin approves waiting payouts and refunds.
- **Security:** look at new incidents.

## Payouts

1. An admin asks for the payout.
2. A different admin approves it with a passkey.
3. Someone sends the money by bank or mobile wallet.
4. The reference number is recorded in **Finance**, which settles the payout.

SKAVIA does not send money by itself.

## Reconciliation

**Finance → Reconcile** compares payments, the 15% fee, worker earnings, payouts and refunds for the branches the admin can see. Look into every difference before paying anyone.

## An admin leaves

Suspend the account under **Admins**. This ends their sessions. Revoke open invitations too.

## An account may be stolen

1. End its sessions under **Security**.
2. Suspend it.
3. Read its entries in the audit log.
4. Record an incident.
5. If a server secret may have leaked, change it in Vercel or Supabase and redeploy.

## Owner account

Keep the recovery codes offline and register passkeys on two devices.

## Monitoring

See [uptime monitoring](uptime-monitoring.md). Errors are in the Vercel log and the Supabase function log. A person can quote the `correlationId` from an error message to find the entry.
