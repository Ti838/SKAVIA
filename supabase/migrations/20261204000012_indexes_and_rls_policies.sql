-- ==============================================================================
-- MIGRATION 12: PERFORMANCE INDEXES & COMPLETE ROW-LEVEL SECURITY (RLS)
-- Architecture: Zero overlapping/redundant DDL; strict tenant/role isolation
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. PERFORMANCE B-TREE, PARTIAL & UNIQUE INDEXES
-- ------------------------------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_users_active_mode ON public.users(active_mode);
CREATE INDEX IF NOT EXISTS idx_user_addresses_user ON public.user_addresses(user_id);
CREATE INDEX IF NOT EXISTS idx_user_sessions_user ON public.user_sessions(user_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_sessions_session_id ON public.user_sessions(session_id);
CREATE INDEX IF NOT EXISTS idx_user_sessions_user_active ON public.user_sessions(user_id, is_revoked, last_active_at DESC);
CREATE INDEX IF NOT EXISTS idx_user_sessions_otp_cleanup ON public.user_sessions(app_scope, expires_at) WHERE app_scope IN ('phone_otp', 'email_otp');

CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_profiles_login_username ON public.admin_profiles(lower(login_username)) WHERE login_username IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_admin_invitations_email_status ON public.admin_invitations(lower(email), status);
CREATE INDEX IF NOT EXISTS idx_admin_invitations_created_at ON public.admin_invitations(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_admin_passkeys_user_active ON public.admin_passkeys(user_id, created_at DESC) WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_webauthn_challenges_expires ON public.webauthn_challenges(expires_at);
CREATE INDEX IF NOT EXISTS idx_admin_login_events_created ON public.admin_login_events(created_at DESC);

CREATE INDEX IF NOT EXISTS idx_org_profiles_owner ON public.organization_profiles(owner_user_id);
CREATE INDEX IF NOT EXISTS idx_org_members_user ON public.organization_members(user_id);

CREATE INDEX IF NOT EXISTS idx_worker_profiles_user_id ON public.worker_profiles(user_id);
CREATE INDEX IF NOT EXISTS idx_worker_profiles_category_id ON public.worker_profiles(category_id);
CREATE INDEX IF NOT EXISTS idx_worker_profiles_branch_id ON public.worker_profiles(branch_id);
CREATE INDEX IF NOT EXISTS idx_worker_skills_worker_id ON public.worker_skills(worker_profile_id);

CREATE INDEX IF NOT EXISTS idx_requirements_submitted_by ON public.requirements(submitted_by);
CREATE INDEX IF NOT EXISTS idx_requirements_category_id ON public.requirements(category_id);
CREATE INDEX IF NOT EXISTS idx_requirements_status_created ON public.requirements(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_match_results_req_id ON public.match_results(requirement_id);
CREATE INDEX IF NOT EXISTS idx_post_comments_req_created ON public.post_comments(requirement_id, created_at ASC);
CREATE INDEX IF NOT EXISTS idx_post_bids_req_status ON public.post_bids(requirement_id, status);

CREATE INDEX IF NOT EXISTS idx_service_requests_client_id ON public.service_requests(client_id);
CREATE INDEX IF NOT EXISTS idx_service_requests_worker_id ON public.service_requests(worker_profile_id);
CREATE INDEX IF NOT EXISTS idx_service_requests_worker_status_created ON public.service_requests(worker_profile_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_projects_client_id ON public.projects(client_id);
CREATE INDEX IF NOT EXISTS idx_project_milestones_project_seq ON public.project_milestones(project_id, sequence_no);

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_tran_id ON public.payments(tran_id) WHERE tran_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_idempotency_key ON public.payments(idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_payments_milestone_id ON public.payments(project_milestone_id) WHERE project_milestone_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_payments_client_created ON public.payments(client_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_payment_id ON public.transactions(payment_id);
CREATE INDEX IF NOT EXISTS idx_worker_earnings_payout_id ON public.worker_earnings(payout_id) WHERE payout_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_worker_earnings_wp_status ON public.worker_earnings(worker_profile_id, status);
CREATE UNIQUE INDEX IF NOT EXISTS uq_worker_earnings_payment_worker ON public.worker_earnings(payment_id, worker_profile_id) WHERE payment_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_worker_commission_ledger_cash_sr ON public.worker_commission_ledger(service_request_id) WHERE entry_type = 'CASH_COMMISSION_DUE' AND service_request_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_worker_commission_ledger_wp_created ON public.worker_commission_ledger(worker_profile_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_payout_requests_status_created ON public.payout_requests(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_refund_requests_status_created ON public.refund_requests(status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_messages_conv_created ON public.messages(conversation_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_conversations_last_message ON public.conversations(last_message_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_user_unread_created ON public.notifications(user_id, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_user_notifications_user_created ON public.user_notifications(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_offline_sync_user ON public.offline_sync_queue(user_id, status);
CREATE INDEX IF NOT EXISTS idx_complaints_filed_by_created ON public.complaints(filed_by, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_contact_inquiries_contact_created ON public.contact_inquiries(contact, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS idx_app_releases_current_channel ON public.app_releases(platform, channel) WHERE is_current = TRUE AND status = 'published';
CREATE INDEX IF NOT EXISTS idx_app_releases_lookup ON public.app_releases(platform, channel, status, build_number DESC);
CREATE INDEX IF NOT EXISTS idx_app_releases_sha256 ON public.app_releases(sha256_checksum);
CREATE INDEX IF NOT EXISTS idx_app_release_events_release_type ON public.app_release_events(release_id, event_type, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_app_release_events_channel_created ON public.app_release_events(platform, channel, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_background_jobs_status_sched ON public.background_jobs(status, scheduled_for) WHERE status IN ('Queued', 'Failed');

-- ------------------------------------------------------------------------------
-- 2. ENABLE ROW-LEVEL SECURITY ON EVERY PUBLIC TABLE (SINGLE CLEAN PASS)
-- ------------------------------------------------------------------------------

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skills ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_permission_overrides ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_branch_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_passkeys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webauthn_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_login_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.security_incidents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.backup_verification_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.organization_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.organization_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.worker_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.worker_skills ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.portfolio_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.certificates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.availability_slots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.verifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.requirements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.requirement_skills ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.service_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_bids ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.service_request_otps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fcm_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.offline_sync_queue ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reputations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaints ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.disputes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dispute_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contact_inquiries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maker_checker_approvals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payout_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.worker_earnings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.worker_commission_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.refund_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.commission_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reconciliation_runs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_releases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_release_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.background_jobs ENABLE ROW LEVEL SECURITY;

-- ------------------------------------------------------------------------------
-- 3. DOMAIN-SCOPED RLS POLICIES
-- ------------------------------------------------------------------------------

-- Public Catalog & Reference Data (Read-Only)
CREATE POLICY "Public Read Branches" ON public.branches FOR SELECT USING (true);
CREATE POLICY "Public Read Categories" ON public.categories FOR SELECT USING (true);
CREATE POLICY "Public Read Services" ON public.services FOR SELECT USING (true);
CREATE POLICY "Public Read Skills" ON public.skills FOR SELECT USING (true);
CREATE POLICY "Public Read Roles" ON public.roles FOR SELECT USING (true);

-- Users & Roles (No PII Scraping; Self Write; No Role Escalation)
CREATE POLICY "Users Read Access" ON public.users
    FOR SELECT TO authenticated
    USING (
        user_id = (SELECT public.skavia_uid())
        OR EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.user_id = users.user_id)
        OR EXISTS (
            SELECT 1 FROM public.service_requests sr
            LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
            WHERE (sr.client_id = (SELECT public.skavia_uid()) AND wp.user_id = users.user_id)
               OR (wp.user_id = (SELECT public.skavia_uid()) AND sr.client_id = users.user_id)
        )
        OR EXISTS (
            SELECT 1 FROM public.conversations c
            WHERE (c.participant_one = (SELECT public.skavia_uid()) AND c.participant_two = users.user_id)
               OR (c.participant_two = (SELECT public.skavia_uid()) AND c.participant_one = users.user_id)
        )
    );
CREATE POLICY "Users Insert Access" ON public.users FOR INSERT TO authenticated WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Users Update Access" ON public.users FOR UPDATE TO authenticated USING (user_id = (SELECT public.skavia_uid()));

CREATE POLICY "User Roles Read" ON public.user_roles FOR SELECT TO authenticated USING (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "User Roles No Client Insert" ON public.user_roles FOR INSERT TO anon, authenticated WITH CHECK (false);
CREATE POLICY "User Roles No Client Update" ON public.user_roles FOR UPDATE TO anon, authenticated USING (false);
CREATE POLICY "User Roles No Client Delete" ON public.user_roles FOR DELETE TO anon, authenticated USING (false);

-- Owner-Scoped User Personal Records
CREATE POLICY "User Addresses Owner Access" ON public.user_addresses FOR ALL TO authenticated USING (user_id = (SELECT public.skavia_uid())) WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "User Sessions Owner Access" ON public.user_sessions FOR ALL TO authenticated USING (user_id = (SELECT public.skavia_uid())) WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Offline Sync Queue Owner Access" ON public.offline_sync_queue FOR ALL TO authenticated USING (user_id = (SELECT public.skavia_uid())) WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "User Notifications Owner Access" ON public.user_notifications FOR ALL TO authenticated USING (user_id = (SELECT public.skavia_uid())) WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Notifications Access" ON public.notifications FOR ALL TO authenticated USING (user_id = (SELECT public.skavia_uid())) WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "FCM Tokens Owner Access" ON public.fcm_tokens FOR ALL TO authenticated USING (user_id = (SELECT public.skavia_uid())) WITH CHECK (user_id = (SELECT public.skavia_uid()));

-- Organizations & Members (Strict Cross-Org Isolation)
CREATE POLICY "Organizations Member Read" ON public.organization_profiles
    FOR SELECT TO authenticated
    USING (
        owner_user_id = (SELECT public.skavia_uid())
        OR EXISTS (SELECT 1 FROM public.organization_members om WHERE om.organization_id = organization_profiles.organization_id AND om.user_id = (SELECT public.skavia_uid()) AND om.status = 'Active')
    );
CREATE POLICY "Organizations Owner Insert" ON public.organization_profiles
    FOR INSERT TO authenticated WITH CHECK (owner_user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Organizations Owner Update" ON public.organization_profiles
    FOR UPDATE TO authenticated USING (owner_user_id = (SELECT public.skavia_uid())) WITH CHECK (owner_user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Organizations Owner Delete" ON public.organization_profiles
    FOR DELETE TO authenticated USING (owner_user_id = (SELECT public.skavia_uid()));

CREATE POLICY "Org Members Participant Read" ON public.organization_members
    FOR SELECT TO authenticated
    USING (
        user_id = (SELECT public.skavia_uid())
        OR EXISTS (SELECT 1 FROM public.organization_profiles op WHERE op.organization_id = organization_members.organization_id AND op.owner_user_id = (SELECT public.skavia_uid()))
    );
CREATE POLICY "Org Members Owner Insert" ON public.organization_members
    FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.organization_profiles op WHERE op.organization_id = organization_members.organization_id AND op.owner_user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Org Members Owner Update" ON public.organization_members
    FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.organization_profiles op WHERE op.organization_id = organization_members.organization_id AND op.owner_user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Org Members Owner Delete" ON public.organization_members
    FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.organization_profiles op WHERE op.organization_id = organization_members.organization_id AND op.owner_user_id = (SELECT public.skavia_uid())));

-- Customer & Worker Profiles
CREATE POLICY "Customer Profile Owner Access" ON public.customer_profiles FOR SELECT TO authenticated USING (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Customer Profile Insert" ON public.customer_profiles FOR INSERT TO authenticated WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Customer Profile Update" ON public.customer_profiles FOR UPDATE TO authenticated USING (user_id = (SELECT public.skavia_uid()));

CREATE POLICY "Public Read Worker Profiles" ON public.worker_profiles FOR SELECT USING (true);
CREATE POLICY "Worker Profile Owner Write" ON public.worker_profiles FOR INSERT TO authenticated WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Worker Profile Owner Update" ON public.worker_profiles FOR UPDATE TO authenticated USING (user_id = (SELECT public.skavia_uid()));

CREATE POLICY "Public Read Worker Skills" ON public.worker_skills FOR SELECT USING (true);
CREATE POLICY "Worker Skills Owner Insert" ON public.worker_skills FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = worker_skills.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Worker Skills Owner Update" ON public.worker_skills FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = worker_skills.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Worker Skills Owner Delete" ON public.worker_skills FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = worker_skills.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));

CREATE POLICY "Public Read Portfolio Items" ON public.portfolio_items FOR SELECT USING (true);
CREATE POLICY "Portfolio Owner Insert" ON public.portfolio_items FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = portfolio_items.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Portfolio Owner Update" ON public.portfolio_items FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = portfolio_items.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Portfolio Owner Delete" ON public.portfolio_items FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = portfolio_items.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));

CREATE POLICY "Public Read Certificates" ON public.certificates FOR SELECT USING (true);
CREATE POLICY "Certificates Owner Insert" ON public.certificates FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = certificates.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Certificates Owner Update" ON public.certificates FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = certificates.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Certificates Owner Delete" ON public.certificates FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = certificates.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));

CREATE POLICY "Public Read Availability" ON public.availability_slots FOR SELECT USING (true);
CREATE POLICY "Availability Owner Insert" ON public.availability_slots FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = availability_slots.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Availability Owner Update" ON public.availability_slots FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = availability_slots.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Availability Owner Delete" ON public.availability_slots FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = availability_slots.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));

CREATE POLICY "Verifications Read" ON public.verifications FOR SELECT TO authenticated
    USING (reviewed_by = (SELECT public.skavia_uid()) OR EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = verifications.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Verifications Submit" ON public.verifications FOR INSERT TO authenticated
    WITH CHECK (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = verifications.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));

-- Requirements, Feed, Matching & Bookings
CREATE POLICY "Requirements Read" ON public.requirements FOR SELECT TO authenticated USING (status = 'Open' OR submitted_by = (SELECT public.skavia_uid()));
CREATE POLICY "Requirements Insert" ON public.requirements FOR INSERT TO authenticated WITH CHECK (submitted_by = (SELECT public.skavia_uid()));
CREATE POLICY "Requirements Update" ON public.requirements FOR UPDATE TO authenticated USING (submitted_by = (SELECT public.skavia_uid()));

CREATE POLICY "Requirement Skills Read" ON public.requirement_skills FOR SELECT USING (true);
CREATE POLICY "Requirement Skills Owner Insert" ON public.requirement_skills FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.requirements r WHERE r.requirement_id = requirement_skills.requirement_id AND r.submitted_by = (SELECT public.skavia_uid())));
CREATE POLICY "Requirement Skills Owner Update" ON public.requirement_skills FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.requirements r WHERE r.requirement_id = requirement_skills.requirement_id AND r.submitted_by = (SELECT public.skavia_uid())));
CREATE POLICY "Requirement Skills Owner Delete" ON public.requirement_skills FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.requirements r WHERE r.requirement_id = requirement_skills.requirement_id AND r.submitted_by = (SELECT public.skavia_uid())));

CREATE POLICY "Match Results Access" ON public.match_results FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.requirements r WHERE r.requirement_id = match_results.requirement_id AND r.submitted_by = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = match_results.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid()))
    );

CREATE POLICY "Post Comments Read" ON public.post_comments FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.requirements r WHERE r.requirement_id = post_comments.requirement_id AND (r.status = 'Open' OR r.submitted_by = (SELECT public.skavia_uid()))));
CREATE POLICY "Post Comments Insert" ON public.post_comments FOR INSERT TO authenticated WITH CHECK (author_id = (SELECT public.skavia_uid()));

CREATE POLICY "Post Likes Read" ON public.post_likes FOR SELECT TO authenticated USING (true);
CREATE POLICY "Post Likes Owner Insert" ON public.post_likes FOR INSERT TO authenticated WITH CHECK (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Post Likes Owner Delete" ON public.post_likes FOR DELETE TO authenticated USING (user_id = (SELECT public.skavia_uid()));

CREATE POLICY "Post Bids Participant Read" ON public.post_bids FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = post_bids.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.requirements r WHERE r.requirement_id = post_bids.requirement_id AND r.submitted_by = (SELECT public.skavia_uid()))
    );
CREATE POLICY "Post Bids Worker Insert" ON public.post_bids FOR INSERT TO authenticated
    WITH CHECK (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = post_bids.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Post Bids Worker Withdraw" ON public.post_bids FOR UPDATE TO authenticated
    USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = post_bids.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())))
    WITH CHECK (status = 'Withdrawn');

CREATE POLICY "Service Requests Access" ON public.service_requests FOR SELECT TO authenticated
    USING (client_id = (SELECT public.skavia_uid()) OR EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = service_requests.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Service Requests Insert" ON public.service_requests FOR INSERT TO authenticated WITH CHECK (client_id = (SELECT public.skavia_uid()));
CREATE POLICY "Service Requests Update" ON public.service_requests FOR UPDATE TO authenticated
    USING (client_id = (SELECT public.skavia_uid()) OR EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = service_requests.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));

-- Projects, Teams, Tasks & Milestones
CREATE POLICY "Projects Participant Read" ON public.projects FOR SELECT TO authenticated
    USING (
        client_id = (SELECT public.skavia_uid())
        OR EXISTS (
            SELECT 1 FROM public.teams t
            JOIN public.team_members tm ON t.team_id = tm.team_id
            JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id
            WHERE t.project_id = projects.project_id AND wp.user_id = (SELECT public.skavia_uid())
        )
    );
CREATE POLICY "Projects Client Write" ON public.projects FOR INSERT TO authenticated WITH CHECK (client_id = (SELECT public.skavia_uid()));
CREATE POLICY "Projects Client Update" ON public.projects FOR UPDATE TO authenticated USING (client_id = (SELECT public.skavia_uid())) WITH CHECK (client_id = (SELECT public.skavia_uid()));

CREATE POLICY "Teams Read" ON public.teams FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = teams.project_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.team_members tm JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id WHERE tm.team_id = teams.team_id AND wp.user_id = (SELECT public.skavia_uid()))
    );

CREATE POLICY "Team Members Read" ON public.team_members FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.teams t JOIN public.projects p ON t.project_id = p.project_id WHERE t.team_id = team_members.team_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.team_members tm2 JOIN public.worker_profiles wp ON tm2.worker_profile_id = wp.worker_profile_id WHERE tm2.team_id = team_members.team_id AND wp.user_id = (SELECT public.skavia_uid()))
    );

CREATE POLICY "Tasks Read" ON public.tasks FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = tasks.project_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.teams t JOIN public.team_members tm ON t.team_id = tm.team_id JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id WHERE t.project_id = tasks.project_id AND wp.user_id = (SELECT public.skavia_uid()))
    );
CREATE POLICY "Tasks Client Or Leader Insert" ON public.tasks FOR INSERT TO authenticated
    WITH CHECK (
        EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = tasks.project_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.teams t JOIN public.team_members tm ON t.team_id = tm.team_id JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id WHERE t.project_id = tasks.project_id AND tm.is_team_leader = TRUE AND wp.user_id = (SELECT public.skavia_uid()))
    );
CREATE POLICY "Tasks Client Or Leader Update" ON public.tasks FOR UPDATE TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = tasks.project_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.teams t JOIN public.team_members tm ON t.team_id = tm.team_id JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id WHERE t.project_id = tasks.project_id AND tm.is_team_leader = TRUE AND wp.user_id = (SELECT public.skavia_uid()))
    )
    WITH CHECK (
        EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = tasks.project_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.teams t JOIN public.team_members tm ON t.team_id = tm.team_id JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id WHERE t.project_id = tasks.project_id AND tm.is_team_leader = TRUE AND wp.user_id = (SELECT public.skavia_uid()))
    );

CREATE POLICY "Project Milestones Participant Read" ON public.project_milestones FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = project_milestones.project_id AND p.client_id = (SELECT public.skavia_uid()))
        OR EXISTS (SELECT 1 FROM public.teams t JOIN public.team_members tm ON t.team_id = tm.team_id JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id WHERE t.project_id = project_milestones.project_id AND wp.user_id = (SELECT public.skavia_uid()))
    );
CREATE POLICY "Project Milestones Client Insert" ON public.project_milestones FOR INSERT TO authenticated
    WITH CHECK (EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = project_milestones.project_id AND p.client_id = (SELECT public.skavia_uid())));

-- Chat, Reviews, Disputes & Contact Inquiries
CREATE POLICY "Conversations Access" ON public.conversations FOR ALL TO authenticated
    USING ((SELECT public.skavia_uid()) IN (participant_one, participant_two))
    WITH CHECK ((SELECT public.skavia_uid()) IN (participant_one, participant_two));
CREATE POLICY "Messages Read" ON public.messages FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.conversations c WHERE c.conversation_id = messages.conversation_id AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)));
CREATE POLICY "Messages Insert" ON public.messages FOR INSERT TO authenticated
    WITH CHECK (sender_id = (SELECT public.skavia_uid()) AND EXISTS (SELECT 1 FROM public.conversations c WHERE c.conversation_id = messages.conversation_id AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)));
CREATE POLICY "Messages Participant Read Receipt Update" ON public.messages FOR UPDATE TO authenticated
    USING (EXISTS (SELECT 1 FROM public.conversations c WHERE c.conversation_id = messages.conversation_id AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)));

CREATE POLICY "Public Read Reviews" ON public.reviews FOR SELECT USING (true);
CREATE POLICY "Reviews Authenticated Insert" ON public.reviews FOR INSERT TO authenticated WITH CHECK (client_id = (SELECT public.skavia_uid()));
CREATE POLICY "Public Read Reputations" ON public.reputations FOR SELECT USING (true);

CREATE POLICY "Complaints Owner Read" ON public.complaints FOR SELECT TO authenticated USING (filed_by = (SELECT public.skavia_uid()));
CREATE POLICY "Complaints Owner Insert" ON public.complaints FOR INSERT TO authenticated WITH CHECK (filed_by = (SELECT public.skavia_uid()));
CREATE POLICY "Disputes Participant Read" ON public.disputes FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.complaints c WHERE c.complaint_id = disputes.complaint_id AND c.filed_by = (SELECT public.skavia_uid())));
CREATE POLICY "Service Role Manage Contact Inquiries" ON public.contact_inquiries FOR ALL TO service_role USING (true) WITH CHECK (true);

-- Finance, Escrow, Payouts, Refunds & Ledgers
CREATE POLICY "Payments Read" ON public.payments FOR SELECT TO authenticated
    USING (client_id = (SELECT public.skavia_uid()) OR EXISTS (SELECT 1 FROM public.service_requests sr JOIN public.worker_profiles wp ON sr.worker_profile_id = wp.worker_profile_id WHERE sr.service_request_id = payments.service_request_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Payments Insert" ON public.payments FOR INSERT TO authenticated
    WITH CHECK (
        client_id = (SELECT public.skavia_uid())
        AND status = 'Pending'
        AND total_amount > 0
        AND skavia_fee >= 0
        AND paid_at IS NULL
        AND val_id IS NULL
        AND (service_request_id IS NULL OR EXISTS (SELECT 1 FROM public.service_requests sr WHERE sr.service_request_id = payments.service_request_id AND sr.client_id = (SELECT public.skavia_uid())))
        AND (project_id IS NULL OR EXISTS (SELECT 1 FROM public.projects pr WHERE pr.project_id = payments.project_id AND pr.client_id = (SELECT public.skavia_uid())))
        AND (project_milestone_id IS NULL OR EXISTS (SELECT 1 FROM public.project_milestones pm JOIN public.projects pr ON pr.project_id = pm.project_id WHERE pm.milestone_id = payments.project_milestone_id AND pr.client_id = (SELECT public.skavia_uid())))
    );
CREATE POLICY "Payments Update" ON public.payments FOR UPDATE USING (false);
CREATE POLICY "Payments Delete" ON public.payments FOR DELETE USING (false);

CREATE POLICY "Invoices Read" ON public.invoices FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.payments p WHERE p.payment_id = invoices.payment_id AND p.client_id = (SELECT public.skavia_uid())));
CREATE POLICY "Transactions Read" ON public.transactions FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.payments p WHERE p.payment_id = transactions.payment_id AND p.client_id = (SELECT public.skavia_uid())));
CREATE POLICY "Worker Earnings Read" ON public.worker_earnings FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = worker_earnings.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Worker Earnings No Client Write" ON public.worker_earnings FOR INSERT TO anon, authenticated WITH CHECK (false);
CREATE POLICY "Worker Earnings No Client Update" ON public.worker_earnings FOR UPDATE TO anon, authenticated USING (false);
CREATE POLICY "Worker Earnings No Client Delete" ON public.worker_earnings FOR DELETE TO anon, authenticated USING (false);
CREATE POLICY "Commission Ledger Owner Read" ON public.worker_commission_ledger FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = worker_commission_ledger.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Commission Ledger No Client Insert" ON public.worker_commission_ledger FOR INSERT TO anon, authenticated WITH CHECK (false);
CREATE POLICY "Commission Ledger No Client Update" ON public.worker_commission_ledger FOR UPDATE TO anon, authenticated USING (false);
CREATE POLICY "Commission Ledger No Client Delete" ON public.worker_commission_ledger FOR DELETE TO anon, authenticated USING (false);
CREATE POLICY "Payout Requests Owner Read" ON public.payout_requests FOR SELECT TO authenticated USING (requested_by = (SELECT public.skavia_uid()) OR EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.worker_profile_id = payout_requests.worker_profile_id AND wp.user_id = (SELECT public.skavia_uid())));
CREATE POLICY "Refund Requests Owner Read" ON public.refund_requests FOR SELECT TO authenticated USING (requested_by = (SELECT public.skavia_uid()) OR EXISTS (SELECT 1 FROM public.payments p WHERE p.payment_id = refund_requests.payment_id AND p.client_id = (SELECT public.skavia_uid())));

-- Audit Logs (Owner Read; Zero Client Write/Edit/Delete)
CREATE POLICY "Audit Logs Access" ON public.audit_logs FOR SELECT TO authenticated USING (user_id = (SELECT public.skavia_uid()));
CREATE POLICY "Audit Logs No Client Insert" ON public.audit_logs FOR INSERT TO anon, authenticated WITH CHECK (false);
CREATE POLICY "Audit Logs No Client Update" ON public.audit_logs FOR UPDATE TO anon, authenticated USING (false);
CREATE POLICY "Audit Logs No Client Delete" ON public.audit_logs FOR DELETE TO anon, authenticated USING (false);
