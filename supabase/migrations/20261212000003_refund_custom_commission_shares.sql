-- Use each settled payment's recorded worker/platform split for approved refunds.
-- The default remains 15/85/0; custom approved rates are also reversed proportionally.
BEGIN;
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
    v_skavia_amount := COALESCE(v_payment.skavia_fee, 0);

    IF v_payment.total_amount <= 0
       OR v_worker_amount IS NULL
       OR v_worker_amount < 0
       OR v_worker_amount > v_payment.total_amount
       OR v_skavia_amount < 0
       OR v_skavia_amount > v_payment.total_amount THEN
        RETURN jsonb_build_object('success', false, 'error', 'Original payment allocation is invalid.');
    END IF;

    IF ABS(v_worker_amount + v_skavia_amount - v_payment.total_amount) > 0.02 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Recorded worker and platform shares do not reconcile to the original payment.');
    END IF;

    -- Calculate each partial refund from the immutable share snapshot on this payment.
    -- The default remains 15% platform / 85% worker, while approved custom rates
    -- are refunded proportionally using the original stored worker/platform amounts.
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
        RETURN jsonb_build_object('success', false, 'error', 'Worker allocation baseline does not match the payment recorded worker share.');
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
COMMIT;