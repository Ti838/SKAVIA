-- 1. Saved specialists: a private list per person.
-- 2. Blocking: stops chat messages in both directions between two people.
-- 3. Rescheduling: one side proposes a new time and the other side accepts it.

-- ---------------------------------------------------------------------------
-- 1. Saved specialists
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.saved_workers (
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, worker_profile_id)
);
CREATE INDEX IF NOT EXISTS idx_saved_workers_worker ON public.saved_workers(worker_profile_id);

ALTER TABLE public.saved_workers ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.saved_workers FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, DELETE ON public.saved_workers TO authenticated;
GRANT ALL ON public.saved_workers TO service_role;

DROP POLICY IF EXISTS "Saved Workers Owner Access" ON public.saved_workers;
CREATE POLICY "Saved Workers Owner Access" ON public.saved_workers
    FOR ALL TO authenticated
    USING (user_id = (SELECT public.skavia_uid()))
    WITH CHECK (user_id = (SELECT public.skavia_uid()));

-- ---------------------------------------------------------------------------
-- 2. Blocking
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_blocks (
    blocker_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    blocked_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_id, blocked_id),
    CHECK (blocker_id <> blocked_id)
);
CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked ON public.user_blocks(blocked_id);

ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.user_blocks FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, DELETE ON public.user_blocks TO authenticated;
GRANT ALL ON public.user_blocks TO service_role;

-- Only the person who blocked can see the row, so the other side is not told.
DROP POLICY IF EXISTS "User Blocks Owner Access" ON public.user_blocks;
CREATE POLICY "User Blocks Owner Access" ON public.user_blocks
    FOR ALL TO authenticated
    USING (blocker_id = (SELECT public.skavia_uid()))
    WITH CHECK (blocker_id = (SELECT public.skavia_uid()));

-- Answers only for a conversation the caller takes part in.
CREATE OR REPLACE FUNCTION public.is_conversation_blocked(p_conversation_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.conversations c
        JOIN public.user_blocks b
          ON (b.blocker_id = c.participant_one AND b.blocked_id = c.participant_two)
          OR (b.blocker_id = c.participant_two AND b.blocked_id = c.participant_one)
        WHERE c.conversation_id = p_conversation_id
          AND public.skavia_uid() IN (c.participant_one, c.participant_two)
    );
$$;
REVOKE ALL ON FUNCTION public.is_conversation_blocked(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_conversation_blocked(UUID) TO authenticated, service_role;

-- Restrictive: this must pass in addition to the existing insert policy.
DROP POLICY IF EXISTS "Messages Not Blocked" ON public.messages;
CREATE POLICY "Messages Not Blocked" ON public.messages
    AS RESTRICTIVE
    FOR INSERT TO authenticated
    WITH CHECK (NOT public.is_conversation_blocked(conversation_id));

-- ---------------------------------------------------------------------------
-- 3. Rescheduling
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.booking_reschedule_requests (
    reschedule_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    service_request_id UUID NOT NULL REFERENCES public.service_requests(service_request_id) ON DELETE CASCADE,
    requested_by TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    previous_at TIMESTAMPTZ,
    proposed_at TIMESTAMPTZ NOT NULL,
    reason TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending'
        CHECK (status IN ('Pending', 'Accepted', 'Declined', 'Withdrawn')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    responded_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_reschedule_booking
    ON public.booking_reschedule_requests(service_request_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_reschedule_requested_by
    ON public.booking_reschedule_requests(requested_by);
CREATE UNIQUE INDEX IF NOT EXISTS uq_reschedule_one_pending
    ON public.booking_reschedule_requests(service_request_id) WHERE status = 'Pending';

ALTER TABLE public.booking_reschedule_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.booking_reschedule_requests FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.booking_reschedule_requests TO authenticated;
GRANT ALL ON public.booking_reschedule_requests TO service_role;

-- The booking's own policy decides who can see it: the customer and specialist.
DROP POLICY IF EXISTS "Reschedule Requests Participant Read" ON public.booking_reschedule_requests;
CREATE POLICY "Reschedule Requests Participant Read" ON public.booking_reschedule_requests
    FOR SELECT TO authenticated
    USING (EXISTS (
        SELECT 1 FROM public.service_requests sr
        WHERE sr.service_request_id = booking_reschedule_requests.service_request_id
    ));

CREATE OR REPLACE FUNCTION public.request_booking_reschedule(
    p_service_request_id UUID,
    p_proposed_at TIMESTAMPTZ,
    p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_req public.service_requests%ROWTYPE;
    v_worker_uid TEXT;
    v_pending public.booking_reschedule_requests%ROWTYPE;
    v_id UUID;
    v_apply_now BOOLEAN;
BEGIN
    IF COALESCE(v_uid, '') = '' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'UNAUTHENTICATED', 'error', 'Authentication required.');
    END IF;

    SELECT * INTO v_req FROM public.service_requests
    WHERE service_request_id = p_service_request_id FOR UPDATE;
    SELECT wp.user_id INTO v_worker_uid FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = v_req.worker_profile_id;

    -- The same answer for a missing booking and someone else's booking.
    IF v_req.service_request_id IS NULL
       OR (v_req.client_id IS DISTINCT FROM v_uid AND v_worker_uid IS DISTINCT FROM v_uid) THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'NOT_FOUND', 'error', 'Booking request not found.');
    END IF;
    IF v_req.status NOT IN ('Requested', 'AwaitingPayment', 'Accepted') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'NOT_ALLOWED', 'error', 'The time can only be changed before the work starts.');
    END IF;
    IF p_proposed_at IS NULL OR p_proposed_at <= NOW() OR p_proposed_at > NOW() + INTERVAL '90 days' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_TIME', 'error', 'Choose a time within the next 90 days.');
    END IF;
    IF p_proposed_at = v_req.scheduled_at THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'SAME_TIME', 'error', 'The booking is already at this time.');
    END IF;

    SELECT * INTO v_pending FROM public.booking_reschedule_requests
    WHERE service_request_id = p_service_request_id AND status = 'Pending' FOR UPDATE;
    IF v_pending.reschedule_id IS NOT NULL THEN
        IF v_pending.requested_by <> v_uid THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ANSWER_FIRST', 'error', 'Answer the time already proposed first.');
        END IF;
        UPDATE public.booking_reschedule_requests
        SET status = 'Withdrawn', responded_at = NOW()
        WHERE reschedule_id = v_pending.reschedule_id;
    END IF;

    -- Before the specialist accepts, the customer may simply pick another time.
    v_apply_now := v_req.status = 'Requested' AND v_req.client_id = v_uid;

    INSERT INTO public.booking_reschedule_requests
        (service_request_id, requested_by, previous_at, proposed_at, reason, status, responded_at)
    VALUES
        (p_service_request_id, v_uid, v_req.scheduled_at, p_proposed_at,
         NULLIF(LEFT(TRIM(COALESCE(p_reason, '')), 300), ''),
         CASE WHEN v_apply_now THEN 'Accepted' ELSE 'Pending' END,
         CASE WHEN v_apply_now THEN NOW() END)
    RETURNING reschedule_id INTO v_id;

    IF v_apply_now THEN
        UPDATE public.service_requests SET scheduled_at = p_proposed_at, updated_at = NOW()
        WHERE service_request_id = p_service_request_id;
    END IF;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        CASE WHEN v_req.client_id = v_uid THEN v_worker_uid ELSE v_req.client_id END,
        CASE WHEN v_apply_now THEN 'Booking time changed' ELSE 'New time proposed' END,
        CASE WHEN v_apply_now THEN 'The customer changed the time of this booking.'
             ELSE 'Open the booking to accept or decline the new time.' END,
        'booking_update',
        p_service_request_id
    );

    RETURN jsonb_build_object('success', true, 'reschedule_id', v_id, 'applied', v_apply_now);
END;
$$;

CREATE OR REPLACE FUNCTION public.respond_booking_reschedule(
    p_reschedule_id UUID,
    p_action TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_booking_id UUID;
    v_row public.booking_reschedule_requests%ROWTYPE;
    v_req public.service_requests%ROWTYPE;
    v_worker_uid TEXT;
    v_status TEXT;
BEGIN
    IF COALESCE(v_uid, '') = '' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'UNAUTHENTICATED', 'error', 'Authentication required.');
    END IF;
    v_status := CASE p_action WHEN 'accept' THEN 'Accepted' WHEN 'decline' THEN 'Declined' WHEN 'withdraw' THEN 'Withdrawn' END;
    IF v_status IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_ACTION', 'error', 'Unknown action.');
    END IF;

    -- Lock the booking first, in the same order as request_booking_reschedule.
    SELECT service_request_id INTO v_booking_id FROM public.booking_reschedule_requests
    WHERE reschedule_id = p_reschedule_id;
    SELECT * INTO v_req FROM public.service_requests
    WHERE service_request_id = v_booking_id FOR UPDATE;
    SELECT * INTO v_row FROM public.booking_reschedule_requests
    WHERE reschedule_id = p_reschedule_id FOR UPDATE;
    SELECT wp.user_id INTO v_worker_uid FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = v_req.worker_profile_id;

    IF v_row.reschedule_id IS NULL
       OR (v_req.client_id IS DISTINCT FROM v_uid AND v_worker_uid IS DISTINCT FROM v_uid) THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'NOT_FOUND', 'error', 'Booking request not found.');
    END IF;
    IF v_row.status <> 'Pending' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'ALREADY_ANSWERED', 'error', 'This proposal was already answered.');
    END IF;
    IF (v_status = 'Withdrawn') <> (v_row.requested_by = v_uid) THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'FORBIDDEN', 'error', 'Only the other person can answer this proposal.');
    END IF;
    IF v_status = 'Accepted' THEN
        IF v_req.status NOT IN ('Requested', 'AwaitingPayment', 'Accepted') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'NOT_ALLOWED', 'error', 'The time can only be changed before the work starts.');
        END IF;
        IF v_row.proposed_at <= NOW() THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_TIME', 'error', 'The proposed time has passed.');
        END IF;
        UPDATE public.service_requests SET scheduled_at = v_row.proposed_at, updated_at = NOW()
        WHERE service_request_id = v_booking_id;
    END IF;

    UPDATE public.booking_reschedule_requests
    SET status = v_status, responded_at = NOW()
    WHERE reschedule_id = p_reschedule_id;

    IF v_status <> 'Withdrawn' THEN
        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (
            v_row.requested_by,
            CASE v_status WHEN 'Accepted' THEN 'New time accepted' ELSE 'New time declined' END,
            CASE v_status WHEN 'Accepted' THEN 'Your booking has moved to the time you proposed.'
                          ELSE 'The booking stays at its earlier time.' END,
            'booking_update',
            v_booking_id
        );
    END IF;

    RETURN jsonb_build_object('success', true, 'status', v_status);
END;
$$;

REVOKE ALL ON FUNCTION public.request_booking_reschedule(UUID, TIMESTAMPTZ, TEXT) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.respond_booking_reschedule(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_booking_reschedule(UUID, TIMESTAMPTZ, TEXT) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.respond_booking_reschedule(UUID, TEXT) TO authenticated, service_role;

-- Without this, either side could still move the time with a direct update and
-- skip the other person's agreement. Not SECURITY DEFINER on purpose:
-- current_user has to be the caller's role.
CREATE OR REPLACE FUNCTION public.protect_service_request_schedule()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated')
       AND NEW.scheduled_at IS DISTINCT FROM OLD.scheduled_at THEN
        RAISE EXCEPTION 'Propose a new time instead of changing it directly.' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.protect_service_request_schedule() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_service_request_schedule ON public.service_requests;
CREATE TRIGGER trg_protect_service_request_schedule
    BEFORE UPDATE OF scheduled_at ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_service_request_schedule();
