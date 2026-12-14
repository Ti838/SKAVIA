# Bangladesh Operating Market & Regulatory Considerations

## 1. Payment Acquiring & Bangladesh Bank Escrow Compliance
- **Regulatory Framework:** Under Bangladesh Bank Guidelines for Merchant Acquiring and Escrow Services, commercial marketplaces collecting advance online payments are governed by Trust-cum-Settlement custody through authorized Payment System Operators (PSOs), Payment Service Providers (PSPs), or acquiring banks rather than arbitrary merchant holding.
- **SSLCommerz v4 Security:** Browser success redirects can be forged; therefore server backends must rely on **IPN** plus **Order Validation API** (`validationserverAPI.php` & `merchantTransIDvalidationAPI.php`), checking `status`, `tran_id`, exact `amount`, and `currency = BDT`, with strict idempotency.
- **SKAVIA Implementation Status:** Implemented end-to-end in `create-sslcommerz-session` and `verify-sslcommerz-ipn` using BDT currency, idempotency keys, amount/status verification, webhook logging (`webhook_events`), and Cash-on-Completion (`15%` commission receivable ledger). Currently running in **Sandbox mode** (`SSLCOMMERZ_IS_SANDBOX=true`) until the owner supplies live merchant credentials.

## 2. Telecom SMS vs. Email Reliability
- Bangladesh SMS gateways require operator sender ID registration and API keys (`bulksmsbd`, `sslwireless`, `greenweb`). Email OTP and Firebase email/Google verification operate live across SMTP -> Brevo -> Resend failover; SMS OTP safely returns `503 Unconfigured` rather than simulating delivery.

## 3. Bandwidth, Localization & Android Hardware Reality
- **Low-Connectivity Field Work:** Technicians often work in basements or congested indoor sites. SKAVIA implements `offline_sync_queue_manager.dart`, disk-cached OpenFreeMap vector tiles, and fallback diagnostic parsing (`SkaviaAiFallbackEngine`).
- **Device Compatibility:** Android `minSdk = 24` covers legacy mid-range handsets across Bangladesh, paired with self-hosted `Noto Sans Bengali` & EN/BN switching and auto device/arch detection on `/download`.
