-- =============================================================================
-- MIGRATION 24: PROPORTIONAL REFUNDS, IMMUTABLE ALLOCATION & EARNING RECOVERY
-- Keeps the existing 15% SKAVIA / 85% worker / 0% surcharge model unchanged.
-- =============================================================================

-- The previous refund implementation reversed all unreleased earnings and marked
-- every payment fully refunded. Stop here when its history cannot be reconstructed
-- without finance reconciliation; never guess an opening worker liability.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM public.worker_earnings
        WHERE payout_id IS NOT NULL
          AND payment_id IS NULL
          AND status = 'Withdrawn'
    ) THEN
        RAISE EXCEPTION 'Reconcile withdrawn worker earnings without payment_id before applying refund recovery.';
    END IF;

    IF EXISTS (SELECT 1 FROM public.refund_requests WHERE status = 'Refunded') THEN
        RAISE EXCEPTION 'Reconcile historical refunds and worker balances before applying proportional refund accounting.';
    END IF;

    IF EXISTS (SELECT 1 FROM public.payments WHERE status = 'Refunded') THEN
        RAISE EXCEPTION 'Reconcile payments already marked Refunded before applying proportional refund accounting.';
    END IF;

    IF EXISTS (
        SELECT p.payment_id
        FROM public.payments p
        LEFT JOIN public.worker_earnings we ON we.payment_id = p.payment_id
        WHERE p.status IN ('Completed', 'EscrowHeld')
        GROUP BY p.payment_id, p.worker_amount, p.total_amount, p.skavia_fee
        HAVING ABS(COALESCE(SUM(we.amount), 0) - COALESCE(p.worker_amount, p.total_amount - p.skavia_fee)) > 0.02
    ) THEN
        RAISE EXCEPTION 'Reconcile completed payments with missing worker earnings before refund allocation backfill.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.payments p
        WHERE p.status IN ('Completed', 'EscrowHeld')
          AND (
              ABS(COALESCE(p.worker_amount, p.total_amount - p.skavia_fee) - ROUND(p.total_amount * 0.85, 2)) > 0.02
              OR ABS(p.skavia_fee - ROUND(p.total_amount * 0.15, 2)) > 0.02
          )
    ) THEN
        RAISE EXCEPTION 'Reconcile completed payments outside the existing 15/85/0 model before applying refund recovery.';
    END IF;
END;
$$;

ALTER TABLE public.refund_requests
    ADD COLUMN IF NOT EXISTS approved_refund_amount DECIMAL(12, 2),
    ADD COLUMN IF NOT EXISTS refund_trans_id VARCHAR(30);

ALTER TABLE public.refund_requests
    DROP CONSTRAINT IF EXISTS refund_requests_status_check;

ALTER TABLE public.refund_requests
    ADD CONSTRAINT refund_requests_status_check
    CHECK (status IN ('Requested', 'Approved', 'Processing', 'Refunded', 'Rejected', 'Failed'));

CREATE UNIQUE INDEX IF NOT EXISTS idx_refund_requests_refund_trans_id
    ON public.refund_requests (refund_trans_id)
    WHERE refund_trans_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_refund_requests_gateway_refund_id
    ON public.refund_requests (gateway_refund_id)
    WHERE gateway_refund_id IS NOT NULL;

ALTER TABLE public.payments
    ADD COLUMN IF NOT EXISTS refunded_amount DECIMAL(12, 2) NOT NULL DEFAULT 0 CHECK (refunded_amount >= 0),
    ADD COLUMN IF NOT EXISTS refund_status VARCHAR(24) NOT NULL DEFAULT 'None'
        CHECK (refund_status IN ('None', 'PartiallyRefunded', 'Refunded'));

ALTER TABLE public.transactions
    ADD COLUMN IF NOT EXISTS refund_request_id UUID
        REFERENCES public.refund_requests(refund_id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_one_per_refund_request
    ON public.transactions (refund_request_id)
    WHERE refund_request_id IS NOT NULL;

-- Immutable baseline allocation for each worker's share of a settled payment.
CREATE TABLE IF NOT EXISTS public.payment_worker_allocations (
    allocation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id UUID NOT NULL REFERENCES public.payments(payment_id) ON DELETE RESTRICT,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE RESTRICT,
    original_amount_bdt DECIMAL(12, 2) NOT NULL CHECK (original_amount_bdt > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (payment_id, worker_profile_id)
);

INSERT INTO public.payment_worker_allocations (payment_id, worker_profile_id, original_amount_bdt)
SELECT payment_id, worker_profile_id, ROUND(SUM(amount), 2)
FROM public.worker_earnings
WHERE payment_id IS NOT NULL
GROUP BY payment_id, worker_profile_id
HAVING SUM(amount) > 0
ON CONFLICT (payment_id, worker_profile_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.refund_financial_allocations (
    refund_request_id UUID PRIMARY KEY REFERENCES public.refund_requests(refund_id) ON DELETE RESTRICT,
    payment_id UUID NOT NULL REFERENCES public.payments(payment_id) ON DELETE RESTRICT,
    actual_refund_amount DECIMAL(12, 2) NOT NULL CHECK (actual_refund_amount > 0),
    cumulative_refund_amount DECIMAL(12, 2) NOT NULL CHECK (cumulative_refund_amount > 0),
    skavia_share_refund DECIMAL(12, 2) NOT NULL CHECK (skavia_share_refund >= 0),
    worker_share_refund DECIMAL(12, 2) NOT NULL CHECK (worker_share_refund >= 0),
    commission_percent_snapshot DECIMAL(5, 4) NOT NULL CHECK (commission_percent_snapshot >= 0 AND commission_percent_snapshot <= 0.5000),
    gateway_refund_id VARCHAR(120) NOT NULL UNIQUE,
    approved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (ABS(actual_refund_amount - skavia_share_refund - worker_share_refund) <= 0.01)
);

CREATE TABLE IF NOT EXISTS public.worker_refund_recovery_ledger (
    ledger_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    refund_request_id UUID NOT NULL REFERENCES public.refund_requests(refund_id) ON DELETE RESTRICT,
    payment_id UUID NOT NULL REFERENCES public.payments(payment_id) ON DELETE RESTRICT,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE RESTRICT,
    source_earning_id UUID REFERENCES public.worker_earnings(earning_id) ON DELETE RESTRICT,
    entry_type VARCHAR(32) NOT NULL CHECK (
        entry_type IN ('REFUND_SHARE', 'EARNINGS_REVERSED', 'RECOVERY_DUE', 'EARNINGS_OFFSET_APPLIED')
    ),
    amount_bdt DECIMAL(12, 2) NOT NULL CHECK (amount_bdt > 0),
    idempotency_key VARCHAR(180) NOT NULL UNIQUE,
    notes TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_refund_financial_allocations_payment
    ON public.refund_financial_allocations (payment_id, created_at);
CREATE INDEX IF NOT EXISTS idx_worker_refund_recovery_balance
    ON public.worker_refund_recovery_ledger (worker_profile_id, entry_type, created_at);
CREATE INDEX IF NOT EXISTS idx_worker_refund_recovery_source_earning
    ON public.worker_refund_recovery_ledger (source_earning_id)
    WHERE source_earning_id IS NOT NULL;

ALTER TABLE public.payment_worker_allocations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.refund_financial_allocations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.worker_refund_recovery_ledger ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Workers read own refund recovery ledger" ON public.worker_refund_recovery_ledger;
CREATE POLICY "Workers read own refund recovery ledger"
    ON public.worker_refund_recovery_ledger FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.worker_profiles wp
            WHERE wp.worker_profile_id = worker_refund_recovery_ledger.worker_profile_id
              AND wp.user_id = (SELECT public.skavia_uid())
        )
    );

GRANT SELECT ON public.worker_refund_recovery_ledger TO authenticated;
GRANT ALL ON public.payment_worker_allocations TO service_role;
GRANT ALL ON public.refund_financial_allocations TO service_role;
GRANT ALL ON public.worker_refund_recovery_ledger TO service_role;

CREATE OR REPLACE FUNCTION public.fn_reject_financial_history_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION 'Financial history table % is append-only; UPDATE and DELETE are prohibited.', TG_TABLE_NAME;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_reject_financial_history_mutation() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_refund_financial_allocations_immutable ON public.refund_financial_allocations;
CREATE TRIGGER trg_refund_financial_allocations_immutable
    BEFORE UPDATE OR DELETE ON public.refund_financial_allocations
    FOR EACH ROW EXECUTE FUNCTION public.fn_reject_financial_history_mutation();

DROP TRIGGER IF EXISTS trg_worker_refund_recovery_ledger_immutable ON public.worker_refund_recovery_ledger;
CREATE TRIGGER trg_worker_refund_recovery_ledger_immutable
    BEFORE UPDATE OR DELETE ON public.worker_refund_recovery_ledger
    FOR EACH ROW EXECUTE FUNCTION public.fn_reject_financial_history_mutation();

DROP TRIGGER IF EXISTS trg_worker_commission_ledger_immutable ON public.worker_commission_ledger;
CREATE TRIGGER trg_worker_commission_ledger_immutable
    BEFORE UPDATE OR DELETE ON public.worker_commission_ledger
    FOR EACH ROW EXECUTE FUNCTION public.fn_reject_financial_history_mutation();

DROP TRIGGER IF EXISTS trg_credit_notes_immutable ON public.credit_notes;
CREATE TRIGGER trg_credit_notes_immutable
    BEFORE UPDATE OR DELETE ON public.credit_notes
    FOR EACH ROW EXECUTE FUNCTION public.fn_reject_financial_history_mutation();

CREATE OR REPLACE FUNCTION public.fn_sync_payment_worker_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.payment_id IS NULL OR NEW.payout_id IS NOT NULL OR NEW.status NOT IN ('Pending', 'Available') THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.refund_financial_allocations rfa
        WHERE rfa.payment_id = NEW.payment_id
    ) THEN
        RETURN NEW;
    END IF;

    INSERT INTO public.payment_worker_allocations (payment_id, worker_profile_id, original_amount_bdt)
    VALUES (NEW.payment_id, NEW.worker_profile_id, ROUND(NEW.amount, 2))
    ON CONFLICT (payment_id, worker_profile_id) DO NOTHING;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_sync_payment_worker_allocation() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_sync_payment_worker_allocation ON public.worker_earnings;
CREATE TRIGGER trg_sync_payment_worker_allocation
    AFTER INSERT OR UPDATE ON public.worker_earnings
    FOR EACH ROW EXECUTE FUNCTION public.fn_sync_payment_worker_allocation();

DROP TRIGGER IF EXISTS trg_payment_worker_allocations_immutable ON public.payment_worker_allocations;
CREATE TRIGGER trg_payment_worker_allocations_immutable
    BEFORE UPDATE OR DELETE ON public.payment_worker_allocations
    FOR EACH ROW EXECUTE FUNCTION public.fn_reject_financial_history_mutation();

CREATE OR REPLACE FUNCTION public.prepare_approved_refund(p_approval_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_approval public.maker_checker_approvals%ROWTYPE;
    v_refund public.refund_requests%ROWTYPE;
    v_payment public.payments%ROWTYPE;
    v_approved_amount DECIMAL(12, 2);
    v_completed_refunds DECIMAL(12, 2) := 0;
    v_processing_refunds DECIMAL(12, 2) := 0;
    v_refund_trans_id VARCHAR(30);
    v_bank_tran_id TEXT;
BEGIN
    SELECT * INTO v_approval
    FROM public.maker_checker_approvals
    WHERE approval_id = p_approval_id
      AND action_type = 'REFUND_APPROVAL'
      AND status = 'Approved'
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'An approved refund Maker-Checker request is required.');
    END IF;

    SELECT * INTO v_refund
    FROM public.refund_requests
    WHERE refund_id::text = v_approval.entity_id
       OR approval_id = p_approval_id
    ORDER BY CASE WHEN approval_id = p_approval_id THEN 0 ELSE 1 END
    LIMIT 1
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Refund request was not found.');
    END IF;

    IF v_refund.status = 'Refunded' THEN
        RETURN jsonb_build_object(
            'success', true,
            'already_settled', true,
            'refund_id', v_refund.refund_id,
            'gateway_refund_id', v_refund.gateway_refund_id
        );
    END IF;

    SELECT * INTO v_payment
    FROM public.payments
    WHERE payment_id = v_refund.payment_id
    FOR UPDATE;

    IF NOT FOUND OR v_payment.status NOT IN ('Completed', 'EscrowHeld', 'PartiallyRefunded') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only a settled online payment can be refunded.');
    END IF;

    v_approved_amount := COALESCE(
        NULLIF(v_approval.payload ->> 'amount', '')::DECIMAL(12, 2),
        v_refund.refund_amount
    );

    IF v_approved_amount <= 0 OR v_approved_amount > v_refund.refund_amount THEN
        RETURN jsonb_build_object('success', false, 'error', 'Approved refund amount must be positive and cannot exceed the requested amount.');
    END IF;

    IF v_refund.approved_refund_amount IS NOT NULL
       AND v_refund.approved_refund_amount <> v_approved_amount
       AND v_refund.refund_trans_id IS NOT NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Refund amount cannot change after a gateway attempt; create a new refund request.');
    END IF;

    IF v_refund.status = 'Processing'
       AND v_refund.approved_refund_amount IS DISTINCT FROM v_approved_amount THEN
        RETURN jsonb_build_object('success', false, 'error', 'Refund is already processing with a different approved amount.');
    END IF;

    IF v_refund.status NOT IN ('Requested', 'Approved', 'Processing') THEN
        RETURN jsonb_build_object('success', false, 'error', format('Refund cannot be prepared from status %s.', v_refund.status));
    END IF;

    SELECT COALESCE(SUM(actual_refund_amount), 0)
    INTO v_completed_refunds
    FROM public.refund_financial_allocations
    WHERE payment_id = v_payment.payment_id;

    SELECT COALESCE(SUM(approved_refund_amount), 0)
    INTO v_processing_refunds
    FROM public.refund_requests
    WHERE payment_id = v_payment.payment_id
      AND status = 'Processing'
      AND refund_id <> v_refund.refund_id;

    IF v_completed_refunds + v_processing_refunds + v_approved_amount > v_payment.total_amount + 0.001 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Approved refunds exceed the remaining refundable payment amount.');
    END IF;

    v_refund_trans_id := COALESCE(
        v_refund.refund_trans_id,
        'SKRF' || SUBSTRING(REPLACE(v_refund.refund_id::text, '-', ''), 1, 26)
    );

    SELECT COALESCE(
        NULLIF(v_payment.bank_tran_id, ''),
        (
            SELECT COALESCE(NULLIF(t.bank_tran_id, ''), t.gateway_tx_id)
            FROM public.transactions t
            WHERE t.payment_id = v_payment.payment_id
              AND COALESCE(t.gateway_name, '') <> 'sslcommerz_refund'
            ORDER BY t.created_at DESC
            LIMIT 1
        )
    ) INTO v_bank_tran_id;

    IF COALESCE(v_bank_tran_id, '') = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Original bank transaction reference is missing.');
    END IF;

    UPDATE public.refund_requests
    SET status = 'Processing',
        approval_id = p_approval_id,
        approved_refund_amount = v_approved_amount,
        refund_trans_id = v_refund_trans_id
    WHERE refund_id = v_refund.refund_id;

    RETURN jsonb_build_object(
        'success', true,
        'already_settled', false,
        'refund_id', v_refund.refund_id,
        'payment_id', v_payment.payment_id,
        'client_id', v_payment.client_id,
        'refund_amount', v_approved_amount,
        'refund_trans_id', v_refund_trans_id,
        'gateway_refund_id', v_refund.gateway_refund_id,
        'bank_tran_id', v_bank_tran_id,
        'reason', v_refund.reason
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.settle_approved_refund(
    p_refund_id UUID,
    p_gateway_refund_id TEXT,
    p_gateway_payload JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_refund public.refund_requests%ROWTYPE;
    v_payment public.payments%ROWTYPE;
    v_alloc RECORD;
    v_earning RECORD;
    v_prior_refund_total DECIMAL(12, 2) := 0;
    v_prior_worker_share DECIMAL(12, 2) := 0;
    v_cumulative_refund DECIMAL(12, 2) := 0;
    v_cumulative_worker_target DECIMAL(12, 2) := 0;
    v_worker_amount DECIMAL(12, 2) := 0;
    v_skavia_amount DECIMAL(12, 2) := 0;
    v_total_allocations INTEGER := 0;
    v_baseline_worker_amount DECIMAL(12, 2) := 0;
    v_allocation_index INTEGER := 0;
    v_cumulative_allocated DECIMAL(12, 2) := 0;
    v_prior_worker_allocated DECIMAL(12, 2) := 0;
    v_worker_refund DECIMAL(12, 2) := 0;
    v_to_reverse DECIMAL(12, 2) := 0;
    v_reverse_amount DECIMAL(12, 2) := 0;
    v_reversed_total DECIMAL(12, 2) := 0;
    v_remaining_refund DECIMAL(12, 2) := 0;
    v_paid_worker_amount DECIMAL(12, 2) := 0;
    v_recovery_total DECIMAL(12, 2) := 0;
    v_payment_refund_status TEXT;
    v_credit_note_number VARCHAR(40);
    v_refund_request_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF COALESCE(trim(p_gateway_refund_id), '') = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'A confirmed gateway refund reference is required.');
    END IF;

    SELECT * INTO v_refund
    FROM public.refund_requests
    WHERE refund_id = p_refund_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Refund request was not found.');
    END IF;

    IF v_refund.status = 'Refunded' THEN
        SELECT * INTO v_alloc FROM public.refund_financial_allocations WHERE refund_request_id = p_refund_id;
        IF v_refund.gateway_refund_id IS DISTINCT FROM p_gateway_refund_id THEN
            RETURN jsonb_build_object('success', false, 'error', 'Refund was already settled with a different gateway reference.');
        END IF;
        RETURN jsonb_build_object(
            'success', true,
            'already_settled', true,
            'refund_id', p_refund_id,
            'actual_refund_amount', v_alloc.actual_refund_amount,
            'skavia_share_refund', v_alloc.skavia_share_refund,
            'worker_share_refund', v_alloc.worker_share_refund
        );
    END IF;

    IF v_refund.status <> 'Processing' OR v_refund.approved_refund_amount IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Refund must be approved and gateway-confirmed before settlement.');
    END IF;

    IF v_refund.gateway_refund_id IS NOT NULL
       AND v_refund.gateway_refund_id <> p_gateway_refund_id THEN
        RETURN jsonb_build_object('success', false, 'error', 'Gateway refund reference does not match the recorded attempt.');
    END IF;

    SELECT * INTO v_payment
    FROM public.payments
    WHERE payment_id = v_refund.payment_id
    FOR UPDATE;

    IF NOT FOUND OR v_refund.approved_refund_amount <= 0 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Refund payment or approved amount is invalid.');
    END IF;

    SELECT COALESCE(SUM(actual_refund_amount), 0),
           COALESCE(SUM(worker_share_refund), 0)
    INTO v_prior_refund_total, v_prior_worker_share
    FROM public.refund_financial_allocations
    WHERE payment_id = v_payment.payment_id;

    v_cumulative_refund := v_prior_refund_total + v_refund.approved_refund_amount;
    IF v_cumulative_refund > v_payment.total_amount + 0.001 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Cumulative refunds exceed the original payment.');
    END IF;

    v_worker_amount := COALESCE(v_payment.worker_amount, v_payment.total_amount - v_payment.skavia_fee);
    IF v_payment.total_amount <= 0 OR v_worker_amount < 0 OR v_worker_amount > v_payment.total_amount THEN
        RETURN jsonb_build_object('success', false, 'error', 'Original 15/85 payment allocation is invalid.');
    END IF;
    IF ABS(v_worker_amount - ROUND(v_payment.total_amount * 0.85, 2)) > 0.02
       OR ABS(v_payment.skavia_fee - ROUND(v_payment.total_amount * 0.15, 2)) > 0.02 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Payment does not match the existing 15% SKAVIA / 85% worker model.');
    END IF;

    v_cumulative_worker_target := ROUND(v_cumulative_refund * v_worker_amount / v_payment.total_amount, 2);
    v_worker_refund := v_cumulative_worker_target - v_prior_worker_share;
    v_skavia_amount := v_refund.approved_refund_amount - v_worker_refund;

    SELECT COUNT(*), COALESCE(SUM(original_amount_bdt), 0)
    INTO v_total_allocations, v_baseline_worker_amount
    FROM public.payment_worker_allocations
    WHERE payment_id = v_payment.payment_id;

    IF v_worker_amount > 0 AND v_total_allocations = 0 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Worker allocation baseline is missing for this payment.');
    END IF;
    IF ABS(v_baseline_worker_amount - v_worker_amount) > 0.02 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Worker allocation baseline does not match the original 85% payment share.');
    END IF;

    INSERT INTO public.refund_financial_allocations (
        refund_request_id, payment_id, actual_refund_amount, cumulative_refund_amount,
        skavia_share_refund, worker_share_refund, commission_percent_snapshot,
        gateway_refund_id, approved_by, created_at
    )
    VALUES (
        p_refund_id, v_payment.payment_id, v_refund.approved_refund_amount,
        v_cumulative_refund, v_skavia_amount, v_worker_refund,
        v_payment.commission_percent_snapshot, p_gateway_refund_id,
        (SELECT checker_user_id FROM public.maker_checker_approvals WHERE approval_id = v_refund.approval_id),
        v_now
    );

    FOR v_alloc IN
        SELECT allocation_id, worker_profile_id, original_amount_bdt
        FROM public.payment_worker_allocations
        WHERE payment_id = v_payment.payment_id
        ORDER BY worker_profile_id
    LOOP
        v_allocation_index := v_allocation_index + 1;
        IF v_allocation_index = v_total_allocations THEN
            v_paid_worker_amount := v_cumulative_worker_target - v_cumulative_allocated;
        ELSE
            v_paid_worker_amount := ROUND(
                v_cumulative_worker_target * v_alloc.original_amount_bdt / NULLIF(v_worker_amount, 0),
                2
            );
        END IF;
        v_cumulative_allocated := v_cumulative_allocated + v_paid_worker_amount;

        SELECT COALESCE(SUM(amount_bdt), 0)
        INTO v_prior_worker_allocated
        FROM public.worker_refund_recovery_ledger
        WHERE payment_id = v_payment.payment_id
          AND worker_profile_id = v_alloc.worker_profile_id
          AND entry_type = 'REFUND_SHARE';

        v_to_reverse := GREATEST(0, v_paid_worker_amount - v_prior_worker_allocated);
        IF v_to_reverse <= 0 THEN
            CONTINUE;
        END IF;

        INSERT INTO public.worker_refund_recovery_ledger (
            refund_request_id, payment_id, worker_profile_id, entry_type,
            amount_bdt, idempotency_key, notes, created_at
        )
        VALUES (
            p_refund_id, v_payment.payment_id, v_alloc.worker_profile_id, 'REFUND_SHARE',
            ROUND(v_to_reverse, 2), 'refund-share:' || p_refund_id::text || ':' || v_alloc.worker_profile_id::text,
            'Worker share of the approved proportional refund.', v_now
        );

        v_remaining_refund := v_to_reverse;
        v_reversed_total := 0;

        FOR v_earning IN
            SELECT earning_id, amount, status
            FROM public.worker_earnings
            WHERE payment_id = v_payment.payment_id
              AND worker_profile_id = v_alloc.worker_profile_id
              AND status IN ('Pending', 'Available')
              AND amount > 0
            ORDER BY created_at, earning_id
            FOR UPDATE
        LOOP
            EXIT WHEN v_remaining_refund <= 0.001;
            v_reverse_amount := LEAST(v_remaining_refund, v_earning.amount);

            UPDATE public.worker_earnings
            SET amount = ROUND(amount - v_reverse_amount, 2),
                status = CASE WHEN amount - v_reverse_amount <= 0.001 THEN 'Reversed' ELSE status END
            WHERE earning_id = v_earning.earning_id;

            INSERT INTO public.worker_refund_recovery_ledger (
                refund_request_id, payment_id, worker_profile_id, source_earning_id,
                entry_type, amount_bdt, idempotency_key, notes, created_at
            )
            VALUES (
                p_refund_id, v_payment.payment_id, v_alloc.worker_profile_id, v_earning.earning_id,
                'EARNINGS_REVERSED', ROUND(v_reverse_amount, 2),
                'refund-reversal:' || p_refund_id::text || ':' || v_earning.earning_id::text,
                'Unpaid or available worker earnings reversed for this refund.', v_now
            );

            v_remaining_refund := v_remaining_refund - v_reverse_amount;
            v_reversed_total := v_reversed_total + v_reverse_amount;
        END LOOP;

        IF v_remaining_refund > 0.001 THEN
            INSERT INTO public.worker_refund_recovery_ledger (
                refund_request_id, payment_id, worker_profile_id, entry_type,
                amount_bdt, idempotency_key, notes, created_at
            )
            VALUES (
                p_refund_id, v_payment.payment_id, v_alloc.worker_profile_id, 'RECOVERY_DUE',
                ROUND(v_remaining_refund, 2), 'refund-due:' || p_refund_id::text || ':' || v_alloc.worker_profile_id::text,
                'Worker share already paid out; recover only from future verified earnings.', v_now
            );
            v_recovery_total := v_recovery_total + v_remaining_refund;
        END IF;
    END LOOP;

    UPDATE public.refund_requests
    SET status = 'Refunded',
        gateway_refund_id = p_gateway_refund_id,
        refunded_at = v_now
    WHERE refund_id = p_refund_id;

    UPDATE public.payments
    SET refunded_amount = v_cumulative_refund,
        refund_status = CASE
            WHEN v_cumulative_refund >= total_amount - 0.001 THEN 'Refunded'
            ELSE 'PartiallyRefunded'
        END,
        status = CASE
            WHEN v_cumulative_refund >= total_amount - 0.001 THEN 'Refunded'
            ELSE status
        END
    WHERE payment_id = v_payment.payment_id;

    IF v_payment.service_request_id IS NOT NULL THEN
        UPDATE public.service_requests
        SET payment_status = CASE
                WHEN v_cumulative_refund >= v_payment.total_amount - 0.001 THEN 'Refunded'
                WHEN escrow_status = 'Held' THEN 'EscrowHeld'
                ELSE 'PartiallyRefunded'
            END,
            escrow_status = CASE
                WHEN v_cumulative_refund >= v_payment.total_amount - 0.001 THEN 'Refunded'
                ELSE escrow_status
            END,
            updated_at = v_now
        WHERE service_request_id = v_payment.service_request_id;
    END IF;

    IF v_payment.project_milestone_id IS NOT NULL
       AND v_cumulative_refund >= v_payment.total_amount - 0.001 THEN
        UPDATE public.project_milestones
        SET status = 'Refunded', updated_at = v_now
        WHERE milestone_id = v_payment.project_milestone_id;
    END IF;

    INSERT INTO public.transactions (
        payment_id, refund_request_id, gateway_name, gateway_tx_id, bank_tran_id,
        amount, status, raw_gateway_payload, created_at
    )
    VALUES (
        v_payment.payment_id, p_refund_id, 'sslcommerz_refund', p_gateway_refund_id,
        v_payment.bank_tran_id, -v_refund.approved_refund_amount, 'Refunded',
        COALESCE(p_gateway_payload, '{}'::jsonb), v_now
    );

    UPDATE public.payment_receipts
    SET status = CASE
        WHEN v_cumulative_refund >= v_payment.total_amount - 0.001 THEN 'Refunded'
        ELSE 'PartiallyRefunded'
    END
    WHERE payment_id = v_payment.payment_id;

    v_credit_note_number := 'CRN-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_refund_id::text, '-', ''), 1, 8));
    INSERT INTO public.credit_notes (
        refund_request_id, payment_id, credit_note_number, client_id,
        refund_amount, currency, gateway_refund_id, reason, issued_at
    )
    VALUES (
        p_refund_id, v_payment.payment_id, v_credit_note_number, v_payment.client_id,
        v_refund.approved_refund_amount, 'BDT', p_gateway_refund_id, v_refund.reason, v_now
    );

    UPDATE public.maker_checker_approvals
    SET status = 'Executed', executed_at = v_now
    WHERE approval_id = v_refund.approval_id
      AND status = 'Approved';

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        v_payment.client_id,
        CASE WHEN v_cumulative_refund >= v_payment.total_amount - 0.001 THEN 'Refund Completed' ELSE 'Partial Refund Completed' END,
        format('BDT %s was refunded. Credit note %s is available.', TO_CHAR(v_refund.approved_refund_amount, 'FM9999999990.00'), v_credit_note_number),
        'refund_issued', p_refund_id
    );

    RETURN jsonb_build_object(
        'success', true,
        'refund_id', p_refund_id,
        'payment_id', v_payment.payment_id,
        'actual_refund_amount', v_refund.approved_refund_amount,
        'cumulative_refund_amount', v_cumulative_refund,
        'skavia_share_refund', v_skavia_amount,
        'worker_share_refund', v_worker_refund,
        'worker_earnings_reversed', v_worker_refund - v_recovery_total,
        'worker_recovery_due', v_recovery_total,
        'payment_refund_status', CASE
            WHEN v_cumulative_refund >= v_payment.total_amount - 0.001 THEN 'Refunded'
            ELSE 'PartiallyRefunded'
        END,
        'credit_note_number', v_credit_note_number
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_apply_worker_refund_recovery()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_is_verified BOOLEAN := FALSE;
    v_due RECORD;
    v_applied DECIMAL(12, 2) := 0;
    v_open_due DECIMAL(12, 2) := 0;
    v_remaining DECIMAL(12, 2) := 0;
    v_this_offset DECIMAL(12, 2) := 0;
    v_user_id TEXT;
BEGIN
    IF NEW.status <> 'Available' OR NEW.amount <= 0 OR NEW.payment_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'Available' THEN
            RETURN NEW;
        END IF;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.worker_refund_recovery_ledger
        WHERE source_earning_id = NEW.earning_id
          AND entry_type = 'EARNINGS_OFFSET_APPLIED'
    ) THEN
        RETURN NEW;
    END IF;

    IF NEW.project_milestone_id IS NOT NULL THEN
        SELECT EXISTS (
            SELECT 1 FROM public.project_milestones pm
            WHERE pm.milestone_id = NEW.project_milestone_id
              AND pm.status = 'Released'
        ) INTO v_is_verified;
    ELSE
        SELECT EXISTS (
            SELECT 1
            FROM public.payments p
            JOIN public.service_requests sr ON sr.service_request_id = p.service_request_id
            WHERE p.payment_id = NEW.payment_id
              AND sr.status = 'Completed'
              AND sr.otp_verified_at IS NOT NULL
        ) INTO v_is_verified;
    END IF;

    IF NOT v_is_verified THEN
        RETURN NEW;
    END IF;

    PERFORM 1 FROM public.worker_profiles
    WHERE worker_profile_id = NEW.worker_profile_id
    FOR UPDATE;

    v_remaining := NEW.amount;
    FOR v_due IN
        SELECT *
        FROM public.worker_refund_recovery_ledger
        WHERE worker_profile_id = NEW.worker_profile_id
          AND entry_type = 'RECOVERY_DUE'
        ORDER BY created_at, ledger_id
    LOOP
        EXIT WHEN v_remaining <= 0.001;

        SELECT COALESCE(SUM(amount_bdt), 0)
        INTO v_applied
        FROM public.worker_refund_recovery_ledger
        WHERE worker_profile_id = NEW.worker_profile_id
          AND refund_request_id = v_due.refund_request_id
          AND entry_type = 'EARNINGS_OFFSET_APPLIED';

        v_open_due := GREATEST(0, v_due.amount_bdt - v_applied);
        IF v_open_due <= 0.001 THEN
            CONTINUE;
        END IF;

        v_this_offset := LEAST(v_remaining, v_open_due);
        INSERT INTO public.worker_refund_recovery_ledger (
            refund_request_id, payment_id, worker_profile_id, source_earning_id,
            entry_type, amount_bdt, idempotency_key, notes, created_at
        )
        VALUES (
            v_due.refund_request_id, v_due.payment_id, NEW.worker_profile_id, NEW.earning_id,
            'EARNINGS_OFFSET_APPLIED', ROUND(v_this_offset, 2),
            'refund-offset:' || v_due.refund_request_id::text || ':' || NEW.earning_id::text,
            'Authorized offset from the next verified worker earning.', NOW()
        );

        v_remaining := v_remaining - v_this_offset;
    END LOOP;

    v_applied := ROUND(NEW.amount - v_remaining, 2);
    IF v_applied > 0 THEN
        NEW.amount := GREATEST(0, ROUND(NEW.amount - v_applied, 2));
        IF NEW.amount <= 0.001 THEN
            NEW.status := 'Reversed';
        END IF;
        SELECT user_id INTO v_user_id
        FROM public.worker_profiles
        WHERE worker_profile_id = NEW.worker_profile_id;

        IF v_user_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, title, body, type, reference_id)
            VALUES (
                v_user_id,
                'Refund Recovery Offset Applied',
                format('BDT %s from this verified earning was applied to an approved refund recovery. No wallet balance was debited.', TO_CHAR(v_applied, 'FM9999999990.00')),
                'refund_recovery_offset', NEW.earning_id
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_apply_worker_refund_recovery() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_apply_worker_refund_recovery ON public.worker_earnings;
CREATE TRIGGER trg_apply_worker_refund_recovery
    BEFORE INSERT OR UPDATE OF status ON public.worker_earnings
    FOR EACH ROW EXECUTE FUNCTION public.fn_apply_worker_refund_recovery();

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
    v_refund_recovery_due DECIMAL(12, 2) := 0;
    v_refund_recovery_offset DECIMAL(12, 2) := 0;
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
            'success', true, 'worker_profile_id', NULL,
            'available_balance', 0, 'pending_escrow', 0,
            'total_earned', 0, 'reserved_for_payout', 0,
            'commission_due_balance', 0, 'commission_offset_total', 0,
            'refund_recovery_due_balance', 0, 'refund_recovery_offset_total', 0
        );
    END IF;

    SELECT
        COALESCE(SUM(CASE WHEN status = 'Available' THEN amount ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN status = 'Pending' THEN amount ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN status IN ('Available', 'Withdrawn') THEN amount ELSE 0 END), 0)
    INTO v_available_gross, v_pending_escrow, v_total_earned
    FROM public.worker_earnings
    WHERE worker_profile_id = v_wp_id;

    SELECT COALESCE(SUM(amount), 0) INTO v_open_reserves
    FROM public.payout_requests
    WHERE worker_profile_id = v_wp_id
      AND status IN ('Requested', 'PendingApproval', 'Approved');

    SELECT
        COALESCE(SUM(CASE WHEN entry_type = 'CASH_COMMISSION_DUE' THEN amount_bdt ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN entry_type = 'EARNINGS_OFFSET_APPLIED' THEN amount_bdt ELSE 0 END), 0)
    INTO v_commission_due, v_commission_offset
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = v_wp_id;

    SELECT
        COALESCE(SUM(CASE WHEN entry_type = 'RECOVERY_DUE' THEN amount_bdt ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN entry_type = 'EARNINGS_OFFSET_APPLIED' THEN amount_bdt ELSE 0 END), 0)
    INTO v_refund_recovery_due, v_refund_recovery_offset
    FROM public.worker_refund_recovery_ledger
    WHERE worker_profile_id = v_wp_id;

    RETURN jsonb_build_object(
        'success', true,
        'worker_profile_id', v_wp_id,
        'available_gross', v_available_gross,
        'available_balance', GREATEST(0, v_available_gross - v_open_reserves - GREATEST(0, v_commission_due - v_commission_offset)),
        'pending_escrow', v_pending_escrow,
        'total_earned', v_total_earned,
        'reserved_for_payout', v_open_reserves,
        'commission_due_balance', GREATEST(0, v_commission_due - v_commission_offset),
        'commission_offset_total', v_commission_offset,
        'refund_recovery_due_balance', GREATEST(0, v_refund_recovery_due - v_refund_recovery_offset),
        'refund_recovery_offset_total', v_refund_recovery_offset
    );
END;
$$;

REVOKE ALL ON FUNCTION public.prepare_approved_refund(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prepare_approved_refund(UUID) TO service_role;
REVOKE ALL ON FUNCTION public.settle_approved_refund(UUID, TEXT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.settle_approved_refund(UUID, TEXT, JSONB) TO service_role;
REVOKE ALL ON FUNCTION public.get_worker_wallet_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_worker_wallet_summary() TO authenticated;
