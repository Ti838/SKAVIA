# SKAVIA — Physical Device & Browser Testing Checklist

**Version:** `1.0.1+2` (App) / `1.0.1` (Web)  
**Note:** Physical mobile/tablet hardware tests below are **NOT TESTED** in this workstation environment and must be executed on real hardware before store launch.

## 1. Android Phone (API 24–36, e.g. Pixel / Samsung / Xiaomi)
- [ ] Fresh install from signed release APK (`SKAVIA-Android-Release.apk`)
- [ ] Email OTP & Google Sign-In registration + login
- [ ] Kill & reopen app -> session persists without forced logout
- [ ] Airplane mode -> offline banner appears; restore network -> sync queue replays
- [ ] Customer: Post requirement -> AI match -> Booking -> Chat -> Quote negotiation -> SSLCommerz checkout -> Arrival OTP -> Review
- [ ] Worker: Toggle availability -> Accept request -> Propose quote -> Enter 4-digit arrival OTP -> Request payout
- [ ] Business & Team Leader: Create team -> Assign task -> Milestone tracking
- [ ] Light / Dark / System theme persistence across cold restart
- [ ] Camera/gallery upload, GPS location permission, FCM push notification tap deep-link

## 2. Android Tablet (10"+)
- [ ] Portrait & landscape orientation switching without overflow
- [ ] Adaptive split/wide layouts on Booking, Chat, Checkout, and Project Dashboard

## 3. iPhone (iOS 16+)
- [ ] Signed TestFlight / IPA install
- [ ] Face ID App Lock prompt & `NSFaceIDUsageDescription`
- [ ] Location, Camera, Photo Library, Microphone permission prompts
- [ ] APNs / FCM push notification delivery & deep-link
- [ ] SSLCommerz checkout in `WKWebView` / external Safari return

## 4. iPad (iPadOS)
- [ ] Portrait, landscape, and Split View responsiveness
- [ ] Keyboard-aware forms & modal sizing

## 5. Desktop Browsers (Chrome, Edge, Firefox, Safari)
- [x] Desktop Chrome (`1440x900`, `1920x1080`) — **PASS** (`22/22` Playwright E2E)
- [ ] Safari (macOS) & Firefox — verify WebAuthn Passkey enrollment, Step-Up MFA, PDF receipt download, and light/dark themes

## 6. Mobile Browsers (Chrome Android, Safari iOS)
- [x] Mobile Chrome (`Pixel 5` / `360x800`, `768x1024`) — **PASS** (`22/22` Playwright E2E)
- [ ] Mobile Safari (iOS) — verify sticky header, `MobileNavDrawer`, `/pricing` calculator, and `/download` OS auto-detection
