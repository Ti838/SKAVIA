-- ==============================================================================
-- PART 09: PAYMENT, ESCROW, PAYOUTS, SECURITY & SCHEMA DRIFT HARDENING
-- Domain: Server-Verified Settlement, Escrow Ledger, Payout RPC, Admin Schema Sync
-- ==============================================================================

-- 9.1 ADMIN GOVERNANCE SCHEMA ALIGNMENT
ALTER TABLE public.admin_profiles
    ADD COLUMN IF NOT EXISTS is_primary_super_admin BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS login_username VARCHAR(80),
    ADD COLUMN IF NOT EXISTS registered_devices JSONB NOT NULL DEFAULT '[]'::jsonb;

CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_profiles_login_username
    ON public.admin_profiles(lower(login_username))
    WHERE login_username IS NOT NULL;

DO $$
DECLARE
    v_constraint_name TEXT;
BEGIN
    SELECT conname INTO v_constraint_name
    FROM pg_constraint
    WHERE conrelid = 'public.admin_login_events'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%outcome%';

    IF v_constraint_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.admin_login_events DROP CONSTRAINT %I', v_constraint_name);
    END IF;
END $$;

ALTER TABLE public.admin_login_events
    ADD CONSTRAINT chk_admin_login_events_outcome CHECK (
        outcome IN (
            'Success',
            'Blocked_NoAdminRole',
            'Blocked_NoMFA',
            'Blocked_Suspended',
            'Blocked_WrongSurface',
            'Passkey_Success',
            'New_Device_Detected',
            'StepUp_Success',
            'StepUp_Failed',
            'Failed'
        )
    );

-- 9.2 VERIFICATION REVIEW RPC (Atomic Admin KYC Decision)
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
    v_worker_user_id TEXT;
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
    RETURNING worker_profile_id INTO v_wp_id;

    IF v_wp_id IS NULL THEN
        RAISE EXCEPTION 'Verification record % not found', p_verification_id;
    END IF;

    UPDATE public.worker_profiles
    SET verification_status = CASE WHEN p_decision = 'Approved' THEN 'Verified' ELSE 'Rejected' END,
        updated_at = v_now
    WHERE worker_profile_id = v_wp_id
    RETURNING user_id INTO v_worker_user_id;

    IF v_worker_user_id IS NOT NULL THEN
        UPDATE public.users
        SET verification_status = CASE WHEN p_decision = 'Approved' THEN 'verified' ELSE 'rejected' END,
            updated_at = v_now
        WHERE user_id = v_worker_user_id;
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

-- 9.3 SERVICE REQUESTS & PAYMENTS / TRANSACTIONS / EARNINGS / PAYOUTS HARDENING
ALTER TABLE public.service_requests
    ADD COLUMN IF NOT EXISTS payment_status VARCHAR(30) NOT NULL DEFAULT 'Unpaid',
    ADD COLUMN IF NOT EXISTS escrow_status VARCHAR(30) NOT NULL DEFAULT 'None',
    ADD COLUMN IF NOT EXISTS otp_hash TEXT,
    ADD COLUMN IF NOT EXISTS otp_verified_at TIMESTAMPTZ;

ALTER TABLE public.payments
    ADD COLUMN IF NOT EXISTS tran_id VARCHAR(80),
    ADD COLUMN IF NOT EXISTS val_id VARCHAR(120),
    ADD COLUMN IF NOT EXISTS bank_tran_id VARCHAR(120),
    ADD COLUMN IF NOT EXISTS payment_channel VARCHAR(40),
    ADD COLUMN IF NOT EXISTS gateway_session_key VARCHAR(120),
    ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(120),
    ADD COLUMN IF NOT EXISTS worker_amount DECIMAL(10, 2);

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_tran_id ON public.payments(tran_id) WHERE tran_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_idempotency_key ON public.payments(idempotency_key) WHERE idempotency_key IS NOT NULL;

ALTER TABLE public.transactions
    ADD COLUMN IF NOT EXISTS val_id VARCHAR(120),
    ADD COLUMN IF NOT EXISTS bank_tran_id VARCHAR(120),
    ADD COLUMN IF NOT EXISTS raw_gateway_payload JSONB;

ALTER TABLE public.worker_earnings
    ADD COLUMN IF NOT EXISTS payout_id UUID REFERENCES public.payout_requests(payout_id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_worker_earnings_payout_id ON public.worker_earnings(payout_id) WHERE payout_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_worker_earnings_wp_status ON public.worker_earnings(worker_profile_id, status);

ALTER TABLE public.payout_requests
    ADD COLUMN IF NOT EXISTS beneficiary_type VARCHAR(30) NOT NULL DEFAULT 'Individual',
    ADD COLUMN IF NOT EXISTS destination_account TEXT,
    ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES public.projects(project_id) ON DELETE SET NULL;

-- 9.4 MISSING RLS POLICIES (Complaints, Disputes, Payouts, Refunds)
DROP POLICY IF EXISTS "Complaints Owner Read" ON public.complaints;
CREATE POLICY "Complaints Owner Read" ON public.complaints
    FOR SELECT TO authenticated
    USING (filed_by = (SELECT public.skavia_uid()));

DROP POLICY IF EXISTS "Complaints Owner Insert" ON public.complaints;
CREATE POLICY "Complaints Owner Insert" ON public.complaints
    FOR INSERT TO authenticated
    WITH CHECK (filed_by = (SELECT public.skavia_uid()));

DROP POLICY IF EXISTS "Disputes Participant Read" ON public.disputes;
CREATE POLICY "Disputes Participant Read" ON public.disputes
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.complaints c
            WHERE c.complaint_id = disputes.complaint_id
              AND c.filed_by = (SELECT public.skavia_uid())
        )
    );

DROP POLICY IF EXISTS "Payout Requests Owner Read" ON public.payout_requests;
CREATE POLICY "Payout Requests Owner Read" ON public.payout_requests
    FOR SELECT TO authenticated
    USING (
        requested_by = (SELECT public.skavia_uid())
        OR EXISTS (
            SELECT 1 FROM public.worker_profiles wp
            WHERE wp.worker_profile_id = payout_requests.worker_profile_id
              AND wp.user_id = (SELECT public.skavia_uid())
        )
    );

DROP POLICY IF EXISTS "Refund Requests Owner Read" ON public.refund_requests;
CREATE POLICY "Refund Requests Owner Read" ON public.refund_requests
    FOR SELECT TO authenticated
    USING (
        requested_by = (SELECT public.skavia_uid())
        OR EXISTS (
            SELECT 1 FROM public.payments p
            WHERE p.payment_id = refund_requests.payment_id
              AND p.client_id = (SELECT public.skavia_uid())
        )
    );

-- 9.5 LOCK DOWN LEGACY SETTLEMENT RPC & CREATE HARDENED IDEMPOTENT ESCROW SETTLEMENT RPC
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND p.proname = 'complete_payment_transaction'
          AND pg_get_function_identity_arguments(p.oid) = 'p_payment_id uuid, p_gateway_name character varying, p_gateway_tx_id character varying, p_client_name character varying, p_worker_amount numeric, p_skavia_fee numeric, p_total_amount numeric, p_worker_profile_id uuid'
    ) THEN
        REVOKE ALL ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, DECIMAL, DECIMAL, UUID) FROM PUBLIC, anon, authenticated;
        GRANT EXECUTE ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, DECIMAL, DECIMAL, UUID) TO service_role;
    END IF;
END $$;

CREATE OR REPLACE FUNCTION public.complete_payment_transaction(
    p_payment_id UUID,
    p_gateway_name VARCHAR,
    p_gateway_tx_id VARCHAR,
    p_val_id VARCHAR,
    p_verified_amount DECIMAL,
    p_bank_tran_id VARCHAR DEFAULT NULL,
    p_raw_payload JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_payment RECORD;
    v_client_name VARCHAR := 'SKAVIA Customer';
    v_worker_profile_id UUID := NULL;
    v_worker_amount DECIMAL(10, 2);
    v_skavia_fee DECIMAL(10, 2);
    v_invoice_number VARCHAR;
    v_invoice_id UUID;
    v_tx_id UUID;
    v_earning_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_payment
    FROM public.payments
    WHERE payment_id = p_payment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'PAYMENT_NOT_FOUND',
            'message', 'Payment record was not found.'
        );
    END IF;

    -- Idempotent replay protection
    IF v_payment.status = 'Completed' THEN
        SELECT invoice_id, invoice_number INTO v_invoice_id, v_invoice_number
        FROM public.invoices
        WHERE payment_id = p_payment_id
        LIMIT 1;

        SELECT transaction_id INTO v_tx_id
        FROM public.transactions
        WHERE payment_id = p_payment_id
        ORDER BY created_at DESC
        LIMIT 1;

        SELECT earning_id INTO v_earning_id
        FROM public.worker_earnings
        WHERE payment_id = p_payment_id
        LIMIT 1;

        RETURN jsonb_build_object(
            'success', true,
            'already_settled', true,
            'payment_id', p_payment_id,
            'invoice_id', v_invoice_id,
            'invoice_number', v_invoice_number,
            'transaction_id', v_tx_id,
            'earning_id', v_earning_id,
            'status', 'Completed',
            'paid_at', v_payment.paid_at
        );
    END IF;

    IF ABS(COALESCE(p_verified_amount, 0) - v_payment.total_amount) > 0.01 THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'AMOUNT_MISMATCH',
            'message', format('Verified amount %s does not match expected %s', p_verified_amount, v_payment.total_amount)
        );
    END IF;

    SELECT COALESCE(NULLIF(trim(full_name), ''), 'SKAVIA Customer')
    INTO v_client_name
    FROM public.users
    WHERE user_id = v_payment.client_id;

    IF v_payment.service_request_id IS NOT NULL THEN
        SELECT worker_profile_id
        INTO v_worker_profile_id
        FROM public.service_requests
        WHERE service_request_id = v_payment.service_request_id;
    END IF;

    v_skavia_fee := ROUND(v_payment.skavia_fee, 2);
    v_worker_amount := COALESCE(v_payment.worker_amount, ROUND(v_payment.total_amount - v_skavia_fee, 2));

    UPDATE public.payments
    SET status = 'Completed',
        paid_at = v_now,
        val_id = COALESCE(p_val_id, val_id),
        bank_tran_id = COALESCE(p_bank_tran_id, p_gateway_tx_id, bank_tran_id),
        worker_amount = v_worker_amount
    WHERE payment_id = p_payment_id;

    IF v_payment.service_request_id IS NOT NULL THEN
        UPDATE public.service_requests
        SET payment_status = 'EscrowHeld',
            escrow_status = 'Held',
            status = CASE WHEN status = 'AwaitingPayment' THEN 'Requested' ELSE status END,
            updated_at = v_now
        WHERE service_request_id = v_payment.service_request_id;
    END IF;

    INSERT INTO public.transactions (
        payment_id, gateway_name, gateway_tx_id, val_id, bank_tran_id,
        amount, status, raw_gateway_payload, created_at
    )
    VALUES (
        p_payment_id, p_gateway_name, p_gateway_tx_id, p_val_id, COALESCE(p_bank_tran_id, p_gateway_tx_id),
        v_payment.total_amount, 'Completed', p_raw_payload, v_now
    )
    RETURNING transaction_id INTO v_tx_id;

    v_invoice_number := 'INV-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_payment_id::text, '-', ''), 1, 8));

    INSERT INTO public.invoices (payment_id, invoice_number, client_name, worker_amount, skavia_fee, total_amount, issued_at)
    VALUES (p_payment_id, v_invoice_number, v_client_name, v_worker_amount, v_skavia_fee, v_payment.total_amount, v_now)
    ON CONFLICT (payment_id) DO UPDATE SET client_name = EXCLUDED.client_name
    RETURNING invoice_id, invoice_number INTO v_invoice_id, v_invoice_number;

    -- Hold provider earnings in Pending escrow until verified job delivery / OTP release
    IF v_worker_profile_id IS NOT NULL THEN
        INSERT INTO public.worker_earnings (worker_profile_id, payment_id, amount, status, created_at)
        VALUES (v_worker_profile_id, p_payment_id, v_worker_amount, 'Pending', v_now)
        ON CONFLICT (payment_id) DO NOTHING
        RETURNING earning_id INTO v_earning_id;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'already_settled', false,
        'payment_id', p_payment_id,
        'invoice_id', v_invoice_id,
        'invoice_number', v_invoice_number,
        'transaction_id', v_tx_id,
        'earning_id', v_earning_id,
        'escrow_status', 'Pending',
        'status', 'Completed',
        'paid_at', v_now
    );
END;
$$;

REVOKE ALL ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) TO service_role;


-- =========================================================================
-- PHASE 3: SERVER-SIDE JOB OTP ESCROW RELEASE & REAL WORKER PAYOUT RPCS
-- =========================================================================

-- 9.6 PRIVATE JOB OTP VAULT (NEVER READABLE BY WORKERS)
CREATE TABLE IF NOT EXISTS public.service_request_otps (
    service_request_id UUID PRIMARY KEY REFERENCES public.service_requests(service_request_id) ON DELETE CASCADE,
    otp_code CHAR(4) NOT NULL,
    otp_hash TEXT NOT NULL,
    failed_attempts INTEGER NOT NULL DEFAULT 0,
    locked_until TIMESTAMPTZ,
    verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.service_request_otps ENABLE ROW LEVEL SECURITY;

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

    -- Notify assigned worker if booking starts immediately in Requested state (e.g., Cash)
    IF NEW.status = 'Requested' AND NEW.worker_profile_id IS NOT NULL THEN
        SELECT user_id INTO v_worker_user_id
        FROM public.worker_profiles
        WHERE worker_profile_id = NEW.worker_profile_id;

        IF v_worker_user_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, title, body, type, reference_id)
            VALUES (
                v_worker_user_id,
                'New Service Booking Request',
                format('You received a service request worth ৳%s.', ROUND(COALESCE(NEW.agreed_price, 0), 0)),
                'booking_requested',
                NEW.service_request_id
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_assign_service_request_otp ON public.service_requests;
CREATE TRIGGER trg_assign_service_request_otp
AFTER INSERT ON public.service_requests
FOR EACH ROW
EXECUTE FUNCTION public.fn_assign_service_request_otp();

-- Client-only OTP retrieval RPC (workers are denied)
CREATE OR REPLACE FUNCTION public.get_client_job_otp(p_service_request_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_client_id TEXT;
    v_caller TEXT := public.skavia_uid();
    v_otp TEXT;
    v_verified_at TIMESTAMPTZ;
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT client_id INTO v_client_id
    FROM public.service_requests
    WHERE service_request_id = p_service_request_id;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking not found.');
    END IF;

    IF v_client_id <> v_caller THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the booking client may view the Job OTP.');
    END IF;

    SELECT otp_code, verified_at INTO v_otp, v_verified_at
    FROM public.service_request_otps
    WHERE service_request_id = p_service_request_id;

    IF NOT FOUND THEN
        v_otp := LPAD((FLOOR(RANDOM() * 9000) + 1000)::INT::TEXT, 4, '0');
        INSERT INTO public.service_request_otps (service_request_id, otp_code, otp_hash)
        VALUES (
            p_service_request_id,
            v_otp,
            encode(sha256(convert_to(v_otp || ':' || p_service_request_id::text, 'UTF8')), 'hex')
        )
        ON CONFLICT (service_request_id) DO UPDATE SET otp_code = public.service_request_otps.otp_code
        RETURNING otp_code, verified_at INTO v_otp, v_verified_at;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'otp', v_otp,
        'verified', (v_verified_at IS NOT NULL)
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_client_job_otp(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_client_job_otp(UUID) TO authenticated;

-- Worker-only OTP verification & escrow release RPC
CREATE OR REPLACE FUNCTION public.verify_job_otp_and_release_escrow(
    p_service_request_id UUID,
    p_otp TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_req RECORD;
    v_worker_user_id TEXT;
    v_otp_rec RECORD;
    v_candidate_hash TEXT;
    v_attempts INTEGER;
    v_released_amount DECIMAL(10, 2) := 0;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    IF p_otp IS NULL OR trim(p_otp) !~ '^[0-9]{4}$' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Enter a valid 4-digit numeric OTP.');
    END IF;

    SELECT sr.*, wp.user_id AS worker_user_id
    INTO v_req
    FROM public.service_requests sr
    JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    WHERE sr.service_request_id = p_service_request_id
    FOR UPDATE OF sr;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking not found.');
    END IF;

    v_worker_user_id := v_req.worker_user_id;
    IF v_worker_user_id <> v_caller THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the assigned specialist may verify this Job OTP.');
    END IF;

    SELECT * INTO v_otp_rec
    FROM public.service_request_otps
    WHERE service_request_id = p_service_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Job OTP has not been initialized for this booking.');
    END IF;

    IF v_otp_rec.verified_at IS NOT NULL THEN
        RETURN jsonb_build_object(
            'success', true,
            'already_verified', true,
            'escrow_released', true
        );
    END IF;

    IF v_otp_rec.locked_until IS NOT NULL AND v_otp_rec.locked_until > v_now THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Too many incorrect OTP attempts. Please wait 15 minutes before retrying.'
        );
    END IF;

    v_candidate_hash := encode(sha256(convert_to(trim(p_otp) || ':' || p_service_request_id::text, 'UTF8')), 'hex');
    IF v_candidate_hash <> v_otp_rec.otp_hash THEN
        v_attempts := v_otp_rec.failed_attempts + 1;
        UPDATE public.service_request_otps
        SET failed_attempts = v_attempts,
            locked_until = CASE WHEN v_attempts >= 5 THEN v_now + INTERVAL '15 minutes' ELSE NULL END
        WHERE service_request_id = p_service_request_id;

        RETURN jsonb_build_object(
            'success', false,
            'error', format('Invalid OTP (%s/5 attempts used). Ask the customer for the 4-digit code.', LEAST(v_attempts, 5)),
            'remaining_attempts', GREATEST(0, 5 - v_attempts)
        );
    END IF;

    UPDATE public.service_request_otps
    SET verified_at = v_now,
        failed_attempts = 0,
        locked_until = NULL
    WHERE service_request_id = p_service_request_id;

    UPDATE public.service_requests
    SET status = 'Completed',
        completed_at = COALESCE(completed_at, v_now),
        otp_verified_at = v_now,
        escrow_status = CASE WHEN payment_status = 'EscrowHeld' THEN 'Released' ELSE escrow_status END,
        payment_status = CASE
            WHEN payment_status = 'EscrowHeld' THEN 'Released'
            WHEN payment_status = 'CashPending' THEN 'Paid'
            ELSE payment_status
        END,
        updated_at = v_now
    WHERE service_request_id = p_service_request_id;

    UPDATE public.worker_earnings we
    SET status = 'Available'
    FROM public.payments p
    WHERE we.payment_id = p.payment_id
      AND p.service_request_id = p_service_request_id
      AND p.status = 'Completed'
      AND we.status = 'Pending';

    SELECT COALESCE(SUM(we.amount), 0) INTO v_released_amount
    FROM public.worker_earnings we
    JOIN public.payments p ON p.payment_id = we.payment_id
    WHERE p.service_request_id = p_service_request_id
      AND p.status = 'Completed'
      AND we.status IN ('Available', 'Withdrawn');

    UPDATE public.worker_profiles
    SET completed_jobs = COALESCE(completed_jobs, 0) + 1
    WHERE worker_profile_id = v_req.worker_profile_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES
        (v_req.client_id, 'Job Completed & OTP Verified', 'Your technician verified the Job OTP and closed the service.', 'job_completed', p_service_request_id),
        (v_worker_user_id, 'Escrow Earnings Released', format('৳%s is now available for payout.', ROUND(v_released_amount, 0)), 'escrow_released', p_service_request_id);

    RETURN jsonb_build_object(
        'success', true,
        'already_verified', false,
        'escrow_released', true,
        'released_amount', v_released_amount
    );
END;
$$;

REVOKE ALL ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) TO authenticated;

-- 9.7 AUTHORITATIVE WORKER WALLET SUMMARY & PAYOUT REQUEST RPCS
CREATE OR REPLACE FUNCTION public.get_worker_wallet_summary()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_wp_id UUID;
    v_available_gross DECIMAL(12, 2) := 0;
    v_open_reserves DECIMAL(12, 2) := 0;
    v_pending_escrow DECIMAL(12, 2) := 0;
    v_total_earned DECIMAL(12, 2) := 0;
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT worker_profile_id INTO v_wp_id
    FROM public.worker_profiles
    WHERE user_id = v_caller
    LIMIT 1;

    IF v_wp_id IS NULL THEN
        RETURN jsonb_build_object(
            'success', true,
            'worker_profile_id', NULL,
            'available_balance', 0,
            'pending_escrow', 0,
            'total_earned', 0,
            'reserved_for_payout', 0
        );
    END IF;

    SELECT
        COALESCE(SUM(CASE WHEN status = 'Available' THEN amount ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN status = 'Pending' THEN amount ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN status IN ('Available', 'Withdrawn') THEN amount ELSE 0 END), 0)
    INTO v_available_gross, v_pending_escrow, v_total_earned
    FROM public.worker_earnings
    WHERE worker_profile_id = v_wp_id;

    SELECT COALESCE(SUM(amount), 0)
    INTO v_open_reserves
    FROM public.payout_requests
    WHERE worker_profile_id = v_wp_id
      AND status IN ('Requested', 'PendingApproval', 'Approved');

    RETURN jsonb_build_object(
        'success', true,
        'worker_profile_id', v_wp_id,
        'available_balance', GREATEST(0, v_available_gross - v_open_reserves),
        'pending_escrow', v_pending_escrow,
        'total_earned', v_total_earned,
        'reserved_for_payout', v_open_reserves
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_worker_wallet_summary() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_worker_wallet_summary() TO authenticated;

CREATE OR REPLACE FUNCTION public.request_worker_payout(
    p_amount DECIMAL,
    p_channel VARCHAR,
    p_destination_account TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_wp RECORD;
    v_available_gross DECIMAL(12, 2) := 0;
    v_open_reserves DECIMAL(12, 2) := 0;
    v_available DECIMAL(12, 2) := 0;
    v_payout_id UUID;
    v_clean_dest TEXT := trim(COALESCE(p_destination_account, ''));
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    IF p_amount IS NULL OR p_amount <= 0 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Withdrawal amount must be greater than ৳0.');
    END IF;

    IF p_channel NOT IN ('bKash', 'Nagad', 'Bank') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Unsupported payout channel. Select bKash, Nagad, or Bank.');
    END IF;

    IF length(v_clean_dest) < 5 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Enter a valid destination account or mobile wallet number.');
    END IF;

    SELECT worker_profile_id, user_id
    INTO v_wp
    FROM public.worker_profiles
    WHERE user_id = v_caller
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Complete your worker profile before requesting a payout.');
    END IF;

    SELECT COALESCE(SUM(amount), 0) INTO v_available_gross
    FROM public.worker_earnings
    WHERE worker_profile_id = v_wp.worker_profile_id
      AND status = 'Available';

    SELECT COALESCE(SUM(amount), 0) INTO v_open_reserves
    FROM public.payout_requests
    WHERE worker_profile_id = v_wp.worker_profile_id
      AND status IN ('Requested', 'PendingApproval', 'Approved');

    v_available := GREATEST(0, v_available_gross - v_open_reserves);

    IF p_amount > v_available THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', format('Insufficient available balance (৳%s available).', ROUND(v_available, 2))
        );
    END IF;

    INSERT INTO public.payout_requests (
        worker_profile_id,
        beneficiary_type,
        amount,
        channel,
        destination_masked,
        destination_account,
        idempotency_key,
        requested_by,
        status,
        created_at
    )
    VALUES (
        v_wp.worker_profile_id,
        'worker',
        ROUND(p_amount, 2),
        p_channel,
        CASE
            WHEN length(v_clean_dest) >= 7 THEN left(v_clean_dest, 3) || '****' || right(v_clean_dest, 3)
            ELSE '****' || right(v_clean_dest, 2)
        END,
        v_clean_dest,
        'payout-' || replace(gen_random_uuid()::text, '-', ''),
        v_caller,
        'Requested',
        NOW()
    )
    RETURNING payout_id INTO v_payout_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        v_caller,
        'Payout Request Submitted',
        format('Your ৳%s withdrawal to %s (%s) is queued for Maker-Checker review.', ROUND(p_amount, 0), p_channel, v_clean_dest),
        'payout_requested',
        v_payout_id
    );

    RETURN jsonb_build_object(
        'success', true,
        'payout_id', v_payout_id,
        'status', 'Requested',
        'available_balance', v_available - ROUND(p_amount, 2)
    );
END;
$$;

REVOKE ALL ON FUNCTION public.request_worker_payout(DECIMAL, VARCHAR, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.request_worker_payout(DECIMAL, VARCHAR, TEXT) TO authenticated;
