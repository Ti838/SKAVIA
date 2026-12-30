# Changelog

All notable changes to the **SKAVIA** platform are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.0.21] - 2026-12-30

### Fixed
- Bookings and posted jobs: one request notification, typed address, on-the-way status, a post reopens when its booking is declined or cancelled, losing bidders are told.
- Workers can give up a job; verification decisions are notified and a rejected certificate no longer removes identity verification.
- Projects, organizations, complaints and support replies now reach the people concerned.

Needs migration 20261231000006.

## [1.0.20] - 2026-12-30

### Fixed
- Help and support open a chat with SKAVIA instead of an email address that did not exist.
- The portal has a Messages page for that chat.
- Home content no longer scrolls behind the status bar, and figures are lining figures.
- Chat messages are stored with the correct time zone.

## [1.0.19] - 2026-12-30

### Fixed
- Projects and teams: team leader, task payout and priority, work proof, milestone funding, project completion and rating, team discovery and leaving an organization.
- App: new-bid notifications, "on the way" as its own step, live job screens, the worker's share and payment state, cash jobs in history, urgent-job availability, saved jobs, profile counts and sign-out from notifications.
- Portal: support inquiries, booking actions, legal dates, account and workspace management, staff invitations and their revocation, attendance, bulk notifications, search results and error messages.

- Finance can record cash-job commission that a specialist paid by hand.
- An identity check no longer lists a customer as a specialist.

Needs migrations 20261231000001 to 20261231000004.

## [1.0.18] - 2026-12-30

### Fixed
- Your own posts no longer appear in your feed or in your client requests. Worker mode posts updates only.
- Workers can bid and revise a bid. The chosen specialist is the one booked.
- Work cannot start or finish without an agreed price and a payment choice. An abandoned checkout can be tried again. A payment that arrives late is recorded and refunded.
- Organizations can be created, invitations sent and accepted, and projects linked.
- Payouts settle in one step, and team members are paid their share of a milestone.

Needs migrations 20261230000002 to 20261230000004 and the create-sslcommerz-session function.

## [1.0.17] - 2026-12-29

### Fixed
- The build number is 2021, above the 2017 of the published arm64 APK of 1.0.13, so every phone can be offered this update.

## [1.0.16] - 2026-12-29

### Fixed
- Scoped Worker Profile primary stat to completed worker jobs (Job Done / Jobs Done, BN: সম্পন্ন কাজ) instead of unified customer bookings count.
- Tightened vertical spacing on WorkerDashboardView so both rows of quick actions clear the bottom navigation bar cleanly.
## [1.0.15] - 2026-12-29

### Fixed
- Fixed LocationService Supabase sync error (PGRST204: missing latitude/longitude columns on users) so location updates persist cleanly.
- Hidden owner-only project actions (Fund Milestone Escrow, Add Member) when viewing Projects in Worker mode.
- Fixed IncomingRequestsScreen redundant nested AppBar top spacing, formatted ISO scheduled_at timestamps, stripped raw Addr: prefix on IncomingRequestCard, and improved dark-mode contrast on Chat & Propose Quote.
- Isolated SKAVIA Company Desk chat header from personal booking banners when the Company Admin is also a booking counterparty.
- Fixed singular/plural English labels (1 Year, 1 Specialist Found), formatted project budget currency (৳ 50,000), and removed duplicate + Add CTA on ProjectOverviewTabView.
## [1.0.14] - 2026-12-29

### Fixed
- Stripped raw `Addr:` prefix on `ActiveBookingCard` and showed `Message to agree price` while `Requested`.
- Shortened `FeedComposerPromptCard` labels (`Post Job`, `Request`, `Update`) and formatted single budgets cleanly (`৳ 5,000`).
- Changed `RequirementItem.isVerifiedClient` default from `true` to `false`.
- Removed trailing middle dot on Worker `Active Job` card and added singular/plural English stat labels on `ProfileStatsGrid` and `BusinessDashboardView`.
- Added comma currency formatting on `CatalogServiceCard` and fast client-side self-booking check on `BookingConfirmationScreen`.

## [1.0.13] - 2026-12-29

### Added
- Top-right frosted-glass `বাং / EN` language toggle pill on `OnboardingScreen` with `320dp 2.0x` overflow protection and safe bottom padding.
- Direct `open_company_desk_conversation()` RPC (`20261229000006`) connecting Business Client and Organization workspaces directly to SKAVIA Company Desk chat.

### Fixed
- Localized stat digits by active language in `BusinessDashboardView` and `ProfileStatsGrid`.
- Kept `Get help` routed to Help Center while `Talk to SKAVIA Company` and `Company desk` open real Company Desk chat.

## [1.0.12] - 2026-12-29

### Added
- `Post service` action on `WorkerDashboardView` allowing Workers to publish availability updates directly via `PostComposerSheet`.

### Fixed
- Replaced `Message` and `Hire` buttons on `WorkerProfileDetailScreen` with `Edit Specialist Profile` when viewing your own specialist profile.

## [1.0.11] - 2026-12-29

### Added
- Company-First workspace cards for Business Client and Organization with Entity Badge, direct `Talk to SKAVIA Company` CTA, and unified EN/BN ARB localization keys.
- Direct `Organization profile & members` entry in Profile menu strictly for Organization accounts.

### Fixed
- Merged duplicate 1-to-1 conversations into a single canonical thread per user pair (`20261229000004`) and updated `chat_remote_datasource.dart`.
- Restored missing `complete_user_onboarding_for_app` RPC in production (`20261229000005`).
- Removed Worker `Apply / Bid` button leaks from Client dashboard, Client Feed mode, and own posts.
- Distinct top-bar icon and label (`roleOrganizationShort`) for Organization vs Business Client.

## [1.0.10] - 2026-12-29

### Fixed
- Enabled server-backed revocable session-resume tokens across all non-web platforms (Android/iOS/Windows/Linux) with SplashScreen fallback restore and server-side revocation on sign-out.
- Fixed `RoleSelectionScreen` save failures by calling `ensureSessionClaimsReady()` with retry and applying migration `20261229000003_allow_organization_active_mode.sql`.
- Excluded the signed-in user's own `user_id` from all 6 customer worker-discovery queries (`featured_workers_section`, `quick_booking_sheet`, `matching_controller`, `radar_map_sheet`, `catalog_remote_datasource`, `dashboard_repository`).

### Changed
- Extracted `lib/features/organization/` from `lib/features/customer/` for cleaner separation of concerns.

## [1.0.9] - 2026-12-29

### Added
- Opt-in live GPS tracking pill on `RadarMapSheet` / `RadarMapCanvas` with accuracy in meters and last-update timestamp.
- Opt-in live arrival GPS sharing switch on `ActiveJobScreen` with automatic cleanup on completion or exit.
- Complete Organization workspace (`OrganizationRemoteDataSource`, `OrganizationProfileSheet`, `OrganizationMembersPanel`) with profile completeness, member roster, invitations, role management, ownership transfer, and authorized financial summary.
- Additive Supabase migrations `20261229000001` and `20261229000002` (live on production).

### Fixed
- Preserved `organization` vs `business` `users.active_mode` across role switches and cold-start restoration.
- Guarded `_switchMode` against unauthorized role switches and added explicit `sessionRevoked` handling in `SplashScreen`.

## [1.0.8] - 2026-12-28

### Cold-Start Session Persistence & Map Tile Resilience
- Hardened `AppBootstrap` and `SplashScreen` against transient `null` Firebase `authStateChanges()` emissions and immediate disk flushing of `activeMode` so clearing the app from recents no longer forces re-login.
- Updated `SkaviaMapTiles` (`com.example.skavia` user-agent) and `RadarMapCanvas` to automatically switch to OpenStreetMap fallback tiles on tile errors, plus safe `MapController.move` post-frame handling.

## [Unreleased]

### Fixed
- On computers the home header starts on the same line as the page below it.
- The name on the start screen stays clear of the logo when a phone is turned sideways.
- The welcome page keeps its points and buttons together on tablets and computers.

### Changed
- Release notes are written in plain English and Bengali.

## [1.0.7] - 2026-12-27

### Fixed
- People stay signed in when the app is closed. The start screen used to send them back to the sign-in page.
- A worker's saved profile shows again when it is opened for editing.
- Signing out finishes and clears what was stored for that person.
- Lists that show a worker's name load again in the app and the portal, and a worker sees new booking requests. Needs migration `20261228000002`.
- The HR page and the top bar of the portals are no longer cut off.

### Changed
- The website and portals run next to the database, so pages open faster.

## [1.0.6] - 2026-12-27

### Added
- A category with skills for Business, Agriculture, Logistics, Digital, Construction and Events, so workers in all eight branches can choose one. Needs migration `20261228000001`.

### Changed
- The service page shows workers when no service is published. Workers set their own service and price.
- Android release files are named `SKAVIA-vX.Y.Z-<type>-release`, with one checksum file. The duplicate universal APK is gone.
- Large screens and server modules are split into smaller files. Nothing changes for people who use SKAVIA.
- The documentation is rewritten from the current code. Old audit reports are removed.
- Assigned admins enter the portal with the Google account of their registered address. Money and account actions still ask for a passkey, and the owner's sign-in is unchanged.

### Fixed
- Carpentry was named automobile mechanics in Bengali.
- New admins could not get in: the portal asked for a code that could not be set up, and an invitation accepted with a new password always failed.

### Security
- Updated web packages with known weaknesses. `npm audit` reports none.

## [1.0.5] - 2026-12-26

### Fixed
- New bookings, prices, payments and changes of time reach a phone with the app closed. Before, only chat messages did. Needs migration `20261227000005` and the `send-push-notification` function.
- The sound for a new job was missing from release builds. Notifications also played two sounds at once on Android.
- A person whose app closed kept looking online in an open chat.
- The map uses OpenStreetMap, which is free for businesses.
- The location said Dhaka for people in other cities, and the phone asked for permission twice.
- The start screen, sign-in and home screens fit tablets and computers.

## [1.0.4] - 2026-12-26

### Added
- My bookings and My jobs screens with active, completed and cancelled lists, search, book again and rating.
- Change password screen.
- Either side of a booking can propose a new time. It changes when the other accepts.
- Saved specialists, and blocking someone in a chat.
- Search on the review, service, project and HR pages, and a draft or published filter for services.
- Sorting and pages in the admin portal tables, search on the dispute, admin and audit lists, and CSV download for bookings, disputes, releases and the audit log.

### Changed
- New home page, page headers and product video. Plain wording across the website, app and portals.
- The website, the app and the portal sign-in pages share one look taken from the logo: its colours, its ribbon and larger type.
- The website shows the app's screens on the home, How it works and download pages.
- The app's home screens open with a branded header, a grid of shortcuts and a progress line for the current booking.
- The admin portals have the brand's sidebar and dashboard, and plainer names for their pages and buttons.
- Plainer wording on many app screens and on the download page.

### Fixed
- Customers are told to share the completion code only after checking the work. The app, website and video had said to share it on arrival, but it releases the payment.
- The booking status screen can be opened from home and chat. Customers could not reach it, so they could not cancel, report a problem or leave a review.
- Worker schedules, certificates, portfolio items, price quotes and the AI service lookup used database columns that do not exist.
- Corrupted Bengali text in chat, quotes and payments.
- The home booking updates while the app is open.
- A booking stayed off the home screen while payment was due.
- Booking notifications did nothing when tapped and were missing from the Bookings filter.
- Review checks, notes and the opened document stayed ticked when an admin moved to the next specialist.
- The invoice PDF was saved where people could not open it. It now opens the share sheet.
- The Terms and Privacy pages showed raw Markdown signs.
- The website promised VAT invoices and 24/7 support, which SKAVIA does not offer. Several pages were rewritten in plain words.
- A booking could not be cancelled while payment was due. Migration `20261227000004`, applied on 2026-12-26.
- Two Bengali cards on the specialist and business home screens showed question marks.
- The profile menu opened the service list instead of bookings, and the feed instead of projects.
- Screens that stayed in English when Bengali was chosen, including payment, worker, project, support and error text. Bengali text no longer mentions VAT or tax invoices.
- Text that was cut off or overflowed at large font sizes on the code, booking and restricted-access screens.
- The app's typefaces ship with it, so text looks right on the first launch without internet.
- Tab names, initials and headers stay readable at large text sizes.
- Suspending a customer, specialist or admin, and offboarding staff, now takes effect. A change the database refuses shows an error instead of looking saved.
- Signing out another device now signs it out. Before, the other device never checked.

### Security
- Migration `20261226000001` stops workers from marking their own certificates as verified. Applied on 2026-12-26.
- Migration `20261227000002` makes two field guards work that never ran: chat participants and organization verification. Applied on 2026-12-26.
- Migration `20261227000003` makes every new organization start as pending review. Applied on 2026-12-26.

## [1.0.3] - 2026-12-24

### Centralized Multi-Role AI, Cross-Device Sync & Release Center Hardening
- **Centralized Multi-Role AI**: Added role-aware AI assistance across Customer, Worker, Business, and Team Leader workflows backed by server-side `analyze-requirement` Edge Function tools and cross-device `ai_conversations` / `ai_messages` RLS persistence (Migration 43).
- **Web Zero-AI Policy**: Removed AI Copilot UI and `/api/admin/ai` from all Public and Admin Web portals.
- **Release Center & App Update Hardening**: Added semantic version + `build_number` authority, concurrency & idempotency protection, CI/GitHub latest build detection, and duplicate-download guard in `AppUpdateService`.

## [1.0.2] - 2026-12-24

### Universal Android Compatibility, Multi-Device Presence & Responsive Polish
- **Multi-Device Presence & Session Lifecycle (Migration 41)**: Added PresenceService 35s heartbeat, 90s stale expiry, per-device aggregation, privacy enforcement, and single-flight token refresh.
- **Universal Android Build (1.0.2+3)**: Verified rm64-v8a, rmeabi-v7a, and x86_64 ABIs, 16KB ELF PT_LOAD & zipalign -P 16 alignment, and API 24–36 manifest compatibility.
- **Responsive UI Fixes**: Fixed OnboardingScreen / AnimatedServiceShowcase 320dp 2.0x textScale and 800x360 landscape overflows, plus 320px Public Website navbar clipping.
## [1.0.1] - 2026-12-23

### Performance, Auth Recovery & Booking Negotiation Release
- **Booking Quote Negotiation & Payment Gate**: Added `booking_quotes` negotiation workflow and automatic branch resolution (Migration 39).
- **Database & Admin Performance (Migration 40)**: Added `get_admin_dashboard_metrics` and `admin_global_search` PostgreSQL RPCs with 4 composite indexes, parallelized session/booking queries, and memoized global React contexts.
- **Flutter Session & Desktop Auth Hardening**: Added desktop loopback Google OAuth, cold-restart session restore, explicit logout desktop token cleanup, offline `active_mode` persistence, and reconnect claim sync.
- **Admin Web UI Fixes**: Fixed TopBar two-line wrapping and HR grid alignment.

## [1.0.0] - 2026-12-15

### Fresh V1.0.0 Production Release
- **Three-Product Separation**:
  - **Public Website (`admin-web`)**: Company information, 8 service divisions, branch directory (`/our-branches`), services catalog, interactive workflow, contact, legal policies, and auto-detecting multi-platform download & product showcase hub (`/` & `/download`).
  - **Admin Web (`admin-web`)**: Four independent role-isolated administrative portals (`/super-admin`, `/company-admin`, `/branch-manager`, and unified `/staff`) with dedicated login routes, WebAuthn passkeys, step-up MFA, maker-checker finance approvals, KYC verification queues, branch dispatch, release control, and double-entry accounting.
  - **Flutter Multi-Platform App (`lib/`, `1.0.0+1`)**: Unified operational client for Individual Customer, Individual Worker, Business Client, and Organization across Android (`.apk` & Play `.aab`), Windows (`SKAVIA-Windows-x64-Setup.exe`), Linux (`SKAVIA-Linux-x64.deb`), and Apple-ready iOS/macOS targets.
- **Clean-Slate Security & Financial Integrity**:
  - Clean-slate Supabase PostgreSQL 17 database (38 migrations, strict RLS across 100% of public tables, `SECURITY DEFINER` search-path pinning, single-active checkout indexes, immutable double-entry journal ledger, and 4-digit arrival OTP completion gates).
  - SSLCommerz payment & escrow workflow supporting mobile WebView and external browser checkout on Windows/Linux desktop, plus dual-provider email delivery (Resend + Brevo).
