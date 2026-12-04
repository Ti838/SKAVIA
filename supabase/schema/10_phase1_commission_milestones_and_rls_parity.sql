-- ==============================================================================
-- PART 10: PHASE 1 PARITY — IMMUTABLE CASH COMMISSION LEDGER, MILESTONE POOLS,
--          MULTI-WORKER ALLOCATIONS & 8-BRANCH CANONICAL TAXONOMY
-- ==============================================================================

-- 10.1 CANONICAL 8 SPECIALIZATION BRANCHES & DEFAULT 15% COMMISSION RULE
UPDATE public.branches
SET name = 'SKAVIA Business',
    code = 'BIZ',
    description = 'Turnkey commercial fit-outs & enterprise SLAs'
WHERE branch_id = 'b3333333-3333-4333-8333-333333333333'
  AND code = 'CORP'
  AND NOT EXISTS (SELECT 1 FROM public.branches WHERE code = 'BIZ');

INSERT INTO public.branches (branch_id, name, code, description) VALUES
    ('b1111111-1111-4111-8111-111111111111', 'SKAVIA Technical', 'TECH', 'Electrical, HVAC, Networking & Electronics'),
    ('b2222222-2222-4222-8222-222222222222', 'SKAVIA Home', 'HOME', 'Sanitary, Plumbing, Painting & Carpentry'),
    ('b3333333-3333-4333-8333-333333333333', 'SKAVIA Business', 'BIZ', 'Turnkey commercial fit-outs & enterprise SLAs'),
    ('b4444444-4444-4444-8444-444444444444', 'SKAVIA Agriculture', 'AGRI', 'Drip irrigation & agricultural pump automation'),
    ('b5555555-5555-4555-8555-555555555555', 'SKAVIA Logistics', 'LOGI', 'Trade equipment transport & dispatch'),
    ('b6666666-6666-4666-8666-666666666666', 'SKAVIA Digital', 'DIGI', 'Structured cabling, PoE CCTV & POS networking'),
    ('b7777777-7777-4777-8777-777777777777', 'SKAVIA Construction', 'CONS', 'Civil renovation, masonry & gypsum partitions'),
    ('b8888888-8888-4888-8888-888888888888', 'SKAVIA Events', 'EVNT', 'Staging, AV rigging & high-voltage event power')
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    is_active = TRUE;

INSERT INTO public.commission_rules (branch_id, category_id, fee_percent, is_active, effective_from)
SELECT NULL, NULL, 0.1500, TRUE, NOW()
WHERE NOT EXISTS (
    SELECT 1 FROM public.commission_rules
    WHERE branch_id IS NULL AND category_id IS NULL AND is_active = TRUE
);

-- 10.2 IMMUTABLE WORKER COMMISSION LEDGER (Decision 1 Option A: Cash 15% + Offset)
CREATE TABLE IF NOT EXISTS public.worker_commission_ledger (
    ledger_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE RESTRICT,
    service_request_id UUID REFERENCES public.service_requests(service_request_id) ON DELETE SET NULL,
    payment_id UUID REFERENCES public.payments(payment_id) ON DELETE SET NULL,
    payout_id UUID REFERENCES public.payout_requests(payout_id) ON DELETE SET NULL,
    entry_type VARCHAR(40) NOT NULL CHECK (
        entry_type IN ('CASH_COMMISSION_DUE', 'EARNINGS_OFFSET_APPLIED', 'MANUAL_ADJUSTMENT')
    ),
    amount_bdt DECIMAL(12, 2) NOT NULL CHECK (amount_bdt > 0),
    commission_percent_snapshot DECIMAL(5, 4) NOT NULL DEFAULT 0.1500,
    notes TEXT,
    created_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_worker_commission_ledger_cash_sr
    ON public.worker_commission_ledger(service_request_id)
    WHERE entry_type = 'CASH_COMMISSION_DUE' AND service_request_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_worker_commission_ledger_wp_created
    ON public.worker_commission_ledger(worker_profile_id, created_at DESC);

CREATE OR REPLACE FUNCTION public.prevent_commission_ledger_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION 'Security Violation: public.worker_commission_ledger is strictly append-only; UPDATE and DELETE are prohibited.';
END;
$$;

DROP TRIGGER IF EXISTS trg_worker_commission_ledger_immutable ON public.worker_commission_ledger;
CREATE TRIGGER trg_worker_commission_ledger_immutable
    BEFORE UPDATE OR DELETE ON public.worker_commission_ledger
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_commission_ledger_mutation();

ALTER TABLE public.worker_commission_ledger ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Commission Ledger Owner Read" ON public.worker_commission_ledger;
CREATE POLICY "Commission Ledger Owner Read" ON public.worker_commission_ledger
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.worker_profiles wp
            WHERE wp.worker_profile_id = worker_commission_ledger.worker_profile_id
              AND wp.user_id = (SELECT public.skavia_uid())
        )
    );

DROP POLICY IF EXISTS "Commission Ledger No Client Write" ON public.worker_commission_ledger;
CREATE POLICY "Commission Ledger No Client Write" ON public.worker_commission_ledger
    FOR ALL USING (false);

-- 10.3 COMPLEX PROJECT MILESTONES & TEAM ALLOCATION CONSTRAINTS (Decisions 2 & 3)
CREATE TABLE IF NOT EXISTS public.project_milestones (
    milestone_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES public.projects(project_id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    sequence_no INTEGER NOT NULL DEFAULT 1,
    amount_bdt DECIMAL(12, 2) NOT NULL CHECK (amount_bdt > 0),
    commission_percent_snapshot DECIMAL(5, 4) NOT NULL DEFAULT 0.1500 CHECK (commission_percent_snapshot >= 0 AND commission_percent_snapshot <= 0.5000),
    skavia_fee_bdt DECIMAL(12, 2) GENERATED ALWAYS AS (ROUND(amount_bdt * commission_percent_snapshot, 2)) STORED,
    worker_pool_bdt DECIMAL(12, 2) GENERATED ALWAYS AS (ROUND(amount_bdt - ROUND(amount_bdt * commission_percent_snapshot, 2), 2)) STORED,
    status VARCHAR(30) NOT NULL DEFAULT 'Pending' CHECK (
        status IN ('Pending', 'AwaitingPayment', 'EscrowHeld', 'Submitted', 'ClientApproved', 'Released', 'Refunded')
    ),
    approved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    released_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_project_milestones_project_seq
    ON public.project_milestones(project_id, sequence_no);

ALTER TABLE public.project_milestones ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Project Milestones Participant Read" ON public.project_milestones;
CREATE POLICY "Project Milestones Participant Read" ON public.project_milestones
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.projects p
            WHERE p.project_id = project_milestones.project_id
              AND p.client_id = (SELECT public.skavia_uid())
        )
        OR EXISTS (
            SELECT 1 FROM public.teams t
            JOIN public.team_members tm ON t.team_id = tm.team_id
            JOIN public.worker_profiles wp ON tm.worker_profile_id = wp.worker_profile_id
            WHERE t.project_id = project_milestones.project_id
              AND wp.user_id = (SELECT public.skavia_uid())
        )
    );

ALTER TABLE public.team_members
    ADD COLUMN IF NOT EXISTS allocation_type VARCHAR(20) NOT NULL DEFAULT 'PERCENTAGE',
    ADD COLUMN IF NOT EXISTS allocation_value DECIMAL(12, 2) NOT NULL DEFAULT 0.00;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'public.team_members'::regclass
          AND conname = 'chk_team_members_allocation_type'
    ) THEN
        ALTER TABLE public.team_members
            ADD CONSTRAINT chk_team_members_allocation_type CHECK (allocation_type IN ('PERCENTAGE', 'FIXED_AMOUNT')),
            ADD CONSTRAINT chk_team_members_allocation_nonneg CHECK (allocation_value >= 0);
    END IF;
END $$;

ALTER TABLE public.payments
    ADD COLUMN IF NOT EXISTS project_milestone_id UUID REFERENCES public.project_milestones(milestone_id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_payments_milestone_id
    ON public.payments(project_milestone_id)
    WHERE project_milestone_id IS NOT NULL;

ALTER TABLE public.worker_earnings
    ADD COLUMN IF NOT EXISTS project_milestone_id UUID REFERENCES public.project_milestones(milestone_id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS allocation_percent DECIMAL(5, 2);

-- Relax single-worker UNIQUE(payment_id) -> UNIQUE(payment_id, worker_profile_id) for milestone pool splits
DO $$
DECLARE
    v_constraint_name TEXT;
BEGIN
    SELECT c.conname INTO v_constraint_name
    FROM pg_constraint c
    JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = ANY(c.conkey)
    WHERE c.conrelid = 'public.worker_earnings'::regclass
      AND c.contype = 'u'
      AND array_length(c.conkey, 1) = 1
      AND a.attname = 'payment_id';

    IF v_constraint_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.worker_earnings DROP CONSTRAINT %I', v_constraint_name);
    END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS uq_worker_earnings_payment_worker
    ON public.worker_earnings(payment_id, worker_profile_id)
    WHERE payment_id IS NOT NULL;

-- 10.4 UPDATED PAYMENT SETTLEMENT RPC (SUPPORTS SINGLE JOB & MULTI-WORKER MILESTONE POOLS)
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
    v_member RECORD;
    v_allocated_sum DECIMAL(12, 2) := 0;
    v_member_share DECIMAL(12, 2) := 0;
    v_first_earning_id UUID := NULL;
    v_pct_total DECIMAL(12, 2) := 0;
    v_fixed_total DECIMAL(12, 2) := 0;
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
        ORDER BY created_at ASC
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
        SELECT worker_profile_id
        INTO v_worker_profile_id
        FROM public.service_requests
        WHERE service_request_id = v_payment.service_request_id;

        UPDATE public.service_requests
        SET payment_status = 'EscrowHeld',
            escrow_status = 'Held',
            status = CASE WHEN status = 'AwaitingPayment' THEN 'Requested' ELSE status END,
            updated_at = v_now
        WHERE service_request_id = v_payment.service_request_id;
    END IF;

    IF v_payment.project_milestone_id IS NOT NULL THEN
        UPDATE public.project_milestones
        SET status = 'EscrowHeld',
            updated_at = v_now
        WHERE milestone_id = v_payment.project_milestone_id
          AND status IN ('Pending', 'AwaitingPayment');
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

    -- Single service booking: hold 85% for assigned worker
    IF v_worker_profile_id IS NOT NULL THEN
        INSERT INTO public.worker_earnings (worker_profile_id, payment_id, amount, status, allocation_percent, created_at)
        VALUES (v_worker_profile_id, p_payment_id, v_worker_amount, 'Pending', 100.00, v_now)
        ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
        RETURNING earning_id INTO v_earning_id;
    ELSIF v_payment.project_id IS NOT NULL THEN
        -- Complex project / milestone pool: distribute 85% worker pool according to Team Assembly splits (100% total)
        SELECT
            COALESCE(SUM(CASE WHEN tm.allocation_type = 'PERCENTAGE' THEN tm.allocation_value ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN tm.allocation_type = 'FIXED_AMOUNT' THEN tm.allocation_value ELSE 0 END), 0)
        INTO v_pct_total, v_fixed_total
        FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        WHERE t.project_id = v_payment.project_id;

        IF v_pct_total > 0 OR v_fixed_total > 0 THEN
            FOR v_member IN
                SELECT tm.worker_profile_id, tm.allocation_type, tm.allocation_value, tm.is_team_leader
                FROM public.teams t
                JOIN public.team_members tm ON tm.team_id = t.team_id
                WHERE t.project_id = v_payment.project_id
                ORDER BY tm.is_team_leader DESC, tm.joined_at ASC
            LOOP
                IF v_member.allocation_type = 'FIXED_AMOUNT' AND v_fixed_total > 0 THEN
                    v_member_share := ROUND(v_worker_amount * (v_member.allocation_value / v_fixed_total), 2);
                ELSIF v_pct_total > 0 THEN
                    v_member_share := ROUND(v_worker_amount * (v_member.allocation_value / v_pct_total), 2);
                ELSE
                    v_member_share := 0;
                END IF;

                IF v_member_share > 0 THEN
                    INSERT INTO public.worker_earnings (
                        worker_profile_id, payment_id, project_milestone_id,
                        amount, status, allocation_percent, created_at
                    )
                    VALUES (
                        v_member.worker_profile_id,
                        p_payment_id,
                        v_payment.project_milestone_id,
                        v_member_share,
                        'Pending',
                        ROUND((v_member_share / NULLIF(v_worker_amount, 0)) * 100, 2),
                        v_now
                    )
                    ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
                    RETURNING earning_id INTO v_earning_id;

                    IF v_first_earning_id IS NULL THEN
                        v_first_earning_id := v_earning_id;
                    END IF;
                    v_allocated_sum := v_allocated_sum + v_member_share;
                END IF;
            END LOOP;

            -- Reconcile rounding paisa against first earning row
            IF v_first_earning_id IS NOT NULL AND ABS(v_worker_amount - v_allocated_sum) > 0 THEN
                UPDATE public.worker_earnings
                SET amount = amount + (v_worker_amount - v_allocated_sum)
                WHERE earning_id = v_first_earning_id;
            END IF;
            v_earning_id := v_first_earning_id;
        END IF;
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

-- 10.5 CASH COMMISSION RECORDING IN OTP COMPLETION RPC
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
    v_fee_percent DECIMAL(5, 4) := 0.1500;
    v_cash_commission DECIMAL(12, 2) := 0;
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

    -- Online escrow release -> Pending becomes Available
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

    -- Cash-on-Completion: record immutable 15% SKAVIA commission due (auto-offset against future online earnings)
    IF v_req.payment_status = 'CashPending' AND COALESCE(v_req.agreed_price, 0) > 0 THEN
        SELECT COALESCE(
            (SELECT fee_percent FROM public.commission_rules
             WHERE is_active = TRUE
               AND (branch_id IS NOT DISTINCT FROM v_req.branch_id)
               AND category_id IS NULL
             ORDER BY effective_from DESC LIMIT 1),
            (SELECT fee_percent FROM public.commission_rules
             WHERE is_active = TRUE AND branch_id IS NULL AND category_id IS NULL
             ORDER BY effective_from DESC LIMIT 1),
            0.1500
        ) INTO v_fee_percent;

        v_cash_commission := ROUND(v_req.agreed_price * v_fee_percent, 2);
        IF v_cash_commission > 0 THEN
            INSERT INTO public.worker_commission_ledger (
                worker_profile_id, service_request_id, entry_type, amount_bdt,
                commission_percent_snapshot, notes, created_by, created_at
            )
            VALUES (
                v_req.worker_profile_id,
                p_service_request_id,
                'CASH_COMMISSION_DUE',
                v_cash_commission,
                v_fee_percent,
                format('15%% SKAVIA commission on completed Cash job (৳%s total)', ROUND(v_req.agreed_price, 2)),
                v_caller,
                v_now
            )
            ON CONFLICT (service_request_id) WHERE entry_type = 'CASH_COMMISSION_DUE' AND service_request_id IS NOT NULL DO NOTHING;
        END IF;
    END IF;

    UPDATE public.worker_profiles
    SET completed_jobs = COALESCE(completed_jobs, 0) + 1
    WHERE worker_profile_id = v_req.worker_profile_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES
        (v_req.client_id, 'Job Completed & OTP Verified', 'Your technician verified the Job OTP and closed the service.', 'job_completed', p_service_request_id),
        (
            v_worker_user_id,
            CASE WHEN v_cash_commission > 0 THEN 'Cash Job Completed & Commission Logged' ELSE 'Escrow Earnings Released' END,
            CASE WHEN v_cash_commission > 0
                THEN format('Cash job completed. ৳%s (15%% platform commission) recorded for automatic offset on future online payouts.', ROUND(v_cash_commission, 0))
                ELSE format('৳%s is now available for payout.', ROUND(v_released_amount, 0))
            END,
            CASE WHEN v_cash_commission > 0 THEN 'cash_commission_logged' ELSE 'escrow_released' END,
            p_service_request_id
        );

    RETURN jsonb_build_object(
        'success', true,
        'already_verified', false,
        'escrow_released', (v_req.payment_status = 'EscrowHeld'),
        'released_amount', v_released_amount,
        'cash_commission_due', v_cash_commission
    );
END;
$$;

REVOKE ALL ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) TO authenticated;

-- 10.6 WALLET SUMMARY & PAYOUT REQUEST WITH AUTOMATIC COMMISSION OFFSET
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
    v_commission_due DECIMAL(12, 2) := 0;
    v_commission_offset DECIMAL(12, 2) := 0;
    v_outstanding_due DECIMAL(12, 2) := 0;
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
            'reserved_for_payout', 0,
            'commission_due_balance', 0,
            'commission_offset_total', 0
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

    SELECT
        COALESCE(SUM(CASE WHEN entry_type = 'CASH_COMMISSION_DUE' THEN amount_bdt ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN entry_type = 'EARNINGS_OFFSET_APPLIED' THEN amount_bdt ELSE 0 END), 0)
    INTO v_commission_due, v_commission_offset
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = v_wp_id;

    v_outstanding_due := GREATEST(0, v_commission_due - v_commission_offset);

    RETURN jsonb_build_object(
        'success', true,
        'worker_profile_id', v_wp_id,
        'available_gross', v_available_gross,
        'available_balance', GREATEST(0, v_available_gross - v_open_reserves - v_outstanding_due),
        'pending_escrow', v_pending_escrow,
        'total_earned', v_total_earned,
        'reserved_for_payout', v_open_reserves,
        'commission_due_balance', v_outstanding_due,
        'commission_offset_total', v_commission_offset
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
    v_outstanding_due DECIMAL(12, 2) := 0;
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

    SELECT GREATEST(
        0,
        COALESCE(SUM(CASE WHEN entry_type = 'CASH_COMMISSION_DUE' THEN amount_bdt ELSE 0 END), 0)
        - COALESCE(SUM(CASE WHEN entry_type = 'EARNINGS_OFFSET_APPLIED' THEN amount_bdt ELSE 0 END), 0)
    )
    INTO v_outstanding_due
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = v_wp.worker_profile_id;

    v_available := GREATEST(0, v_available_gross - v_open_reserves - v_outstanding_due);

    IF p_amount > v_available THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', format('Insufficient net available balance (৳%s available after ৳%s commission offset).', ROUND(v_available, 2), ROUND(v_outstanding_due, 2))
        );
    END IF;

    INSERT INTO public.payout_requests (
        worker_profile_id, beneficiary_type, amount, channel,
        destination_masked, destination_account, idempotency_key,
        requested_by, status, created_at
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
        'available_balance', v_available - ROUND(p_amount, 2),
        'commission_due_balance', v_outstanding_due
    );
END;
$$;

REVOKE ALL ON FUNCTION public.request_worker_payout(DECIMAL, VARCHAR, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.request_worker_payout(DECIMAL, VARCHAR, TEXT) TO authenticated;

-- 10.7 MULTI-WORKER TEAM ALLOCATION VALIDATOR & CLIENT MILESTONE RELEASE RPCS
CREATE OR REPLACE FUNCTION public.set_team_member_allocations(
    p_team_id UUID,
    p_allocations JSONB,
    p_actor_user_id TEXT,
    p_expected_pool_bdt DECIMAL DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_item JSONB;
    v_type VARCHAR(20) := NULL;
    v_sum DECIMAL(12, 2) := 0;
    v_count INTEGER := 0;
BEGIN
    IF p_allocations IS NULL OR jsonb_typeof(p_allocations) <> 'array' OR jsonb_array_length(p_allocations) = 0 THEN
        RAISE EXCEPTION 'Allocations must be a non-empty JSON array.';
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_allocations)
    LOOP
        IF v_type IS NULL THEN
            v_type := COALESCE(v_item ->> 'allocation_type', 'PERCENTAGE');
        ELSIF v_type <> COALESCE(v_item ->> 'allocation_type', 'PERCENTAGE') THEN
            RAISE EXCEPTION 'All team members in a project must share the same allocation mode (PERCENTAGE or FIXED_AMOUNT).';
        END IF;
        v_sum := v_sum + COALESCE((v_item ->> 'allocation_value')::DECIMAL, 0);
        v_count := v_count + 1;
    END LOOP;

    IF v_type = 'PERCENTAGE' AND ABS(v_sum - 100.00) > 0.01 THEN
        RAISE EXCEPTION 'Percentage allocations must sum to exactly 100%% of the 85%% worker pool (got %s%%).', v_sum;
    END IF;

    IF v_type = 'FIXED_AMOUNT' AND p_expected_pool_bdt IS NOT NULL AND ABS(v_sum - p_expected_pool_bdt) > 0.01 THEN
        RAISE EXCEPTION 'Fixed allocations (৳%s) must equal 100%% of the 85%% worker pool (৳%s).', v_sum, p_expected_pool_bdt;
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_allocations)
    LOOP
        UPDATE public.team_members
        SET allocation_type = v_type,
            allocation_value = ROUND(COALESCE((v_item ->> 'allocation_value')::DECIMAL, 0), 2)
        WHERE team_id = p_team_id
          AND worker_profile_id = (v_item ->> 'worker_profile_id')::UUID;
    END LOOP;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        p_actor_user_id,
        'team.allocations.updated',
        'team',
        p_team_id,
        jsonb_build_object('allocation_type', v_type, 'member_count', v_count, 'total', v_sum)
    );

    RETURN jsonb_build_object('success', true, 'team_id', p_team_id, 'allocation_type', v_type, 'total', v_sum);
END;
$$;

REVOKE ALL ON FUNCTION public.set_team_member_allocations(UUID, JSONB, TEXT, DECIMAL) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_team_member_allocations(UUID, JSONB, TEXT, DECIMAL) TO service_role;

CREATE OR REPLACE FUNCTION public.approve_and_release_project_milestone(p_milestone_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_milestone RECORD;
    v_released_count INTEGER := 0;
    v_released_total DECIMAL(12, 2) := 0;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT pm.*, p.client_id
    INTO v_milestone
    FROM public.project_milestones pm
    JOIN public.projects p ON p.project_id = pm.project_id
    WHERE pm.milestone_id = p_milestone_id
    FOR UPDATE OF pm;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Project milestone not found.');
    END IF;

    IF v_milestone.client_id <> v_caller THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the project client can approve milestone release.');
    END IF;

    IF v_milestone.status = 'Released' THEN
        RETURN jsonb_build_object('success', true, 'already_released', true, 'milestone_id', p_milestone_id);
    END IF;

    IF v_milestone.status NOT IN ('EscrowHeld', 'Submitted', 'ClientApproved') THEN
        RETURN jsonb_build_object('success', false, 'error', format('Milestone status %s cannot be released yet.', v_milestone.status));
    END IF;

    UPDATE public.project_milestones
    SET status = 'Released',
        approved_by = v_caller,
        approved_at = COALESCE(approved_at, v_now),
        released_at = v_now,
        updated_at = v_now
    WHERE milestone_id = p_milestone_id;

    WITH updated_rows AS (
        UPDATE public.worker_earnings
        SET status = 'Available'
        WHERE project_milestone_id = p_milestone_id
          AND status = 'Pending'
        RETURNING amount
    )
    SELECT COUNT(*), COALESCE(SUM(amount), 0)
    INTO v_released_count, v_released_total
    FROM updated_rows;

    RETURN jsonb_build_object(
        'success', true,
        'milestone_id', p_milestone_id,
        'status', 'Released',
        'released_earnings_count', v_released_count,
        'released_pool_amount', v_released_total
    );
END;
$$;

REVOKE ALL ON FUNCTION public.approve_and_release_project_milestone(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.approve_and_release_project_milestone(UUID) TO authenticated;
