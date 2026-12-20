# Feature: Booking Lifecycle, Negotiation & OTP Completion

## 1. End-to-End Order & Negotiation Lifecycle

Every direct service booking follows the server-enforced flow:

```
Booking Request (Requested / PendingWorkerQuote)
  └──> Booking-Linked Chat (conversations.service_request_id)
         └──> Worker Price Proposal (booking_quotes: Pending / AwaitingCustomerAcceptance)
                ├──> Customer Counter-Offer (CounteredByCustomer) ──> Worker Revised Quote
                └──> Customer Accepts Final Quote (Agreed / AwaitingPayment)
                       └──> SSLCommerz Server-Verified Payment (EscrowHeld)
                              └──> Worker Accepts & Executes (Accepted / In Progress)
                                     └──> 4-Digit Job OTP Verified (Completed / Released)
```

---

## 2. Server-Side Security & Payment Gating

1. **Idempotent Booking Creation (`create_booking_request`)**: Resolves and validates the assigned specialist's internal SKAVIA branch (`SKAVIA Home` or `SKAVIA Technical`), creates the `service_requests` row with `negotiation_status = 'PendingWorkerQuote'` and `agreed_price = 0`, and initializes the booking-linked `conversations` row.
2. **Immutable Quote History (`booking_quotes`)**: Direct client `INSERT`/`UPDATE`/`DELETE` is blocked by RLS. All proposals, counter-offers, rejections, and acceptances run through `SECURITY DEFINER` RPCs (`submit_booking_quote`, `respond_to_booking_quote`) with row-level `FOR UPDATE` locking and partial unique index `uq_booking_quotes_one_pending`.
3. **Price Agreement Gate (`create-sslcommerz-session`)**: Rejects checkout with HTTP `409 PRICE_AGREEMENT_REQUIRED` until `negotiation_status = 'Agreed'` and `agreed_price_accepted_at` is recorded by the booking customer.
4. **Job OTP & Earning Release (`verify_job_otp_and_release_escrow`)**: Validates the SHA-256 OTP hash (`service_request_otps`), transitions status to `Completed`, releases `worker_earnings` from `Pending` to `Available`, and posts balanced `2010` / `2020` / `4010` ledger entries.