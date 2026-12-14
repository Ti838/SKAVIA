-- ==============================================================================
-- HARDENING MIGRATION: FIX DORMANT PL/PGSQL RUNTIME COLUMN & TYPE DEFECTS
-- Uncovered via supabase db lint across production PostgreSQL functions.
-- Zero table drops or data loss; preserves exact RPC contracts & security posture.
-- ==============================================================================

-- 1. complete_payment_transaction: payments table does not have column currency
CREATE OR REPLACE FUNCTION public.complete_payment_transaction(
    p_payment_id UUID, p_gateway_name VARCHAR, p_gateway_tx_id VARCHAR,
    p_val_id VARCHAR, p_verified_amount DECIMAL, p_bank_tran_id VARCHAR DEFAULT NULL, p_raw_payload JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_payment public.payments%ROWTYPE; v_client_name VARCHAR(150); v_worker_profile_id UUID := NULL;
    v_worker_amount DECIMAL(10, 2); v_skavia_fee DECIMAL(10, 2);
    v_invoice_number VARCHAR(50); v_receipt_number VARCHAR(40); v_invoice_id UUID; v_tx_id UUID;
    v_earning_id UUID; v_first_earning_id UUID := NULL; v_member RECORD;
    v_pct_total DECIMAL(12, 2) := 0; v_fixed_total DECIMAL(12, 2) := 0; v_allocated_sum DECIMAL(12, 2) := 0; v_member_share DECIMAL(12, 2) := 0;
    v_service_request_status TEXT; v_service_request_payment_status TEXT; v_milestone_status TEXT;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_payment FROM public.payments WHERE payment_id = p_payment_id FOR UPDATE;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_NOT_FOUND', 'message', 'Payment record was not found.');
    END IF;
    IF v_payment.status IN ('Completed', 'EscrowHeld') THEN
        SELECT invoice_id, invoice_number INTO v_invoice_id, v_invoice_number FROM public.invoices WHERE payment_id = p_payment_id LIMIT 1;
        SELECT receipt_number INTO v_receipt_number FROM public.payment_receipts WHERE payment_id = p_payment_id LIMIT 1;
        RETURN jsonb_build_object('success', true, 'already_settled', true, 'payment_id', p_payment_id, 'invoice_id', v_invoice_id, 'invoice_number', v_invoice_number, 'receipt_number', v_receipt_number);
    END IF;
    IF v_payment.status <> 'Pending' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_PAYMENT_STATE', 'message', 'Payment cannot be completed from current status.');
    END IF;
    IF v_payment.service_request_id IS NULL AND v_payment.project_milestone_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_TARGET_REQUIRED', 'message', 'A service request or project milestone is required for settlement.');
    END IF;
    IF v_payment.project_id IS NOT NULL AND v_payment.project_milestone_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PROJECT_MILESTONE_REQUIRED', 'message', 'Project-wide payments cannot be settled; pay a specific milestone.');
    END IF;
    IF v_payment.service_request_id IS NOT NULL THEN
        SELECT status, payment_status INTO v_service_request_status, v_service_request_payment_status
        FROM public.service_requests WHERE service_request_id = v_payment.service_request_id FOR UPDATE;
        IF NOT FOUND THEN RETURN jsonb_build_object('success', false, 'error_code', 'SERVICE_REQUEST_NOT_FOUND', 'message', 'The service request for this payment no longer exists.'); END IF;
        IF COALESCE(v_service_request_payment_status, '') IN ('EscrowHeld', 'Released', 'Paid', 'Refunded')
           OR COALESCE(v_service_request_status, '') IN ('Cancelled', 'Rejected', 'Completed') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'SERVICE_REQUEST_NOT_PAYABLE', 'message', 'The service request is already paid or no longer payable.');
        END IF;
    END IF;
    IF v_payment.project_milestone_id IS NOT NULL THEN
        SELECT status INTO v_milestone_status FROM public.project_milestones WHERE milestone_id = v_payment.project_milestone_id FOR UPDATE;
        IF NOT FOUND THEN RETURN jsonb_build_object('success', false, 'error_code', 'MILESTONE_NOT_FOUND', 'message', 'The project milestone for this payment no longer exists.'); END IF;
        IF COALESCE(v_milestone_status, '') NOT IN ('Pending', 'AwaitingPayment') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'MILESTONE_NOT_PAYABLE', 'message', 'The project milestone is already paid or no longer payable.');
        END IF;
    END IF;
    IF ABS(COALESCE(p_verified_amount, 0) - v_payment.total_amount) > 1.0 THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'AMOUNT_MISMATCH', 'message', 'Verified gateway amount does not match server total.');
    END IF;

    SELECT COALESCE(NULLIF(trim(full_name), ''), 'SKAVIA Customer') INTO v_client_name FROM public.users WHERE user_id = v_payment.client_id;
    v_client_name := COALESCE(v_client_name, 'SKAVIA Customer');
    v_skavia_fee := ROUND(v_payment.skavia_fee, 2);
    v_worker_amount := COALESCE(v_payment.worker_amount, ROUND(v_payment.total_amount - v_skavia_fee, 2));

    UPDATE public.payments
    SET status = 'Completed', paid_at = COALESCE(paid_at, v_now),
        gateway_name = COALESCE(NULLIF(trim(p_gateway_name), ''), gateway_name, 'sslcommerz'),
        val_id = COALESCE(p_val_id, val_id), bank_tran_id = COALESCE(p_bank_tran_id, p_gateway_tx_id, bank_tran_id),
        worker_amount = v_worker_amount
    WHERE payment_id = p_payment_id;

    IF v_payment.service_request_id IS NOT NULL THEN
        UPDATE public.service_requests
        SET payment_status = 'EscrowHeld', escrow_status = 'Held',
            status = CASE WHEN status = 'AwaitingPayment' THEN 'Requested' ELSE status END, updated_at = v_now
        WHERE service_request_id = v_payment.service_request_id RETURNING worker_profile_id INTO v_worker_profile_id;
    END IF;
    IF v_payment.project_milestone_id IS NOT NULL THEN
        UPDATE public.project_milestones SET status = 'EscrowHeld', updated_at = v_now
        WHERE milestone_id = v_payment.project_milestone_id AND status IN ('Pending', 'AwaitingPayment');
    END IF;

    INSERT INTO public.transactions (payment_id, gateway_name, gateway_tx_id, val_id, bank_tran_id, amount, status, raw_gateway_payload, created_at)
    VALUES (p_payment_id, COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'), p_gateway_tx_id, p_val_id,
            COALESCE(p_bank_tran_id, p_gateway_tx_id), v_payment.total_amount, 'Completed', COALESCE(p_raw_payload, '{}'::jsonb), v_now)
    RETURNING transaction_id INTO v_tx_id;

    v_invoice_number := public.next_skavia_document_number(CASE WHEN v_payment.project_milestone_id IS NOT NULL THEN 'milestone_invoice' ELSE 'service_invoice' END);
    v_receipt_number := public.next_skavia_document_number('payment_receipt');

    INSERT INTO public.invoices (payment_id, invoice_number, client_name, worker_amount, skavia_fee, total_amount, issued_at)
    VALUES (p_payment_id, v_invoice_number, v_client_name, v_worker_amount, v_skavia_fee, v_payment.total_amount, v_now)
    ON CONFLICT (payment_id) DO UPDATE SET client_name = EXCLUDED.client_name
    RETURNING invoice_id, invoice_number INTO v_invoice_id, v_invoice_number;

    INSERT INTO public.payment_receipts (payment_id, invoice_id, receipt_number, client_id, service_request_id, project_id, milestone_id, amount_bdt, currency, payment_method, gateway_tx_id, paid_at, status, created_at)
    VALUES (p_payment_id, v_invoice_id, v_receipt_number, v_payment.client_id, v_payment.service_request_id, v_payment.project_id, v_payment.project_milestone_id,
            v_payment.total_amount, 'BDT', COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'), COALESCE(p_gateway_tx_id, p_val_id, 'sslcommerz'), v_now, 'Paid', v_now)
    ON CONFLICT (payment_id) DO NOTHING;

    SELECT receipt_number INTO v_receipt_number FROM public.payment_receipts WHERE payment_id = p_payment_id LIMIT 1;

    IF v_worker_profile_id IS NOT NULL THEN
        INSERT INTO public.worker_earnings (worker_profile_id, payment_id, amount, status, allocation_percent, created_at)
        VALUES (v_worker_profile_id, p_payment_id, v_worker_amount, 'Pending', 100.00, v_now)
        ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
        RETURNING earning_id INTO v_earning_id;
        INSERT INTO public.payment_worker_allocations (payment_id, worker_profile_id, original_amount_bdt)
        VALUES (p_payment_id, v_worker_profile_id, v_worker_amount) ON CONFLICT (payment_id, worker_profile_id) DO NOTHING;
    ELSIF v_payment.project_id IS NOT NULL THEN
        SELECT COALESCE(SUM(CASE WHEN tm.allocation_type = 'PERCENTAGE' THEN tm.allocation_value ELSE 0 END), 0),
               COALESCE(SUM(CASE WHEN tm.allocation_type = 'FIXED_AMOUNT' THEN tm.allocation_value ELSE 0 END), 0)
        INTO v_pct_total, v_fixed_total
        FROM public.teams t JOIN public.team_members tm ON tm.team_id = t.team_id WHERE t.project_id = v_payment.project_id;
        IF v_pct_total > 0 OR v_fixed_total > 0 THEN
            FOR v_member IN
                SELECT tm.worker_profile_id, tm.allocation_type, tm.allocation_value, tm.is_team_leader
                FROM public.teams t JOIN public.team_members tm ON tm.team_id = t.team_id
                WHERE t.project_id = v_payment.project_id ORDER BY tm.is_team_leader DESC, tm.joined_at ASC
            LOOP
                IF v_member.allocation_type = 'FIXED_AMOUNT' AND v_fixed_total > 0 THEN v_member_share := ROUND(v_worker_amount * (v_member.allocation_value / v_fixed_total), 2);
                ELSIF v_pct_total > 0 THEN v_member_share := ROUND(v_worker_amount * (v_member.allocation_value / v_pct_total), 2);
                ELSE v_member_share := 0; END IF;
                IF v_member_share > 0 THEN
                    INSERT INTO public.worker_earnings (worker_profile_id, payment_id, project_milestone_id, amount, status, allocation_percent, created_at)
                    VALUES (v_member.worker_profile_id, p_payment_id, v_payment.project_milestone_id, v_member_share, 'Pending', ROUND((v_member_share / NULLIF(v_worker_amount, 0)) * 100, 2), v_now)
                    ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
                    RETURNING earning_id INTO v_earning_id;
                    IF v_first_earning_id IS NULL THEN v_first_earning_id := v_earning_id; END IF;
                    v_allocated_sum := v_allocated_sum + v_member_share;
                END IF;
            END LOOP;
            IF v_first_earning_id IS NOT NULL AND ABS(v_worker_amount - v_allocated_sum) > 0 THEN
                UPDATE public.worker_earnings SET amount = amount + (v_worker_amount - v_allocated_sum) WHERE earning_id = v_first_earning_id;
            END IF;
            v_earning_id := v_first_earning_id;
            INSERT INTO public.payment_worker_allocations (payment_id, worker_profile_id, original_amount_bdt)
            SELECT payment_id, worker_profile_id, ROUND(SUM(amount), 2) FROM public.worker_earnings WHERE payment_id = p_payment_id GROUP BY payment_id, worker_profile_id
            ON CONFLICT (payment_id, worker_profile_id) DO NOTHING;
        END IF;
    END IF;

    PERFORM public.post_balanced_journal_entry(
        'PAYMENT_CAPTURED', p_payment_id, v_payment.branch_id,
        format('Payment captured into escrow (%s)', v_receipt_number), 'payment_captured:' || p_payment_id::text,
        jsonb_build_array(
            jsonb_build_object('account_code', '1010', 'debit_bdt', v_payment.total_amount, 'credit_bdt', 0, 'client_id', v_payment.client_id, 'memo', 'Gateway clearing receivable'),
            jsonb_build_object('account_code', '2010', 'debit_bdt', 0, 'credit_bdt', v_payment.total_amount, 'client_id', v_payment.client_id, 'memo', 'Customer escrow liability')
        ), v_payment.client_id, jsonb_build_object('invoice_number', v_invoice_number, 'receipt_number', v_receipt_number)
    );

    INSERT INTO public.financial_documents (
        document_number, document_type, status, branch_id, owner_user_id, payment_id, service_request_id, project_id, milestone_id,
        currency, subtotal_bdt, platform_fee_bdt, tax_bdt, total_bdt, verification_token_hash, payload_snapshot, idempotency_key, issued_by, issued_at
    ) VALUES (
        v_invoice_number, CASE WHEN v_payment.project_milestone_id IS NOT NULL THEN 'milestone_invoice' ELSE 'service_invoice' END,
        'Paid', v_payment.branch_id, v_payment.client_id, p_payment_id, v_payment.service_request_id, v_payment.project_id, v_payment.project_milestone_id,
        'BDT', v_worker_amount, v_skavia_fee, 0, v_payment.total_amount,
        encode(sha256(convert_to(v_invoice_number || ':' || p_payment_id::text, 'UTF8')), 'hex'),
        jsonb_build_object('client_name', v_client_name, 'gateway_name', p_gateway_name, 'gateway_tx_id', p_gateway_tx_id),
        'doc_invoice:' || p_payment_id::text, v_payment.client_id, v_now
    ) ON CONFLICT (idempotency_key) DO NOTHING;

    INSERT INTO public.financial_documents (
        document_number, document_type, status, branch_id, owner_user_id, payment_id, service_request_id, project_id, milestone_id,
        currency, subtotal_bdt, platform_fee_bdt, tax_bdt, total_bdt, verification_token_hash, payload_snapshot, idempotency_key, issued_by, issued_at
    ) VALUES (
        v_receipt_number, 'payment_receipt', 'Paid', v_payment.branch_id, v_payment.client_id, p_payment_id, v_payment.service_request_id, v_payment.project_id, v_payment.project_milestone_id,
        'BDT', v_worker_amount, v_skavia_fee, 0, v_payment.total_amount,
        encode(sha256(convert_to(v_receipt_number || ':' || p_payment_id::text, 'UTF8')), 'hex'),
        jsonb_build_object('client_name', v_client_name, 'gateway_name', p_gateway_name, 'gateway_tx_id', p_gateway_tx_id, 'invoice_number', v_invoice_number),
        'doc_receipt:' || p_payment_id::text, v_payment.client_id, v_now
    ) ON CONFLICT (idempotency_key) DO NOTHING;

    RETURN jsonb_build_object(
        'success', true, 'already_settled', false, 'payment_id', p_payment_id, 'invoice_id', v_invoice_id,
        'invoice_number', v_invoice_number, 'receipt_number', v_receipt_number, 'transaction_id', v_tx_id,
        'earning_id', v_earning_id, 'amount', v_payment.total_amount, 'status', 'Completed', 'paid_at', v_now
    );
END;
$$;

REVOKE ALL ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) TO service_role;

-- 2. settle_approved_refund: remove unused PL/pgSQL declarations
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
    v_credit_note_number VARCHAR(40);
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

-- 3. bootstrap_primary_super_admin_atomic: audit_logs column is user_id
CREATE OR REPLACE FUNCTION public.bootstrap_primary_super_admin_atomic(
    p_setup_token_hash TEXT,
    p_user_id TEXT,
    p_email TEXT,
    p_full_name VARCHAR
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_state public.system_bootstrap_state%ROWTYPE;
    v_super_admin_role_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_state
    FROM public.system_bootstrap_state
    WHERE bootstrap_key = 'primary_super_admin'
    FOR UPDATE;

    IF v_state.is_completed THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'BOOTSTRAP_ALREADY_COMPLETED', 'message', 'Initial Primary Super Admin bootstrap is permanently locked.');
    END IF;

    IF EXISTS (SELECT 1 FROM public.admin_profiles WHERE is_primary_super_admin = TRUE) THEN
        UPDATE public.system_bootstrap_state
        SET is_completed = TRUE, completed_at = COALESCE(completed_at, v_now), setup_token_hash = NULL, token_expires_at = NULL, updated_at = v_now
        WHERE bootstrap_key = 'primary_super_admin';
        RETURN jsonb_build_object('success', false, 'error_code', 'PRIMARY_SUPER_ADMIN_EXISTS', 'message', 'An active Primary Super Admin already exists.');
    END IF;

    IF COALESCE(trim(v_state.setup_token_hash), '') = ''
       OR v_state.setup_token_hash IS DISTINCT FROM p_setup_token_hash
       OR (v_state.token_expires_at IS NOT NULL AND v_state.token_expires_at <= v_now) THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_BOOTSTRAP_TOKEN', 'message', 'Bootstrap setup token is missing, invalid, or expired.');
    END IF;

    SELECT role_id INTO v_super_admin_role_id FROM public.roles WHERE role_name = 'Super Admin';
    IF v_super_admin_role_id IS NULL THEN
        RAISE EXCEPTION 'Canonical Super Admin role is missing.';
    END IF;

    INSERT INTO public.users (user_id, full_name, email, status, account_status, verification_status, active_mode)
    VALUES (p_user_id, trim(p_full_name), lower(trim(p_email)), 'Active', 'active', 'Verified', 'admin')
    ON CONFLICT (user_id) DO UPDATE
    SET full_name = EXCLUDED.full_name, email = EXCLUDED.email, status = 'Active', account_status = 'active', verification_status = 'Verified', active_mode = 'admin';

    INSERT INTO public.user_roles (user_id, role_id) VALUES (p_user_id, v_super_admin_role_id) ON CONFLICT (user_id, role_id) DO NOTHING;

    INSERT INTO public.admin_profiles (user_id, is_primary_super_admin, mfa_enforced, permission_version)
    VALUES (p_user_id, TRUE, FALSE, 1)
    ON CONFLICT (user_id) DO UPDATE SET is_primary_super_admin = TRUE, updated_at = v_now;

    INSERT INTO public.admin_workspace_assignments (user_id, workspace_key, is_default, is_active, assigned_by)
    SELECT p_user_id, w.workspace_key, (w.workspace_key = 'dashboard'), TRUE, p_user_id
    FROM public.admin_workspaces w WHERE w.is_active = TRUE
    ON CONFLICT (user_id, workspace_key) DO NOTHING;

    UPDATE public.system_bootstrap_state
    SET is_completed = TRUE, bootstrapped_user_id = p_user_id, bootstrapped_email = lower(trim(p_email)),
        setup_token_hash = NULL, token_expires_at = NULL, completed_at = v_now, updated_at = v_now
    WHERE bootstrap_key = 'primary_super_admin';

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details, created_at)
    VALUES (p_user_id, 'system.super_admin.bootstrapped', 'system_bootstrap_state', 'primary_super_admin',
            jsonb_build_object('email', lower(trim(p_email)), 'completed_at', v_now), v_now);

    RETURN jsonb_build_object('success', true, 'user_id', p_user_id, 'email', lower(trim(p_email)), 'completed_at', v_now);
END;
$$;

REVOKE ALL ON FUNCTION public.bootstrap_primary_super_admin_atomic(TEXT, TEXT, TEXT, VARCHAR) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.bootstrap_primary_super_admin_atomic(TEXT, TEXT, TEXT, VARCHAR) TO service_role;

-- 4. activate_admin_invitation_atomic: qualify roles.role_name against output column role_name
CREATE OR REPLACE FUNCTION public.activate_admin_invitation_atomic(
    p_invitation_id UUID,
    p_user_id TEXT,
    p_email TEXT,
    p_full_name VARCHAR
)
RETURNS TABLE (
    invitation_status VARCHAR,
    role_name VARCHAR,
    activated_user_id TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_inv public.admin_invitations%ROWTYPE;
    v_role_id UUID;
    v_now TIMESTAMPTZ := NOW();
    v_target_status VARCHAR(30);
BEGIN
    SELECT * INTO v_inv
    FROM public.admin_invitations
    WHERE invitation_id = p_invitation_id
    FOR UPDATE;

    IF NOT FOUND
       OR v_inv.status NOT IN ('SetupInProgress', 'Opened', 'Invited', 'Delivered', 'Draft', 'Failed')
       OR v_inv.expires_at <= v_now
       OR v_inv.revoked_at IS NOT NULL THEN
        RAISE EXCEPTION 'Invitation is invalid, expired, revoked, or already used';
    END IF;

    IF lower(trim(v_inv.email)) <> lower(trim(p_email)) THEN
        RAISE EXCEPTION 'Verified account email does not match the invitation';
    END IF;

    SELECT r.role_id INTO v_role_id
    FROM public.roles r
    WHERE r.role_name = v_inv.role_name;
    IF v_role_id IS NULL THEN
        RAISE EXCEPTION 'Invited administrative role is not configured';
    END IF;

    IF v_inv.role_name = 'Branch Manager'
       AND cardinality(v_inv.assigned_branch_ids) <> 1 THEN
        RAISE EXCEPTION 'Branch Manager invitation must assign exactly one branch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM unnest(v_inv.assigned_branch_ids) AS bid
        LEFT JOIN public.branches b ON b.branch_id = bid
        WHERE b.branch_id IS NULL OR b.is_active IS NOT TRUE
    ) THEN
        RAISE EXCEPTION 'Invitation contains an inactive or missing branch';
    END IF;

    v_target_status := CASE WHEN v_inv.require_approval THEN 'PendingApproval' ELSE 'Active' END;

    INSERT INTO public.users (
        user_id, full_name, email, status, account_status,
        verification_status, active_mode
    )
    VALUES (
        p_user_id, trim(p_full_name), lower(trim(p_email)),
        CASE WHEN v_target_status = 'Active' THEN 'Active' ELSE 'Inactive' END,
        CASE WHEN v_target_status = 'Active' THEN 'active' ELSE 'pending_approval' END,
        'Verified', 'admin'
    )
    ON CONFLICT (user_id) DO UPDATE
    SET full_name = EXCLUDED.full_name,
        email = EXCLUDED.email,
        status = CASE WHEN v_target_status = 'Active' THEN 'Active' ELSE public.users.status END,
        account_status = CASE WHEN v_target_status = 'Active' THEN 'active' ELSE public.users.account_status END,
        verification_status = 'Verified',
        active_mode = 'admin';

    INSERT INTO public.user_roles (user_id, role_id)
    VALUES (p_user_id, v_role_id)
    ON CONFLICT (user_id, role_id) DO NOTHING;

    INSERT INTO public.admin_profiles (
        user_id, mfa_enforced, permission_version, is_primary_super_admin
    )
    VALUES (p_user_id, TRUE, 1, FALSE)
    ON CONFLICT (user_id) DO UPDATE
    SET mfa_enforced = TRUE,
        permission_version = public.admin_profiles.permission_version + 1,
        is_primary_super_admin = FALSE;

    DELETE FROM public.admin_branch_assignments
    WHERE user_id = p_user_id;

    INSERT INTO public.admin_branch_assignments (
        user_id, branch_id, is_primary, is_active, assigned_by
    )
    SELECT p_user_id, bid, ROW_NUMBER() OVER () = 1, TRUE, v_inv.invited_by
    FROM unnest(v_inv.assigned_branch_ids) AS bid;

    DELETE FROM public.admin_workspace_assignments
    WHERE user_id = p_user_id;

    INSERT INTO public.admin_workspace_assignments (
        user_id, workspace_key, is_default, is_active, assigned_by
    )
    SELECT p_user_id, workspace_key, workspace_key = v_inv.default_workspace_key,
           TRUE, v_inv.invited_by
    FROM unnest(v_inv.assigned_workspace_keys) AS workspace_key;

    DELETE FROM public.user_permission_overrides
    WHERE user_id = p_user_id
      AND reason = 'Invited profile (' || p_invitation_id::TEXT || ')';

    INSERT INTO public.user_permission_overrides (
        user_id, permission_key, effect, reason, granted_by
    )
    SELECT p_user_id,
           item->>'permissionKey',
           item->>'effect',
           'Invited profile (' || p_invitation_id::TEXT || ')',
           v_inv.invited_by
    FROM jsonb_array_elements(v_inv.permission_profile) AS item
    WHERE item->>'effect' IN ('ALLOW', 'DENY')
      AND item->>'permissionKey' IS NOT NULL;

    UPDATE public.admin_invitations
    SET status = v_target_status,
        activated_user_id = p_user_id,
        activated_at = CASE WHEN v_target_status = 'Active' THEN v_now ELSE NULL END,
        setup_started_at = COALESCE(setup_started_at, v_now),
        updated_at = v_now
    WHERE invitation_id = p_invitation_id;

    INSERT INTO public.audit_logs (
        user_id, action, entity_type, entity_id, details
    )
    VALUES (
        p_user_id,
        'admin.invitation.activated.atomic',
        'admin_invitation',
        p_invitation_id::TEXT,
        jsonb_build_object(
            'role', v_inv.role_name,
            'target_status', v_target_status,
            'branch_ids', v_inv.assigned_branch_ids
        )
    );

    RETURN QUERY
    SELECT v_target_status, v_inv.role_name, p_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.activate_admin_invitation_atomic(UUID, TEXT, TEXT, VARCHAR)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.activate_admin_invitation_atomic(UUID, TEXT, TEXT, VARCHAR)
    TO service_role;

-- 5 & 6. replace_staff_permission_assignments + activate_staff_invitation
CREATE OR REPLACE FUNCTION public.replace_staff_permission_assignments(
    p_staff_id UUID,
    p_permission_keys TEXT[],
    p_actor_user_id TEXT,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_now TIMESTAMPTZ := NOW();
    v_keys TEXT[];
BEGIN
    IF p_actor_user_id IS NULL OR length(trim(p_reason)) < 5 THEN
        RAISE EXCEPTION 'A verified actor and a meaningful reason are required';
    END IF;

    SELECT ARRAY(
        SELECT DISTINCT item.permission_key
        FROM unnest(p_permission_keys) AS item(permission_key)
        ORDER BY item.permission_key
    )
    INTO v_keys;

    IF cardinality(v_keys) = 0
       OR NOT ('staff.self' = ANY(v_keys))
       OR NOT (v_keys <@ ARRAY[
           'staff.self', 'hr.directory.view', 'hr.recruitment.manage',
           'hr.leave.manage', 'hr.staff.manage'
       ]::TEXT[]) THEN
        RAISE EXCEPTION 'Invalid staff permission assignment set';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.staff_profiles WHERE staff_id = p_staff_id) THEN
        RAISE EXCEPTION 'Staff profile not found';
    END IF;

    UPDATE public.staff_permission_assignments
    SET revoked_by = p_actor_user_id, revoked_at = v_now
    WHERE staff_id = p_staff_id AND revoked_at IS NULL;

    INSERT INTO public.staff_permission_assignments (
        staff_id, permission_key, assigned_by, assigned_at, reason
    )
    SELECT p_staff_id, item.permission_key, p_actor_user_id, v_now, trim(p_reason)
    FROM unnest(v_keys) AS item(permission_key);

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        p_actor_user_id,
        'hr.staff.permissions.updated',
        'staff_profile',
        p_staff_id::TEXT,
        jsonb_build_object('permission_keys', v_keys, 'reason', trim(p_reason))
    );
END;
$$;

REVOKE ALL ON FUNCTION public.replace_staff_permission_assignments(UUID, TEXT[], TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.replace_staff_permission_assignments(UUID, TEXT[], TEXT, TEXT)
    TO service_role;

CREATE OR REPLACE FUNCTION public.activate_staff_invitation(
    p_invitation_id UUID,
    p_user_id TEXT,
    p_email TEXT
)
RETURNS TABLE (
    staff_id UUID,
    employee_code VARCHAR,
    designation VARCHAR,
    staff_role VARCHAR,
    employee_category TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_inv public.staff_invitations%ROWTYPE;
    v_role_id UUID;
    v_staff_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_inv
    FROM public.staff_invitations
    WHERE invitation_id = p_invitation_id
    FOR UPDATE;

    IF NOT FOUND
       OR v_inv.status NOT IN ('Draft', 'Invited', 'Delivered', 'Opened')
       OR v_inv.expires_at <= v_now THEN
        RAISE EXCEPTION 'Staff invitation is invalid, expired, or already used';
    END IF;

    IF lower(trim(v_inv.email)) <> lower(trim(p_email)) THEN
        RAISE EXCEPTION 'Verified account email does not match the invitation';
    END IF;

    IF EXISTS (SELECT 1 FROM public.staff_profiles WHERE user_id = p_user_id) THEN
        RAISE EXCEPTION 'This account already has a staff profile';
    END IF;

    SELECT role_id INTO v_role_id
    FROM public.roles
    WHERE role_name = v_inv.staff_role;
    IF v_role_id IS NULL THEN
        RAISE EXCEPTION 'The invited staff role is not configured';
    END IF;

    INSERT INTO public.users (
        user_id, full_name, email, status, account_status,
        verification_status, active_mode
    )
    VALUES (
        p_user_id, v_inv.full_name,
        lower(trim(v_inv.email)), 'Active', 'active', 'Verified', 'staff'
    )
    ON CONFLICT (user_id) DO NOTHING;

    -- An existing marketplace identity may also be hired as an employee. Preserve its
    -- existing profile and active mode, and fail closed if that identity is inactive
    -- or the verified email does not match the invitation.
    IF NOT EXISTS (
        SELECT 1
        FROM public.users u
        WHERE u.user_id = p_user_id
          AND lower(trim(u.email)) = lower(trim(v_inv.email))
          AND u.status = 'Active'
          AND (u.account_status IS NULL OR u.account_status = 'active')
    ) THEN
        RAISE EXCEPTION 'The verified account is not eligible for staff activation';
    END IF;

    INSERT INTO public.user_roles (user_id, role_id)
    VALUES (p_user_id, v_role_id)
    ON CONFLICT (user_id, role_id) DO NOTHING;

    INSERT INTO public.staff_profiles (
        user_id, department_id, branch_id, designation, staff_role,
        employee_category, employment_type, employment_status, manager_user_id
    )
    VALUES (
        p_user_id, v_inv.department_id, v_inv.branch_id, v_inv.designation,
        v_inv.staff_role, v_inv.employee_category, v_inv.employment_type,
        'Active', v_inv.invited_by
    )
    RETURNING staff_profiles.staff_id INTO v_staff_id;

    INSERT INTO public.staff_permission_assignments (
        staff_id, permission_key, assigned_by, assigned_at, reason
    )
    SELECT v_staff_id, key, v_inv.invited_by, v_now,
           'Explicit permission selected by inviter during staff onboarding'
    FROM (
        SELECT DISTINCT unnest(v_inv.permission_keys) AS key
    ) AS granted;

    UPDATE public.staff_invitations
    SET status = 'Activated',
        activated_user_id = p_user_id,
        activated_at = v_now,
        updated_at = v_now
    WHERE invitation_id = p_invitation_id;

    IF v_inv.application_id IS NOT NULL THEN
        UPDATE public.job_applications
        SET stage = 'Hired', updated_at = v_now
        WHERE application_id = v_inv.application_id;
    END IF;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        p_user_id, 'hr.staff.activated', 'staff_profile', v_staff_id::TEXT,
        jsonb_build_object(
            'employee_code', (SELECT sp.employee_code FROM public.staff_profiles sp WHERE sp.staff_id = v_staff_id),
            'staff_role', v_inv.staff_role,
            'employee_category', v_inv.employee_category,
            'permission_keys', v_inv.permission_keys,
            'invitation_id', p_invitation_id
        )
    );

    RETURN QUERY
    SELECT sp.staff_id, sp.employee_code, sp.designation, sp.staff_role, sp.employee_category
    FROM public.staff_profiles sp
    WHERE sp.staff_id = v_staff_id;
END;
$$;

REVOKE ALL ON FUNCTION public.activate_staff_invitation(UUID, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.activate_staff_invitation(UUID, TEXT, TEXT)
    TO service_role;

-- 7. revoke_own_session: session_id in user_sessions is TEXT
CREATE OR REPLACE FUNCTION public.revoke_own_session(p_session_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_updated TEXT;
BEGIN
    IF v_uid IS NULL OR v_uid = '' OR p_session_id IS NULL THEN
        RETURN FALSE;
    END IF;

    UPDATE public.user_sessions
    SET is_revoked = TRUE,
        revoked_at = NOW(),
        revoked_by = v_uid
    WHERE session_id = p_session_id::TEXT
      AND user_id = v_uid
      AND app_scope = 'mobile_app'
      AND is_revoked = FALSE
    RETURNING session_id INTO v_updated;

    RETURN v_updated IS NOT NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.revoke_own_session(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.revoke_own_session(UUID) TO authenticated;

-- 8. register_fcm_token: fcm_tokens uses last_used_at (not last_seen_at / updated_at)
CREATE OR REPLACE FUNCTION public.register_fcm_token(
    p_token TEXT,
    p_platform TEXT DEFAULT 'android'
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_clean_token TEXT := trim(COALESCE(p_token, ''));
    v_clean_platform TEXT := lower(trim(COALESCE(p_platform, 'android')));
BEGIN
    IF v_uid IS NULL OR v_uid = '' OR v_clean_token = '' THEN
        RETURN FALSE;
    END IF;

    IF v_clean_platform NOT IN ('android', 'ios', 'web') THEN
        RETURN FALSE;
    END IF;

    INSERT INTO public.fcm_tokens (
        user_id, device_token, platform, is_active, last_used_at
    ) VALUES (
        v_uid, v_clean_token, v_clean_platform, TRUE, NOW()
    )
    ON CONFLICT (device_token) DO UPDATE
    SET user_id = v_uid,
        platform = EXCLUDED.platform,
        is_active = TRUE,
        last_used_at = NOW();

    RETURN TRUE;
END;
$$;

REVOKE ALL ON FUNCTION public.register_fcm_token(TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_fcm_token(TEXT, TEXT) TO authenticated;

-- 9. submit_requirement_bid: post_bids uses message column, user_notifications uses category/action_route/metadata
CREATE OR REPLACE FUNCTION public.submit_requirement_bid(
    p_requirement_id UUID,
    p_proposed_price DECIMAL,
    p_estimated_arrival TEXT,
    p_proposal_note TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_wp RECORD;
    v_req RECORD;
    v_bid_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF p_proposed_price IS NULL OR p_proposed_price <= 0 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Proposed price must be greater than ৳0.');
    END IF;

    SELECT wp.worker_profile_id, u.full_name
    INTO v_wp
    FROM public.worker_profiles wp
    JOIN public.users u ON u.user_id = wp.user_id
    WHERE wp.user_id = v_uid
      AND COALESCE(u.account_status, 'active') = 'active'
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Complete your specialist profile before bidding.');
    END IF;

    SELECT requirement_id, submitted_by, title, status
    INTO v_req
    FROM public.requirements
    WHERE requirement_id = p_requirement_id;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Job requirement not found.');
    END IF;
    IF v_req.submitted_by = v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'You cannot bid on your own requirement.');
    END IF;
    IF v_req.status <> 'Open' THEN
        RETURN jsonb_build_object('success', false, 'error', 'This requirement is no longer accepting proposals.');
    END IF;

    INSERT INTO public.post_bids (
        requirement_id, worker_profile_id, proposed_price, estimated_arrival,
        message, status, created_at, updated_at
    ) VALUES (
        p_requirement_id,
        v_wp.worker_profile_id,
        ROUND(p_proposed_price, 2),
        COALESCE(NULLIF(trim(p_estimated_arrival), ''), 'Within 2 hours'),
        NULLIF(trim(COALESCE(p_proposal_note, '')), ''),
        'Submitted',
        NOW(),
        NOW()
    )
    ON CONFLICT (requirement_id, worker_profile_id) DO UPDATE
    SET proposed_price = EXCLUDED.proposed_price,
        estimated_arrival = EXCLUDED.estimated_arrival,
        message = EXCLUDED.message,
        status = 'Submitted',
        updated_at = NOW()
    WHERE public.post_bids.status IN ('Submitted', 'Withdrawn')
    RETURNING bid_id INTO v_bid_id;

    IF v_bid_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Existing accepted/declined proposal cannot be overwritten.');
    END IF;

    INSERT INTO public.user_notifications (
        user_id, title, body, category, action_route, metadata, is_read, created_at
    ) VALUES (
        v_req.submitted_by,
        'New Specialist Proposal',
        format('%s proposed ৳%s for "%s"', COALESCE(v_wp.full_name, 'Specialist'), ROUND(p_proposed_price, 0), v_req.title),
        'job_bid',
        '/live-job-feed',
        jsonb_build_object(
            'requirement_id', p_requirement_id,
            'bid_id', v_bid_id,
            'proposed_price', ROUND(p_proposed_price, 2)
        ),
        FALSE,
        NOW()
    );

    RETURN jsonb_build_object('success', true, 'bid_id', v_bid_id);
END;
$$;

REVOKE ALL ON FUNCTION public.submit_requirement_bid(UUID, DECIMAL, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_requirement_bid(UUID, DECIMAL, TEXT, TEXT) TO authenticated;
