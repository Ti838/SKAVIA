-- =============================================================================
-- SKAVIA TEST-ENVIRONMENT DATA RESET SCRIPT (CLI / SQL EDITOR ONLY)
-- =============================================================================
-- SAFETY CONTRACT:
--   1. NEVER expose this script over HTTP or in Admin Web API routes.
--   2. NEVER run on production databases.
--   3. Preserves:
--        - roles, branches, categories, services, skills
--        - permissions, role_permissions, commission_rules, system_settings
--        - Primary Super Admin identity (`admin_profiles.is_primary_super_admin = true`)
--   4. Requires an explicit psql/session setting before any row is deleted:
--        SET skavia.allow_test_reset = 'YES_TEST_ENV_ONLY';
-- =============================================================================

DO $$
DECLARE
    v_confirm TEXT := current_setting('skavia.allow_test_reset', true);
    v_primary_admin_uids TEXT[];
BEGIN
    IF v_confirm IS DISTINCT FROM 'YES_TEST_ENV_ONLY' THEN
        RAISE EXCEPTION
            'REFUSED: Set "SET skavia.allow_test_reset = ''YES_TEST_ENV_ONLY'';" in a TEST database session before running.';
    END IF;

    SELECT ARRAY_AGG(user_id)
    INTO v_primary_admin_uids
    FROM public.admin_profiles
    WHERE is_primary_super_admin = TRUE;

    v_primary_admin_uids := COALESCE(v_primary_admin_uids, ARRAY[]::TEXT[]);

    -- 1. Engagement, queues, webhooks, sync & notifications
    DELETE FROM public.contact_inquiries;
    DELETE FROM public.background_jobs;
    DELETE FROM public.webhook_events;
    DELETE FROM public.fcm_tokens;
    DELETE FROM public.offline_sync_queue;
    DELETE FROM public.user_notifications;
    DELETE FROM public.notifications;
    DELETE FROM public.ticket_messages;
    DELETE FROM public.support_tickets;
    DELETE FROM public.messages;
    DELETE FROM public.conversations;
    DELETE FROM public.post_bids;
    DELETE FROM public.post_likes;
    DELETE FROM public.post_comments;

    -- 2. Disputes & reviews
    DELETE FROM public.credit_notes;
    DELETE FROM public.refund_requests;
    DELETE FROM public.dispute_notes;
    DELETE FROM public.disputes;
    DELETE FROM public.complaints;
    DELETE FROM public.reviews;
    DELETE FROM public.reputations;

    -- 3. Finance & escrow (temporarily disable commission ledger immutability ONLY inside test reset)
    ALTER TABLE public.worker_commission_ledger DISABLE TRIGGER trg_worker_commission_ledger_immutable;
    DELETE FROM public.worker_commission_ledger;
    ALTER TABLE public.worker_commission_ledger ENABLE TRIGGER trg_worker_commission_ledger_immutable;

    DELETE FROM public.payment_receipts;
    DELETE FROM public.payout_requests;
    DELETE FROM public.worker_earnings;
    DELETE FROM public.invoices;
    DELETE FROM public.transactions;
    DELETE FROM public.payments;
    DELETE FROM public.reconciliation_runs;
    DELETE FROM public.maker_checker_approvals;

    -- 4. Operations, projects & OTPs
    DELETE FROM public.service_request_otps;
    DELETE FROM public.tasks;
    DELETE FROM public.team_members;
    DELETE FROM public.teams;
    DELETE FROM public.project_milestones;
    DELETE FROM public.projects;
    DELETE FROM public.service_requests;
    DELETE FROM public.match_results;
    DELETE FROM public.requirement_analyses;
    DELETE FROM public.requirement_skills;
    DELETE FROM public.requirements;

    -- 5. Organization, Worker, Staff & Customer profiles & sessions
    DELETE FROM public.staff_attendance;
    DELETE FROM public.staff_leave_requests;
    DELETE FROM public.staff_schedules;
    DELETE FROM public.staff_tasks;
    DELETE FROM public.staff_invitations;
    DELETE FROM public.staff_profiles;
    DELETE FROM public.job_applications;
    DELETE FROM public.job_postings;
    DELETE FROM public.internal_announcements;
    DELETE FROM public.email_delivery_logs;
    DELETE FROM public.file_metadata;
    DELETE FROM public.availability_slots;
    DELETE FROM public.certificates;
    DELETE FROM public.portfolio_items;
    DELETE FROM public.worker_skills;
    DELETE FROM public.verifications;
    DELETE FROM public.worker_profiles;
    DELETE FROM public.customer_profiles;
    DELETE FROM public.organization_members;
    DELETE FROM public.organization_profiles;
    DELETE FROM public.user_addresses;
    DELETE FROM public.user_sessions;

    -- 6. Non-primary-super-admin accounts & telemetry
    DELETE FROM public.admin_invitations;
    DELETE FROM public.webauthn_challenges;
    DELETE FROM public.security_incidents;
    DELETE FROM public.admin_login_events
    WHERE NOT (user_id = ANY(v_primary_admin_uids));

    DELETE FROM public.admin_passkeys
    WHERE NOT (user_id = ANY(v_primary_admin_uids));

    DELETE FROM public.user_permission_overrides
    WHERE NOT (user_id = ANY(v_primary_admin_uids));

    DELETE FROM public.admin_branch_assignments
    WHERE NOT (user_id = ANY(v_primary_admin_uids));

    DELETE FROM public.admin_profiles
    WHERE NOT (user_id = ANY(v_primary_admin_uids));

    DELETE FROM public.user_roles
    WHERE NOT (user_id = ANY(v_primary_admin_uids));

    DELETE FROM public.users
    WHERE NOT (user_id = ANY(v_primary_admin_uids));
END $$;
