-- Booking and payment rules: no work or completion without an agreed price and
-- arranged payment; late gateway payments are never lost; bid bookings are
-- payable; the specialist is told when the customer pays or chooses cash.
-- Function bodies are the latest definitions with only those changes. Safe to re-run.
BEGIN;

ALTER TABLE public.payments ADD COLUMN IF NOT EXISTS unapplied_reason TEXT;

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
    v_unapplied TEXT := NULL; v_refund_id UUID;
BEGIN
    SELECT * INTO v_payment FROM public.payments WHERE payment_id = p_payment_id FOR UPDATE;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_NOT_FOUND', 'message', 'Payment record was not found.');
    END IF;
    IF v_payment.status IN ('Completed', 'EscrowHeld', 'Refunded') THEN
        SELECT invoice_id, invoice_number INTO v_invoice_id, v_invoice_number FROM public.invoices WHERE payment_id = p_payment_id LIMIT 1;
        SELECT receipt_number INTO v_receipt_number FROM public.payment_receipts WHERE payment_id = p_payment_id LIMIT 1;
        RETURN jsonb_build_object('success', true, 'already_settled', true, 'payment_id', p_payment_id, 'invoice_id', v_invoice_id, 'invoice_number', v_invoice_number, 'receipt_number', v_receipt_number);
    END IF;
    -- A checkout that was superseded or marked failed can still be paid at the
    -- gateway. This function only runs after gateway validation, so accept it.
    IF v_payment.status NOT IN ('Pending', 'Cancelled', 'Failed') THEN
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
            v_unapplied := 'The booking was already paid, completed or cancelled when this payment arrived.';
        END IF;
    END IF;
    IF v_payment.project_milestone_id IS NOT NULL THEN
        SELECT status INTO v_milestone_status FROM public.project_milestones WHERE milestone_id = v_payment.project_milestone_id FOR UPDATE;
        IF NOT FOUND THEN RETURN jsonb_build_object('success', false, 'error_code', 'MILESTONE_NOT_FOUND', 'message', 'The project milestone for this payment no longer exists.'); END IF;
        IF COALESCE(v_milestone_status, '') NOT IN ('Pending', 'AwaitingPayment') THEN
            v_unapplied := 'The project milestone was already paid or closed when this payment arrived.';
        END IF;
    END IF;
    IF ABS(COALESCE(p_verified_amount, 0) - v_payment.total_amount) > 1.0 THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'AMOUNT_MISMATCH', 'message', 'Verified gateway amount does not match server total.');
    END IF;

    -- Money was taken but cannot be applied: record it, hold it as a customer
    -- liability and raise a refund request. No worker share and no commission.
    IF v_unapplied IS NOT NULL THEN
        UPDATE public.payments
        SET status = 'Completed', paid_at = COALESCE(paid_at, v_now),
            gateway_name = COALESCE(NULLIF(trim(p_gateway_name), ''), gateway_name, 'sslcommerz'),
            val_id = COALESCE(p_val_id, val_id), bank_tran_id = COALESCE(p_bank_tran_id, p_gateway_tx_id, bank_tran_id),
            skavia_fee = 0, worker_amount = total_amount, unapplied_reason = v_unapplied
        WHERE payment_id = p_payment_id;

        INSERT INTO public.transactions (payment_id, gateway_name, gateway_tx_id, val_id, bank_tran_id, amount, status, raw_gateway_payload, created_at)
        VALUES (p_payment_id, COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'), p_gateway_tx_id, p_val_id,
                COALESCE(p_bank_tran_id, p_gateway_tx_id), v_payment.total_amount, 'Completed', COALESCE(p_raw_payload, '{}'::jsonb), v_now)
        RETURNING transaction_id INTO v_tx_id;

        PERFORM public.post_balanced_journal_entry(
            'PAYMENT_CAPTURED', p_payment_id, v_payment.branch_id,
            'Late gateway payment held for refund', 'payment_captured:' || p_payment_id::text,
            jsonb_build_array(
                jsonb_build_object('account_code', '1010', 'debit_bdt', v_payment.total_amount, 'credit_bdt', 0, 'client_id', v_payment.client_id, 'memo', 'Gateway clearing receivable'),
                jsonb_build_object('account_code', '2010', 'debit_bdt', 0, 'credit_bdt', v_payment.total_amount, 'client_id', v_payment.client_id, 'memo', 'Customer money awaiting refund')
            ), v_payment.client_id, jsonb_build_object('unapplied_reason', v_unapplied)
        );

        INSERT INTO public.refund_requests (payment_id, refund_amount, reason, status, idempotency_key, requested_by)
        VALUES (p_payment_id, v_payment.total_amount, v_unapplied, 'Requested', 'late-payment-' || p_payment_id::text, v_payment.client_id)
        ON CONFLICT (idempotency_key) DO NOTHING
        RETURNING refund_id INTO v_refund_id;

        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (v_payment.client_id, 'Refund Requested',
                format('We received your payment of BDT %s but could not apply it. A refund request has been raised.', TO_CHAR(v_payment.total_amount, 'FM9999999990.00')),
                'booking_update', COALESCE(v_payment.service_request_id, v_payment.project_milestone_id));

        RETURN jsonb_build_object('success', true, 'already_settled', false, 'unapplied', true,
            'payment_id', p_payment_id, 'refund_id', v_refund_id, 'transaction_id', v_tx_id,
            'amount', v_payment.total_amount, 'status', 'Completed', 'paid_at', v_now);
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

    -- Tell every specialist who earns from this payment.
    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    SELECT DISTINCT wp.user_id, 'Customer Payment Received',
           format('BDT %s was paid and is held safely until the work is confirmed.', TO_CHAR(v_payment.total_amount, 'FM9999999990.00')),
           CASE WHEN v_payment.service_request_id IS NOT NULL THEN 'booking_update' ELSE 'payment_received' END,
           COALESCE(v_payment.service_request_id, v_payment.project_milestone_id)
    FROM public.worker_earnings we
    JOIN public.worker_profiles wp ON wp.worker_profile_id = we.worker_profile_id
    WHERE we.payment_id = p_payment_id;

    RETURN jsonb_build_object(
        'success', true, 'already_settled', false, 'payment_id', p_payment_id, 'invoice_id', v_invoice_id,
        'invoice_number', v_invoice_number, 'receipt_number', v_receipt_number, 'transaction_id', v_tx_id,
        'earning_id', v_earning_id, 'amount', v_payment.total_amount, 'status', 'Completed', 'paid_at', v_now
    );
END;
$$;

REVOKE ALL ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) TO service_role;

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

    IF v_payment.unapplied_reason IS NULL AND v_worker_amount > 0 AND v_total_allocations = 0 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Worker allocation baseline is missing for this payment.');
    END IF;
    IF v_payment.unapplied_reason IS NULL AND ABS(v_baseline_worker_amount - v_worker_amount) > 0.02 THEN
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

    IF v_payment.service_request_id IS NOT NULL AND v_payment.unapplied_reason IS NULL THEN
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

    IF v_payment.project_milestone_id IS NOT NULL AND v_payment.unapplied_reason IS NULL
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

REVOKE ALL ON FUNCTION public.settle_approved_refund(UUID, TEXT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.settle_approved_refund(UUID, TEXT, JSONB) TO service_role;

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
        IF COALESCE(v_req.agreed_price, 0) <= 0 OR COALESCE(v_req.negotiation_status, 'None') NOT IN ('None', 'Agreed') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'PRICE_NOT_AGREED', 'error', 'The price is not agreed yet. Agree the price in booking chat before starting work.');
        END IF;
        IF COALESCE(v_req.payment_status, 'Unpaid') NOT IN ('EscrowHeld', 'CashPending') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_REQUIRED', 'error', 'Payment is not arranged yet. Ask the customer to pay online or choose cash before starting work.');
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
          AND p.unapplied_reason IS NULL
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

REVOKE ALL ON FUNCTION public.transition_service_request_status(UUID, VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.transition_service_request_status(UUID, VARCHAR, TEXT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.confirm_cash_on_completion_booking(p_service_request_id UUID)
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

    SELECT * INTO v_req
    FROM public.service_requests
    WHERE service_request_id = p_service_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Service booking not found.');
    END IF;

    IF v_req.client_id <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the booking customer can select Cash on Completion.');
    END IF;

    IF v_req.payment_status IN ('EscrowHeld', 'Released', 'Paid') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking already has settled payment status.');
    END IF;

    IF v_req.status IN ('Completed', 'Cancelled', 'Rejected') THEN
        RETURN jsonb_build_object('success', false, 'error', 'This booking is closed.');
    END IF;

    IF COALESCE(v_req.agreed_price, 0) <= 0 OR COALESCE(v_req.negotiation_status, 'None') NOT IN ('None', 'Agreed') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Agree the price in booking chat before choosing how to pay.');
    END IF;

    IF v_req.payment_status = 'CashPending' AND v_req.status <> 'AwaitingPayment' THEN
        RETURN jsonb_build_object('success', true, 'service_request_id', p_service_request_id, 'payment_status', 'CashPending');
    END IF;

    -- Abandon any open online checkout. If it is still paid later, settlement
    -- records it (escrow while the job is open, otherwise a refund request).
    UPDATE public.payments SET status = 'Cancelled'
    WHERE service_request_id = p_service_request_id AND status = 'Pending';

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    SELECT wp.user_id, 'Customer Chose Cash Payment',
           format('The customer will pay BDT %s in cash when the work is done.', TO_CHAR(v_req.agreed_price, 'FM9999999990.00')),
           'booking_update', p_service_request_id
    FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = v_req.worker_profile_id;

    UPDATE public.service_requests
    SET status = CASE WHEN status = 'AwaitingPayment' THEN 'Requested' ELSE status END,
        payment_status = 'CashPending',
        escrow_status = 'None',
        updated_at = NOW()
    WHERE service_request_id = p_service_request_id;

    RETURN jsonb_build_object('success', true, 'service_request_id', p_service_request_id, 'payment_status', 'CashPending');
END;
$$;

REVOKE ALL ON FUNCTION public.confirm_cash_on_completion_booking(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_cash_on_completion_booking(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.accept_requirement_bid(p_bid_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_bid RECORD;
    v_sr_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT b.*, r.submitted_by, r.title, r.location, r.category_id, r.branch_id, r.status AS requirement_status
    INTO v_bid
    FROM public.post_bids b
    JOIN public.requirements r ON r.requirement_id = b.requirement_id
    WHERE b.bid_id = p_bid_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Bid proposal not found.');
    END IF;

    IF v_bid.submitted_by <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the requirement owner may accept a proposal.');
    END IF;

    IF v_bid.status = 'Accepted' AND v_bid.service_request_id IS NOT NULL THEN
        RETURN jsonb_build_object('success', true, 'already_accepted', true, 'service_request_id', v_bid.service_request_id);
    END IF;

    IF v_bid.status <> 'Submitted' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only active Submitted proposals can be accepted.');
    END IF;

    IF v_bid.requirement_status <> 'Open' THEN
        RETURN jsonb_build_object('success', false, 'error', 'This requirement is no longer Open.');
    END IF;

    INSERT INTO public.service_requests (
        requirement_id, client_id, worker_profile_id, branch_id,
        status, scheduled_at, agreed_price, service_notes,
        negotiation_status, agreed_price_accepted_at, agreed_price_accepted_by
    )
    VALUES (
        v_bid.requirement_id, v_uid, v_bid.worker_profile_id,
        -- The branch must be the specialist's, or the insert trigger rejects it.
        COALESCE((SELECT wp.branch_id FROM public.worker_profiles wp WHERE wp.worker_profile_id = v_bid.worker_profile_id), v_bid.branch_id),
        'Requested', NOW() + INTERVAL '2 hours', v_bid.proposed_price,
        format('Accepted Bid for %s (%s)', v_bid.title, v_bid.estimated_arrival),
        'Agreed', NOW(), v_uid
    )
    RETURNING service_request_id INTO v_sr_id;

    UPDATE public.post_bids
    SET status = 'Accepted', service_request_id = v_sr_id, updated_at = NOW()
    WHERE bid_id = p_bid_id;

    UPDATE public.post_bids
    SET status = 'Declined', updated_at = NOW()
    WHERE requirement_id = v_bid.requirement_id AND bid_id <> p_bid_id AND status = 'Submitted';

    UPDATE public.requirements
    SET status = 'Assigned', updated_at = NOW()
    WHERE requirement_id = v_bid.requirement_id;

    RETURN jsonb_build_object('success', true, 'service_request_id', v_sr_id);
END;
$$;

REVOKE ALL ON FUNCTION public.accept_requirement_bid(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_requirement_bid(UUID) TO authenticated;

-- Bookings created from an accepted bid were never marked as agreed.
UPDATE public.service_requests sr
SET negotiation_status = 'Agreed',
    agreed_price_accepted_at = COALESCE(pb.updated_at, NOW()),
    agreed_price_accepted_by = sr.client_id
FROM public.post_bids pb
WHERE pb.service_request_id = sr.service_request_id
  AND pb.status = 'Accepted'
  AND sr.negotiation_status = 'None'
  AND sr.agreed_price_accepted_at IS NULL
  AND COALESCE(sr.agreed_price, 0) > 0
  AND sr.status NOT IN ('Completed', 'Cancelled', 'Rejected');

-- Cash chosen before any price was agreed: let the customer choose again.
UPDATE public.service_requests
SET payment_status = 'Unpaid'
WHERE payment_status = 'CashPending'
  AND status NOT IN ('Completed', 'Cancelled', 'Rejected')
  AND (COALESCE(agreed_price, 0) <= 0 OR negotiation_status NOT IN ('None', 'Agreed'));

COMMIT;
