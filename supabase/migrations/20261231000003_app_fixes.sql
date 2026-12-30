-- App fixes. Additive and safe to run twice.

BEGIN;

-- 1. "On the way" is not the start of work. It is recorded on its own so the
-- booking stays Accepted until the specialist arrives and starts.
ALTER TABLE public.service_requests ADD COLUMN IF NOT EXISTS en_route_at TIMESTAMPTZ;

CREATE OR REPLACE FUNCTION public.mark_booking_on_the_way(p_service_request_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_req RECORD;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT sr.*, wp.user_id AS worker_user_id INTO v_req
    FROM public.service_requests sr
    JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    WHERE sr.service_request_id = p_service_request_id
    FOR UPDATE OF sr;

    IF NOT FOUND OR v_req.worker_user_id <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the assigned specialist may update this booking.');
    END IF;
    IF v_req.status <> 'Accepted' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only an accepted booking can be marked on the way.');
    END IF;
    IF COALESCE(v_req.agreed_price, 0) <= 0 OR COALESCE(v_req.negotiation_status, 'None') NOT IN ('None', 'Agreed') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PRICE_NOT_AGREED', 'error', 'The price is not agreed yet. Agree the price in booking chat before starting work.');
    END IF;
    IF COALESCE(v_req.payment_status, 'Unpaid') NOT IN ('EscrowHeld', 'CashPending') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_REQUIRED', 'error', 'Payment is not arranged yet. Ask the customer to pay online or choose cash before starting work.');
    END IF;
    IF v_req.en_route_at IS NOT NULL THEN
        RETURN jsonb_build_object('success', true, 'idempotent', true);
    END IF;

    UPDATE public.service_requests
    SET en_route_at = NOW(), updated_at = NOW()
    WHERE service_request_id = p_service_request_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (v_req.client_id, 'Specialist On The Way', 'Your specialist is on the way to you.', 'booking_update', p_service_request_id);

    RETURN jsonb_build_object('success', true);
END;
$$;

REVOKE ALL ON FUNCTION public.mark_booking_on_the_way(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_booking_on_the_way(UUID) TO authenticated;

-- 2. The urgent-jobs switch is kept on the server so customers can see it.
ALTER TABLE public.worker_profiles ADD COLUMN IF NOT EXISTS accepts_urgent_jobs BOOLEAN NOT NULL DEFAULT FALSE;

-- 3. After a bid is accepted the requirement is no longer Open, so the assigned
-- specialist could not read the job title or location. This lets only that
-- specialist read that one requirement.
CREATE OR REPLACE FUNCTION public.is_assigned_specialist_of_requirement(p_requirement_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.service_requests sr
        JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
        WHERE sr.requirement_id = p_requirement_id
          AND sr.status <> 'Rejected'
          AND wp.user_id = public.skavia_uid()
    );
$$;

REVOKE ALL ON FUNCTION public.is_assigned_specialist_of_requirement(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_assigned_specialist_of_requirement(UUID) TO authenticated;

DROP POLICY IF EXISTS "Requirements Assigned Specialist Read" ON public.requirements;
CREATE POLICY "Requirements Assigned Specialist Read" ON public.requirements
    FOR SELECT TO authenticated
    USING (public.is_assigned_specialist_of_requirement(requirement_id));

-- 4. Job code lock: same function as before, with the expired lock cleared.
CREATE OR REPLACE FUNCTION public.verify_job_otp_and_release_escrow(p_service_request_id UUID, p_otp TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_req RECORD; v_worker_user_id TEXT; v_otp_rec RECORD; v_candidate_hash TEXT; v_attempts INTEGER;
    v_released_amount DECIMAL(10, 2) := 0; v_fee_percent DECIMAL(5, 4) := 0.1500; v_cash_commission DECIMAL(12, 2) := 0;
    v_payment RECORD; v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_caller IS NULL THEN RETURN jsonb_build_object('success', false, 'error', 'Authentication required.'); END IF;
    IF p_otp IS NULL OR trim(p_otp) !~ '^[0-9]{4}$' THEN RETURN jsonb_build_object('success', false, 'error', 'Enter a valid 4-digit numeric OTP.'); END IF;

    SELECT sr.*, wp.user_id AS worker_user_id INTO v_req
    FROM public.service_requests sr JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    WHERE sr.service_request_id = p_service_request_id FOR UPDATE OF sr;
    IF NOT FOUND THEN RETURN jsonb_build_object('success', false, 'error', 'Booking not found.'); END IF;
    v_worker_user_id := v_req.worker_user_id;
    IF v_worker_user_id <> v_caller THEN RETURN jsonb_build_object('success', false, 'error', 'Only the assigned specialist may verify this Job OTP.'); END IF;
    IF v_req.status IN ('Cancelled', 'Rejected') THEN RETURN jsonb_build_object('success', false, 'error', format('Booking in status "%s" cannot be completed.', v_req.status)); END IF;

    SELECT * INTO v_otp_rec FROM public.service_request_otps WHERE service_request_id = p_service_request_id FOR UPDATE;
    IF NOT FOUND THEN RETURN jsonb_build_object('success', false, 'error', 'Job OTP has not been initialized for this booking.'); END IF;
    IF v_otp_rec.verified_at IS NOT NULL THEN RETURN jsonb_build_object('success', true, 'already_verified', true, 'escrow_released', true); END IF;
    IF COALESCE(v_req.agreed_price, 0) <= 0 OR COALESCE(v_req.negotiation_status, 'None') NOT IN ('None', 'Agreed') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PRICE_NOT_AGREED', 'error', 'The price is not agreed yet. Agree the price in booking chat before completing this job.');
    END IF;
    IF COALESCE(v_req.payment_status, 'Unpaid') NOT IN ('EscrowHeld', 'CashPending') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_REQUIRED', 'error', 'Payment is not arranged yet. Ask the customer to pay online or choose cash before completing this job.');
    END IF;
    -- An expired lock starts a fresh set of attempts. Without this the counter
    -- stays at 5, so one more wrong code locks the booking again.
    IF v_otp_rec.locked_until IS NOT NULL AND v_otp_rec.locked_until <= v_now THEN
        v_otp_rec.failed_attempts := 0;
        v_otp_rec.locked_until := NULL;
        UPDATE public.service_request_otps SET failed_attempts = 0, locked_until = NULL
        WHERE service_request_id = p_service_request_id;
    END IF;
    IF v_otp_rec.locked_until IS NOT NULL AND v_otp_rec.locked_until > v_now THEN
        RETURN jsonb_build_object('success', false, 'error', 'Too many incorrect OTP attempts. Please wait 15 minutes before retrying.');
    END IF;

    v_candidate_hash := encode(sha256(convert_to(trim(p_otp) || ':' || p_service_request_id::text, 'UTF8')), 'hex');
    IF v_candidate_hash <> v_otp_rec.otp_hash THEN
        v_attempts := v_otp_rec.failed_attempts + 1;
        UPDATE public.service_request_otps
        SET failed_attempts = v_attempts, locked_until = CASE WHEN v_attempts >= 5 THEN v_now + INTERVAL '15 minutes' ELSE NULL END
        WHERE service_request_id = p_service_request_id;
        RETURN jsonb_build_object('success', false, 'error', format('Invalid OTP (%s/5 attempts used). Ask the customer for the 4-digit code.', LEAST(v_attempts, 5)), 'remaining_attempts', GREATEST(0, 5 - v_attempts));
    END IF;

    UPDATE public.service_request_otps SET verified_at = v_now, failed_attempts = 0, locked_until = NULL WHERE service_request_id = p_service_request_id;
    UPDATE public.service_requests
    SET status = 'Completed', completed_at = COALESCE(completed_at, v_now), otp_verified_at = v_now,
        escrow_status = CASE WHEN payment_status = 'EscrowHeld' THEN 'Released' ELSE escrow_status END,
        payment_status = CASE WHEN payment_status = 'EscrowHeld' THEN 'Released' WHEN payment_status = 'CashPending' THEN 'Paid' ELSE payment_status END,
        updated_at = v_now
    WHERE service_request_id = p_service_request_id;

    UPDATE public.worker_earnings we SET status = 'Available'
    FROM public.payments p WHERE we.payment_id = p.payment_id AND p.service_request_id = p_service_request_id AND p.status = 'Completed' AND we.status = 'Pending';

    SELECT COALESCE(SUM(we.amount), 0) INTO v_released_amount
    FROM public.worker_earnings we JOIN public.payments p ON p.payment_id = we.payment_id
    WHERE p.service_request_id = p_service_request_id AND p.status = 'Completed' AND we.status IN ('Available', 'Withdrawn');

    FOR v_payment IN
        SELECT payment_id, branch_id, client_id, total_amount, skavia_fee, COALESCE(worker_amount, total_amount - skavia_fee) AS worker_net
        FROM public.payments WHERE service_request_id = p_service_request_id AND status = 'Completed' AND unapplied_reason IS NULL
    LOOP
        IF v_payment.total_amount > 0 THEN
            PERFORM public.post_balanced_journal_entry(
                'ESCROW_RELEASED', v_payment.payment_id, v_payment.branch_id,
                format('Job OTP verified: Escrow released for service request %s', p_service_request_id), 'escrow_released:' || v_payment.payment_id::text,
                jsonb_build_array(
                    jsonb_build_object('account_code', '2010', 'debit_bdt', v_payment.total_amount, 'credit_bdt', 0, 'client_id', v_payment.client_id, 'memo', 'Release customer escrow liability'),
                    jsonb_build_object('account_code', '2020', 'debit_bdt', 0, 'credit_bdt', v_payment.worker_net, 'worker_profile_id', v_req.worker_profile_id, 'memo', 'Recognize payable net worker earnings'),
                    jsonb_build_object('account_code', '4010', 'debit_bdt', 0, 'credit_bdt', v_payment.skavia_fee, 'memo', 'Recognize SKAVIA commission revenue')
                ), v_caller, jsonb_build_object('service_request_id', p_service_request_id)
            );
        END IF;
    END LOOP;

    IF v_req.payment_status = 'CashPending' AND COALESCE(v_req.agreed_price, 0) > 0 THEN
        v_fee_percent := public.resolve_commission_rate(v_req.branch_id, NULL);
        v_cash_commission := ROUND(v_req.agreed_price * v_fee_percent, 2);
        IF v_cash_commission > 0 THEN
            INSERT INTO public.worker_commission_ledger (worker_profile_id, service_request_id, entry_type, amount_bdt, commission_percent_snapshot, notes, created_by, created_at)
            VALUES (v_req.worker_profile_id, p_service_request_id, 'CASH_COMMISSION_DUE', v_cash_commission, v_fee_percent,
                    format('%s%% SKAVIA commission on completed Cash job (৳%s total)', ROUND(v_fee_percent * 100, 1), ROUND(v_req.agreed_price, 2)), v_caller, v_now)
            ON CONFLICT (service_request_id) WHERE entry_type = 'CASH_COMMISSION_DUE' AND service_request_id IS NOT NULL DO NOTHING;

            PERFORM public.post_balanced_journal_entry(
                'CASH_COMMISSION_ACCRUED', p_service_request_id, v_req.branch_id,
                format('Cash-on-Completion platform commission accrued (%s%%)', ROUND(v_fee_percent * 100, 1)), 'cash_commission:' || p_service_request_id::text,
                jsonb_build_array(
                    jsonb_build_object('account_code', '1030', 'debit_bdt', v_cash_commission, 'credit_bdt', 0, 'worker_profile_id', v_req.worker_profile_id, 'memo', 'Cash commission receivable'),
                    jsonb_build_object('account_code', '4010', 'debit_bdt', 0, 'credit_bdt', v_cash_commission, 'memo', 'Commission revenue on completed Cash job')
                ), v_caller, jsonb_build_object('agreed_price', v_req.agreed_price, 'fee_percent', v_fee_percent)
            );
        END IF;
    END IF;

    UPDATE public.worker_profiles SET completed_jobs = COALESCE(completed_jobs, 0) + 1 WHERE worker_profile_id = v_req.worker_profile_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id) VALUES
        (v_req.client_id, 'Job Completed & OTP Verified', 'Your technician verified the Job OTP and closed the service.', 'job_completed', p_service_request_id),
        (v_worker_user_id,
         CASE WHEN v_cash_commission > 0 THEN 'Cash Job Completed & Commission Logged' ELSE 'Escrow Earnings Released' END,
         CASE WHEN v_cash_commission > 0 THEN format('Cash job completed. ৳%s (%s%% platform commission) recorded for automatic offset on future online payouts.', ROUND(v_cash_commission, 0), ROUND(v_fee_percent * 100, 1))
              ELSE format('৳%s is now available for payout.', ROUND(v_released_amount, 0)) END,
         CASE WHEN v_cash_commission > 0 THEN 'cash_commission_logged' ELSE 'escrow_released' END, p_service_request_id);

    RETURN jsonb_build_object('success', true, 'already_verified', false, 'escrow_released', (v_req.payment_status = 'EscrowHeld'), 'released_amount', v_released_amount, 'cash_commission_due', v_cash_commission);
END;
$$;

REVOKE ALL ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) TO authenticated, service_role;

COMMIT;
