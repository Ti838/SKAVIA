-- The app offers "Cancel booking" while payment is due, but the server refused
-- it, so a customer who had agreed a price could not get out of the booking.
-- Same function as before; only the list of statuses that can be cancelled
-- changed. A payment already held still creates a refund request.
CREATE OR REPLACE FUNCTION public.transition_service_request_status(
    p_service_request_id UUID,
    p_new_status VARCHAR,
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
    v_is_client BOOLEAN := FALSE;
    v_is_worker BOOLEAN := FALSE;
    v_clean_status VARCHAR;
    v_payment RECORD;
    v_refund_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'UNAUTHENTICATED', 'error', 'Authentication required.');
    END IF;

    IF p_service_request_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_REQUEST', 'error', 'Service request ID is required.');
    END IF;

    v_clean_status := trim(COALESCE(p_new_status, ''));
    IF v_clean_status NOT IN ('Accepted', 'Rejected', 'In Progress', 'Cancelled') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_TARGET_STATUS', 'error', format('Transition to status "%s" is not permitted.', v_clean_status));
    END IF;

    SELECT * INTO v_req
    FROM public.service_requests
    WHERE service_request_id = p_service_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'NOT_FOUND', 'error', 'Booking request not found.');
    END IF;

    SELECT wp.user_id INTO v_worker_uid
    FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = v_req.worker_profile_id;

    v_is_client := (v_req.client_id = v_uid);
    v_is_worker := (v_worker_uid = v_uid);

    IF NOT v_is_client AND NOT v_is_worker THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'FORBIDDEN', 'error', 'You are not authorized to transition this booking.');
    END IF;

    IF v_req.status = v_clean_status THEN
        RETURN jsonb_build_object('success', true, 'idempotent', true, 'service_request_id', p_service_request_id, 'status', v_req.status);
    END IF;

    IF v_req.status IN ('Completed', 'Cancelled', 'Rejected') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'TERMINAL_STATE', 'error', format('Booking is already in terminal state "%s".', v_req.status));
    END IF;

    IF v_clean_status IN ('Accepted', 'Rejected') THEN
        IF NOT v_is_worker OR v_req.status <> 'Requested' THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ILLEGAL_TRANSITION', 'error', format('Only the assigned specialist may move Requested -> %s.', v_clean_status));
        END IF;
    ELSIF v_clean_status = 'In Progress' THEN
        IF NOT v_is_worker OR v_req.status NOT IN ('Accepted', 'In Progress') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ILLEGAL_TRANSITION', 'error', 'Only the assigned specialist may mark an Accepted booking In Progress.');
        END IF;
    ELSIF v_clean_status = 'Cancelled' THEN
        IF v_req.status NOT IN ('Requested', 'AwaitingPayment', 'Accepted') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ILLEGAL_TRANSITION', 'error', 'Bookings already In Progress require Admin Dispute Resolution rather than self-cancellation.');
        END IF;
    END IF;

    UPDATE public.service_requests
    SET status = v_clean_status,
        cancellation_reason = CASE WHEN v_clean_status IN ('Cancelled', 'Rejected') THEN NULLIF(trim(COALESCE(p_reason, '')), '') ELSE cancellation_reason END,
        cancelled_by = CASE WHEN v_clean_status IN ('Cancelled', 'Rejected') THEN v_uid ELSE cancelled_by END,
        updated_at = v_now
    WHERE service_request_id = p_service_request_id;

    IF v_clean_status IN ('Cancelled', 'Rejected') THEN
        SELECT p.* INTO v_payment
        FROM public.payments p
        WHERE p.service_request_id = p_service_request_id
          AND p.status IN ('EscrowHeld', 'Completed')
          AND COALESCE(p.gateway_name, '') <> 'Cash on Completion'
        ORDER BY p.created_at DESC
        LIMIT 1;

        IF FOUND THEN
            INSERT INTO public.refund_requests (payment_id, refund_amount, reason, status, idempotency_key, requested_by)
            VALUES (
                v_payment.payment_id,
                v_payment.total_amount,
                COALESCE(NULLIF(trim(COALESCE(p_reason, '')), ''), 'Booking cancelled prior to service start'),
                'Requested',
                'cancel-sr-' || p_service_request_id::text,
                v_uid
            )
            ON CONFLICT (idempotency_key) DO NOTHING
            RETURNING refund_id INTO v_refund_id;

            IF v_refund_id IS NULL THEN
                SELECT refund_id INTO v_refund_id
                FROM public.refund_requests
                WHERE idempotency_key = 'cancel-sr-' || p_service_request_id::text;
            END IF;
        END IF;
    END IF;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        CASE WHEN v_is_client THEN v_worker_uid ELSE v_req.client_id END,
        CASE v_clean_status
            WHEN 'Accepted' THEN 'Booking Accepted'
            WHEN 'Rejected' THEN 'Booking Declined'
            WHEN 'In Progress' THEN 'Specialist Started Work'
            ELSE 'Booking Cancelled'
        END,
        CASE v_clean_status
            WHEN 'Accepted' THEN 'Your specialist accepted the booking and is preparing.'
            WHEN 'Rejected' THEN 'The specialist could not accept this booking.'
            WHEN 'In Progress' THEN 'Your specialist is en route or has begun work on site.'
            ELSE COALESCE(NULLIF(trim(COALESCE(p_reason, '')), ''), 'This booking has been cancelled.')
        END,
        'booking_update',
        p_service_request_id
    );

    RETURN jsonb_build_object('success', true, 'service_request_id', p_service_request_id, 'status', v_clean_status, 'refund_id', v_refund_id);
END;
$$;
