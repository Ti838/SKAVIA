# SKAVIA End-to-End Business Workflows

## Core Platform Lifecycle
`USER -> SKILL -> REQUIREMENT -> INTELLIGENCE -> MATCHING -> WORKER/TEAM -> TEAM LEADER -> PROJECT -> TASK -> WORK -> PAYMENT -> EARNING -> REVIEW -> REPUTATION`

1. **AI Requirement Intake & Matching:** `PostRequirementScreen` calls `analyze-requirement` -> saves `requirements`, `requirement_skills`, and `requirement_analyses` -> `CandidateMatchesScreen` invokes `MatchingController`, joining live `worker_skills` and scoring candidate overlap in `MatchingScoringEngine` -> persists top 5 matches via `save_requirement_matches`.
2. **Booking, Handshake OTP & Escrow Settlement:** Client books worker (`service_requests`), completes checkout via `CheckoutEscrowScreen` (`create-sslcommerz-session` -> SSLCommerz Gateway -> `verify-sslcommerz-ipn`), checks the finished work, shares the 4-digit completion code (which releases the payment), and submits review -> trigger `sync_worker_reputation_completed_jobs` updates `reputations`.
3. **Turnkey Projects & Milestone Splits:** Complex requirements create a team (`create_project_with_team`), milestones (`createProjectMilestone`), escrow funding, Team Leader deliverable submission (`submit_project_milestone`), and atomic `85/15` split (`approve_and_release_project_milestone`).
4. **Realtime Chat & Push:** `WorkerProfileDetailScreen` resolves `worker_profiles.user_id` -> `ChatRemoteDataSource.getOrCreateConversation` (`can_users_converse`) -> `sendMessage` writes to PostgreSQL and invokes `send-push-notification` -> recipient marks read (`markMessagesAsRead`).

See detailed diagrams: [user-journey.mmd](../diagrams/user-journey.mmd), [sequence-requirement-ai-matching.mmd](../diagrams/sequence-requirement-ai-matching.mmd), [sequence-booking-otp-escrow.mmd](../diagrams/sequence-booking-otp-escrow.mmd), [sequence-turnkey-milestone-team.mmd](../diagrams/sequence-turnkey-milestone-team.mmd), [sequence-payout-maker-checker.mmd](../diagrams/sequence-payout-maker-checker.mmd).
