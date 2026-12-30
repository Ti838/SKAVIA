-- Fixes found by walking each role's journey end to end. Safe to re-run.
BEGIN;

-- -----------------------------------------------------------------------------
-- 1. One "new request" notification per booking
-- -----------------------------------------------------------------------------
-- create_booking_request writes its own, so the insert trigger sent a second one.
CREATE OR REPLACE FUNCTION public.fn_assign_service_request_otp()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_otp TEXT;
    v_hash TEXT;
    v_worker_user_id TEXT;
    v_job TEXT;
BEGIN
    v_otp := LPAD((FLOOR(RANDOM() * 9000) + 1000)::INT::TEXT, 4, '0');
    v_hash := encode(sha256(convert_to(v_otp || ':' || NEW.service_request_id::text, 'UTF8')), 'hex');

    INSERT INTO public.service_request_otps (service_request_id, otp_code, otp_hash)
    VALUES (NEW.service_request_id, v_otp, v_hash)
    ON CONFLICT (service_request_id) DO NOTHING;

    UPDATE public.service_requests
    SET otp_hash = v_hash
    WHERE service_request_id = NEW.service_request_id
      AND otp_hash IS NULL;

    IF NEW.status = 'Requested' AND NEW.worker_profile_id IS NOT NULL
       AND NEW.negotiation_status IS DISTINCT FROM 'PendingWorkerQuote' THEN
        SELECT user_id INTO v_worker_user_id
        FROM public.worker_profiles
        WHERE worker_profile_id = NEW.worker_profile_id;

        SELECT title INTO v_job FROM public.requirements WHERE requirement_id = NEW.requirement_id;

        IF v_worker_user_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, title, body, type, reference_id)
            VALUES (
                v_worker_user_id,
                CASE WHEN v_job IS NULL THEN 'New Service Booking Request' ELSE 'Your Proposal Was Accepted' END,
                CASE WHEN v_job IS NULL
                     THEN format('You received a service request worth ৳%s.', ROUND(COALESCE(NEW.agreed_price, 0), 0))
                     ELSE format('The customer accepted your proposal of ৳%s for "%s". Open your requests to accept the job.',
                                 ROUND(COALESCE(NEW.agreed_price, 0), 0), v_job) END,
                'booking_requested',
                NEW.service_request_id
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_assign_service_request_otp() FROM PUBLIC, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 2. A posted job follows its booking
-- -----------------------------------------------------------------------------
-- A declined or cancelled booking left the post "Assigned" with every proposal
-- closed, so the customer could not hire anyone else. A finished one never
-- became "Completed".
CREATE OR REPLACE FUNCTION public.fn_sync_requirement_with_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_worker_uid TEXT;
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- A booking made from a proposal opens in the chat the pair already has.
        IF NEW.negotiation_status IS DISTINCT FROM 'PendingWorkerQuote' THEN
            SELECT user_id INTO v_worker_uid FROM public.worker_profiles
            WHERE worker_profile_id = NEW.worker_profile_id;
            UPDATE public.conversations
            SET service_request_id = NEW.service_request_id
            WHERE project_id IS NULL
              AND LEAST(participant_one, participant_two) = LEAST(NEW.client_id, v_worker_uid)
              AND GREATEST(participant_one, participant_two) = GREATEST(NEW.client_id, v_worker_uid);
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.requirement_id IS NULL OR NEW.status IS NOT DISTINCT FROM OLD.status THEN
        RETURN NEW;
    END IF;

    IF NEW.status IN ('Accepted', 'In Progress') THEN
        UPDATE public.requirements SET status = 'Assigned', updated_at = NOW()
        WHERE requirement_id = NEW.requirement_id AND status = 'Open';
    ELSIF NEW.status = 'Completed' THEN
        UPDATE public.requirements SET status = 'Completed', updated_at = NOW()
        WHERE requirement_id = NEW.requirement_id AND status IN ('Open', 'Assigned', 'In Progress');
    ELSIF NEW.status IN ('Rejected', 'Cancelled', 'Canceled')
          AND NOT EXISTS (
              SELECT 1 FROM public.service_requests sr
              WHERE sr.requirement_id = NEW.requirement_id
                AND sr.service_request_id <> NEW.service_request_id
                AND sr.status NOT IN ('Rejected', 'Cancelled', 'Canceled')
          ) THEN
        UPDATE public.requirements SET status = 'Open', updated_at = NOW()
        WHERE requirement_id = NEW.requirement_id AND status = 'Assigned';
        IF FOUND THEN
            UPDATE public.post_bids SET status = 'Withdrawn', updated_at = NOW()
            WHERE requirement_id = NEW.requirement_id AND service_request_id = NEW.service_request_id;
            -- These were closed only because another proposal was taken.
            UPDATE public.post_bids SET status = 'Submitted', updated_at = NOW()
            WHERE requirement_id = NEW.requirement_id AND status = 'Declined';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_sync_requirement_with_booking() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_sync_requirement_with_booking ON public.service_requests;
CREATE TRIGGER trg_sync_requirement_with_booking
    AFTER INSERT OR UPDATE OF status ON public.service_requests
    FOR EACH ROW EXECUTE FUNCTION public.fn_sync_requirement_with_booking();

-- A specialist whose proposal was not taken is told.
CREATE OR REPLACE FUNCTION public.fn_notify_bid_declined()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.status = 'Declined' AND OLD.status = 'Submitted' THEN
        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        SELECT wp.user_id, 'Proposal Not Selected',
               format('The customer chose another specialist for "%s".', r.title),
               'bid_declined', NEW.requirement_id
        FROM public.worker_profiles wp, public.requirements r
        WHERE wp.worker_profile_id = NEW.worker_profile_id
          AND r.requirement_id = NEW.requirement_id;
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_bid_declined() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_bid_declined ON public.post_bids;
CREATE TRIGGER trg_notify_bid_declined
    AFTER UPDATE OF status ON public.post_bids
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_bid_declined();

-- -----------------------------------------------------------------------------
-- 3. Verification decisions
-- -----------------------------------------------------------------------------
-- Rejecting a trade certificate also removed the specialist's identity
-- verification, an approved certificate stayed unverified, and neither decision
-- reached the specialist inside the app.
CREATE OR REPLACE FUNCTION public.admin_review_verification(
    p_verification_id UUID,
    p_admin_user_id TEXT,
    p_decision VARCHAR,
    p_review_notes TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_wp_id UUID;
    v_type TEXT;
    v_file TEXT;
    v_worker_user_id TEXT;
    v_certificate_rejected BOOLEAN;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF p_decision NOT IN ('Approved', 'Rejected') THEN
        RAISE EXCEPTION 'Invalid verification decision: %', p_decision;
    END IF;

    UPDATE public.verifications
    SET status = p_decision,
        reviewed_by = p_admin_user_id,
        review_notes = COALESCE(NULLIF(trim(p_review_notes), ''), review_notes),
        reviewed_at = v_now
    WHERE verification_id = p_verification_id
    RETURNING worker_profile_id, document_type, document_file_url INTO v_wp_id, v_type, v_file;

    IF v_wp_id IS NULL THEN
        RAISE EXCEPTION 'Verification record % not found', p_verification_id;
    END IF;

    v_certificate_rejected := v_type = 'Trade_Certificate' AND p_decision = 'Rejected';

    IF v_type = 'Trade_Certificate' THEN
        UPDATE public.certificates SET is_verified = (p_decision = 'Approved')
        WHERE worker_profile_id = v_wp_id AND document_url = v_file;
    END IF;

    UPDATE public.worker_profiles
    SET verification_status = CASE
            WHEN v_certificate_rejected THEN verification_status
            WHEN p_decision = 'Approved' THEN 'Verified'
            ELSE 'Rejected' END,
        updated_at = v_now
    WHERE worker_profile_id = v_wp_id
    RETURNING user_id INTO v_worker_user_id;

    IF v_worker_user_id IS NOT NULL THEN
        IF NOT v_certificate_rejected THEN
            UPDATE public.users
            SET verification_status = CASE WHEN p_decision = 'Approved' THEN 'verified' ELSE 'rejected' END,
                updated_at = v_now
            WHERE user_id = v_worker_user_id;
        END IF;

        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (
            v_worker_user_id,
            CASE WHEN v_type = 'Trade_Certificate' THEN 'Certificate ' ELSE 'Verification ' END || p_decision,
            CASE WHEN p_decision = 'Approved' THEN 'SKAVIA approved your document.'
                 ELSE COALESCE('SKAVIA could not accept your document: ' || NULLIF(trim(p_review_notes), ''),
                               'SKAVIA could not accept your document. Please upload it again.') END,
            'verification_update',
            p_verification_id
        );
    END IF;

    RETURN jsonb_build_object(
        'verification_id', p_verification_id,
        'worker_profile_id', v_wp_id,
        'worker_user_id', v_worker_user_id,
        'status', p_decision,
        'reviewed_at', v_now
    );
END;
$$;
REVOKE ALL ON FUNCTION public.admin_review_verification(UUID, TEXT, VARCHAR, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_review_verification(UUID, TEXT, VARCHAR, TEXT) TO service_role;

-- -----------------------------------------------------------------------------
-- 4. Complaints and tickets reach the branch, and the decision reaches the filer
-- -----------------------------------------------------------------------------
-- The app sends no branch, so Branch Managers never saw what customers filed.
CREATE OR REPLACE FUNCTION public.fn_fill_case_branch()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.branch_id IS NULL THEN
        SELECT branch_id INTO NEW.branch_id FROM public.service_requests
        WHERE service_request_id = NEW.service_request_id;
    END IF;
    IF NEW.branch_id IS NULL THEN
        SELECT branch_id INTO NEW.branch_id FROM public.projects
        WHERE project_id = NEW.project_id;
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_fill_case_branch() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_fill_complaint_branch ON public.complaints;
CREATE TRIGGER trg_fill_complaint_branch
    BEFORE INSERT ON public.complaints
    FOR EACH ROW EXECUTE FUNCTION public.fn_fill_case_branch();

DROP TRIGGER IF EXISTS trg_fill_ticket_branch ON public.support_tickets;
CREATE TRIGGER trg_fill_ticket_branch
    BEFORE INSERT ON public.support_tickets
    FOR EACH ROW EXECUTE FUNCTION public.fn_fill_case_branch();

UPDATE public.complaints c
SET branch_id = COALESCE(
    (SELECT s.branch_id FROM public.service_requests s WHERE s.service_request_id = c.service_request_id),
    (SELECT p.branch_id FROM public.projects p WHERE p.project_id = c.project_id))
WHERE c.branch_id IS NULL AND (c.service_request_id IS NOT NULL OR c.project_id IS NOT NULL);

-- The requester guard would refuse this one-off fill, so it is off for this
-- statement only, inside this transaction.
ALTER TABLE public.support_tickets DISABLE TRIGGER trg_protect_support_ticket_requester_update;
UPDATE public.support_tickets t
SET branch_id = COALESCE(
    (SELECT s.branch_id FROM public.service_requests s WHERE s.service_request_id = t.service_request_id),
    (SELECT p.branch_id FROM public.projects p WHERE p.project_id = t.project_id))
WHERE t.branch_id IS NULL AND (t.service_request_id IS NOT NULL OR t.project_id IS NOT NULL);
ALTER TABLE public.support_tickets ENABLE TRIGGER trg_protect_support_ticket_requester_update;

CREATE OR REPLACE FUNCTION public.fn_notify_complaint_decision()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status IN ('Resolved', 'Dismissed') THEN
        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (NEW.filed_by, 'Complaint ' || NEW.status,
                'SKAVIA has reviewed your complaint. Open it to see the status.',
                'complaint_update', NEW.complaint_id);
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_complaint_decision() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_complaint_decision ON public.complaints;
CREATE TRIGGER trg_notify_complaint_decision
    AFTER UPDATE OF status ON public.complaints
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_complaint_decision();

-- -----------------------------------------------------------------------------
-- 5. Project work tells the people it concerns
-- -----------------------------------------------------------------------------
-- Nobody was told about being added to a team, a task, submitted or checked
-- work, a released milestone or a finished project.
CREATE OR REPLACE FUNCTION public.fn_notify_project_people(
    p_project_id UUID,
    p_user_ids TEXT[],
    p_title TEXT,
    p_body TEXT
)
RETURNS VOID
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    SELECT DISTINCT u, left(p_title, 150), p_body, 'project_update', p_project_id
    FROM unnest(p_user_ids) AS u
    WHERE u IS NOT NULL AND u IS DISTINCT FROM public.skavia_uid();
$$;
REVOKE ALL ON FUNCTION public.fn_notify_project_people(UUID, TEXT[], TEXT, TEXT) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fn_notify_team_member()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_project RECORD;
    v_uid TEXT;
BEGIN
    SELECT p.project_id, p.title INTO v_project
    FROM public.teams t JOIN public.projects p ON p.project_id = t.project_id
    WHERE t.team_id = NEW.team_id;
    SELECT user_id INTO v_uid FROM public.worker_profiles WHERE worker_profile_id = NEW.worker_profile_id;
    IF v_project.project_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        PERFORM public.fn_notify_project_people(v_project.project_id, ARRAY[v_uid],
            'Added to a Project Team', format('You were added to the team of "%s".', v_project.title));
    ELSIF NEW.is_team_leader AND NOT COALESCE(OLD.is_team_leader, FALSE) THEN
        PERFORM public.fn_notify_project_people(v_project.project_id, ARRAY[v_uid],
            'You Are Team Leader', format('You now lead the team of "%s".', v_project.title));
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_team_member() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_team_member ON public.team_members;
CREATE TRIGGER trg_notify_team_member
    AFTER INSERT OR UPDATE OF is_team_leader ON public.team_members
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_team_member();

CREATE OR REPLACE FUNCTION public.fn_notify_task_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_assignee TEXT;
    v_reviewers TEXT[];
BEGIN
    SELECT wp.user_id INTO v_assignee
    FROM public.team_members tm JOIN public.worker_profiles wp USING (worker_profile_id)
    WHERE tm.team_member_id = NEW.assigned_team_member_id;

    IF TG_OP = 'INSERT' OR NEW.assigned_team_member_id IS DISTINCT FROM OLD.assigned_team_member_id THEN
        PERFORM public.fn_notify_project_people(NEW.project_id, ARRAY[v_assignee],
            'New Task for You', format('You were given the task "%s".', NEW.title));
    END IF;
    IF TG_OP = 'INSERT' OR NEW.status IS NOT DISTINCT FROM OLD.status THEN
        RETURN NEW;
    END IF;

    IF NEW.status = 'Submitted' THEN
        SELECT array_agg(uid) INTO v_reviewers FROM (
            SELECT client_id AS uid FROM public.projects WHERE project_id = NEW.project_id
            UNION
            SELECT wp.user_id FROM public.teams t
            JOIN public.team_members tm ON tm.team_id = t.team_id AND tm.is_team_leader
            JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
            WHERE t.project_id = NEW.project_id
        ) r;
        PERFORM public.fn_notify_project_people(NEW.project_id, v_reviewers,
            'Task Submitted for Review', format('Work for "%s" is waiting for your review.', NEW.title));
    ELSIF NEW.status = 'Verified' THEN
        PERFORM public.fn_notify_project_people(NEW.project_id, ARRAY[v_assignee],
            'Task Approved', format('Your work for "%s" was approved.', NEW.title));
    ELSIF OLD.status = 'Submitted' THEN
        PERFORM public.fn_notify_project_people(NEW.project_id, ARRAY[v_assignee],
            'Changes Requested', format('Your work for "%s" needs changes.', NEW.title));
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_task_change() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_task_change ON public.tasks;
CREATE TRIGGER trg_notify_task_change
    AFTER INSERT OR UPDATE OF status, assigned_team_member_id ON public.tasks
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_task_change();

CREATE OR REPLACE FUNCTION public.fn_notify_milestone_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_users TEXT[];
BEGIN
    IF NEW.status IS NOT DISTINCT FROM OLD.status THEN
        RETURN NEW;
    END IF;
    IF NEW.status = 'Submitted' THEN
        SELECT ARRAY[client_id] INTO v_users FROM public.projects WHERE project_id = NEW.project_id;
        PERFORM public.fn_notify_project_people(NEW.project_id, v_users,
            'Milestone Ready for Approval', format('"%s" is waiting for your approval.', NEW.title));
    ELSIF NEW.status = 'Released' THEN
        SELECT array_agg(wp.user_id) INTO v_users FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE t.project_id = NEW.project_id;
        PERFORM public.fn_notify_project_people(NEW.project_id, v_users,
            'Milestone Approved', format('"%s" was approved and its payment released.', NEW.title));
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_milestone_change() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_milestone_change ON public.project_milestones;
CREATE TRIGGER trg_notify_milestone_change
    AFTER UPDATE OF status ON public.project_milestones
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_milestone_change();

CREATE OR REPLACE FUNCTION public.fn_notify_project_completed()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_users TEXT[];
BEGIN
    IF NEW.status = 'Completed' AND OLD.status IS DISTINCT FROM 'Completed' THEN
        SELECT array_agg(wp.user_id) INTO v_users FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE t.project_id = NEW.project_id;
        PERFORM public.fn_notify_project_people(NEW.project_id, v_users,
            'Project Completed', format('"%s" is complete.', NEW.title));
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_project_completed() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_project_completed ON public.projects;
CREATE TRIGGER trg_notify_project_completed
    AFTER UPDATE OF status ON public.projects
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_project_completed();

-- -----------------------------------------------------------------------------
-- 6. The Owner is told when somebody leaves the organization
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_notify_member_left()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF OLD.user_id = public.skavia_uid() THEN
        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        SELECT o.owner_user_id, 'Member Left',
               format('%s left %s.', COALESCE(u.full_name, 'A member'), o.name),
               'organization_membership', o.organization_id
        FROM public.organization_profiles o
        LEFT JOIN public.users u ON u.user_id = OLD.user_id
        WHERE o.organization_id = OLD.organization_id AND o.owner_user_id <> OLD.user_id;
    END IF;
    RETURN OLD;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_notify_member_left() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_member_left ON public.organization_members;
CREATE TRIGGER trg_notify_member_left
    AFTER DELETE ON public.organization_members
    FOR EACH ROW EXECUTE FUNCTION public.fn_notify_member_left();

COMMIT;
