-- ==============================================================================
-- MIGRATION 21: COMPREHENSIVE SECURITY, PAYMENT SETTLEMENT & WORKFLOW FIXES
-- 1. Restore complete_payment_transaction() schema column parity + team splits
-- 2. Enforce BEFORE INSERT OR UPDATE privileged-field & active_mode='admin' locks
-- 3. Tighten project_milestones client insert status and trigger REVOKEs
-- 4. Safe RPCs: revoke_own_session, register_fcm_token, submit_requirement_bid
-- 5. Guard accept_requirement_bid, align active_mode & payout channel constraints
-- 6. Enable Storage FOR UPDATE policy on project-files for clean upsert re-uploads
-- ==============================================================================

-- 1. Safely update users.active_mode and worker_profiles.preferred_payout_channel CHECK constraints
DO $$
DECLARE
    v_con_name TEXT;
BEGIN
    SELECT con.conname INTO v_con_name
    FROM pg_constraint con
    JOIN pg_class rel ON rel.oid = con.conrelid
    JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace
    WHERE nsp.nspname = 'public'
      AND rel.relname = 'users'
      AND con.contype = 'c'
      AND pg_get_constraintdef(con.oid) ILIKE '%active_mode%';
    IF v_con_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.users DROP CONSTRAINT %I', v_con_name);
    END IF;

    UPDATE public.users
    SET active_mode = CASE
        WHEN lower(active_mode) = 'client' THEN 'customer'
        WHEN lower(active_mode) = 'enterprise' THEN 'business'
        WHEN lower(active_mode) NOT IN ('customer', 'worker', 'business', 'admin', 'staff') THEN 'customer'
        ELSE lower(active_mode)
    END
    WHERE active_mode IS DISTINCT FROM lower(active_mode)
       OR lower(active_mode) NOT IN ('customer', 'worker', 'business', 'admin', 'staff');

    ALTER TABLE public.users
        ADD CONSTRAINT users_active_mode_check
        CHECK (active_mode IN ('customer', 'worker', 'business', 'admin', 'staff'));

    SELECT con.conname INTO v_con_name
    FROM pg_constraint con
    JOIN pg_class rel ON rel.oid = con.conrelid
    JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace
    WHERE nsp.nspname = 'public'
      AND rel.relname = 'worker_profiles'
      AND con.contype = 'c'
      AND pg_get_constraintdef(con.oid) ILIKE '%preferred_payout_channel%';
    IF v_con_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.worker_profiles DROP CONSTRAINT %I', v_con_name);
    END IF;
    ALTER TABLE public.worker_profiles
        ADD CONSTRAINT worker_profiles_preferred_payout_channel_check
        CHECK (
            preferred_payout_channel IS NULL
            OR preferred_payout_channel IN ('bKash', 'Nagad', 'Bank', 'BankTransfer')
        );
END $$;

-- 2. Fix complete_payment_transaction() schema parity & team splits while issuing payment_receipts
-- Never allow two simultaneous checkout rows for one booking or milestone. Fail
-- safely if historical duplicates need manual reconciliation before deployment.
DO $$
BEGIN
    IF EXISTS (
        SELECT service_request_id
        FROM public.payments
        WHERE status = 'Pending' AND service_request_id IS NOT NULL
        GROUP BY service_request_id
        HAVING COUNT(*) > 1
    ) OR EXISTS (
        SELECT project_milestone_id
        FROM public.payments
        WHERE status = 'Pending' AND project_milestone_id IS NOT NULL
        GROUP BY project_milestone_id
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Resolve duplicate pending payment rows before applying checkout uniqueness indexes.';
    END IF;
END;
$$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_one_pending_service_request
    ON public.payments (service_request_id)
    WHERE status = 'Pending' AND service_request_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_one_pending_project_milestone
    ON public.payments (project_milestone_id)
    WHERE status = 'Pending' AND project_milestone_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.complete_payment_transaction(
    p_payment_id UUID,
    p_gateway_name VARCHAR,
    p_gateway_tx_id VARCHAR,
    p_val_id VARCHAR,
    p_verified_amount DECIMAL,
    p_bank_tran_id VARCHAR DEFAULT NULL,
    p_raw_payload JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_payment public.payments%ROWTYPE;
    v_client_name VARCHAR(150);
    v_worker_profile_id UUID := NULL;
    v_worker_amount DECIMAL(10, 2);
    v_skavia_fee DECIMAL(10, 2);
    v_invoice_number VARCHAR(50);
    v_receipt_number VARCHAR(40);
    v_invoice_id UUID;
    v_tx_id UUID;
    v_earning_id UUID;
    v_first_earning_id UUID := NULL;
    v_member RECORD;
    v_pct_total DECIMAL(12, 2) := 0;
    v_fixed_total DECIMAL(12, 2) := 0;
    v_allocated_sum DECIMAL(12, 2) := 0;
    v_member_share DECIMAL(12, 2) := 0;
    v_service_request_status TEXT;
    v_service_request_payment_status TEXT;
    v_milestone_status TEXT;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_payment FROM public.payments WHERE payment_id = p_payment_id FOR UPDATE;
    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'PAYMENT_NOT_FOUND',
            'message', 'Payment record was not found.'
        );
    END IF;

    IF v_payment.status IN ('Completed', 'EscrowHeld') THEN
        SELECT invoice_id, invoice_number INTO v_invoice_id, v_invoice_number
        FROM public.invoices
        WHERE payment_id = p_payment_id
        LIMIT 1;
        SELECT receipt_number INTO v_receipt_number
        FROM public.payment_receipts
        WHERE payment_id = p_payment_id
        LIMIT 1;
        RETURN jsonb_build_object(
            'success', true,
            'already_settled', true,
            'payment_id', p_payment_id,
            'invoice_id', v_invoice_id,
            'invoice_number', v_invoice_number,
            'receipt_number', v_receipt_number
        );
    END IF;

    IF v_payment.status <> 'Pending' THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'INVALID_PAYMENT_STATE',
            'message', 'Payment cannot be completed from current status.'
        );
    END IF;

    IF v_payment.service_request_id IS NULL AND v_payment.project_milestone_id IS NULL THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'PAYMENT_TARGET_REQUIRED',
            'message', 'A service request or project milestone is required for settlement.'
        );
    END IF;

    IF v_payment.project_id IS NOT NULL AND v_payment.project_milestone_id IS NULL THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'PROJECT_MILESTONE_REQUIRED',
            'message', 'Project-wide payments cannot be settled; pay a specific milestone.'
        );
    END IF;

    -- Serialize settlement against the target itself, so separate pending payment
    -- rows cannot both create a transaction and worker earnings for one booking.
    IF v_payment.service_request_id IS NOT NULL THEN
        SELECT status, payment_status
        INTO v_service_request_status, v_service_request_payment_status
        FROM public.service_requests
        WHERE service_request_id = v_payment.service_request_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'SERVICE_REQUEST_NOT_FOUND',
                'message', 'The service request for this payment no longer exists.'
            );
        END IF;

        IF COALESCE(v_service_request_payment_status, '') IN ('EscrowHeld', 'Released', 'Paid', 'Refunded')
           OR COALESCE(v_service_request_status, '') IN ('Cancelled', 'Rejected', 'Completed') THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'SERVICE_REQUEST_NOT_PAYABLE',
                'message', 'The service request is already paid or no longer payable.'
            );
        END IF;
    END IF;

    IF v_payment.project_milestone_id IS NOT NULL THEN
        SELECT status
        INTO v_milestone_status
        FROM public.project_milestones
        WHERE milestone_id = v_payment.project_milestone_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'MILESTONE_NOT_FOUND',
                'message', 'The project milestone for this payment no longer exists.'
            );
        END IF;

        IF COALESCE(v_milestone_status, '') NOT IN ('Pending', 'AwaitingPayment') THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'MILESTONE_NOT_PAYABLE',
                'message', 'The project milestone is already paid or no longer payable.'
            );
        END IF;
    END IF;

    IF ABS(COALESCE(p_verified_amount, 0) - v_payment.total_amount) > 1.0 THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'AMOUNT_MISMATCH',
            'message', 'Verified gateway amount does not match server total.'
        );
    END IF;

    SELECT COALESCE(NULLIF(trim(full_name), ''), 'SKAVIA Customer')
    INTO v_client_name
    FROM public.users
    WHERE user_id = v_payment.client_id;
    v_client_name := COALESCE(v_client_name, 'SKAVIA Customer');

    v_skavia_fee := ROUND(v_payment.skavia_fee, 2);
    v_worker_amount := COALESCE(v_payment.worker_amount, ROUND(v_payment.total_amount - v_skavia_fee, 2));

    UPDATE public.payments
    SET status = 'Completed',
        paid_at = COALESCE(paid_at, v_now),
        gateway_name = COALESCE(NULLIF(trim(p_gateway_name), ''), gateway_name, 'sslcommerz'),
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
        WHERE service_request_id = v_payment.service_request_id
        RETURNING worker_profile_id INTO v_worker_profile_id;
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
    ) VALUES (
        p_payment_id,
        COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'),
        p_gateway_tx_id,
        p_val_id,
        COALESCE(p_bank_tran_id, p_gateway_tx_id),
        v_payment.total_amount,
        'Completed',
        COALESCE(p_raw_payload, '{}'::jsonb),
        v_now
    )
    RETURNING transaction_id INTO v_tx_id;

    v_invoice_number := 'INV-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_payment_id::text, '-', ''), 1, 8));
    v_receipt_number := 'RCP-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_payment_id::text, '-', ''), 1, 8));

    INSERT INTO public.invoices (
        payment_id, invoice_number, client_name, worker_amount, skavia_fee, total_amount, issued_at
    ) VALUES (
        p_payment_id, v_invoice_number, v_client_name, v_worker_amount, v_skavia_fee, v_payment.total_amount, v_now
    )
    ON CONFLICT (payment_id) DO UPDATE SET client_name = EXCLUDED.client_name
    RETURNING invoice_id, invoice_number INTO v_invoice_id, v_invoice_number;

    INSERT INTO public.payment_receipts (
        payment_id, invoice_id, receipt_number, client_id,
        service_request_id, project_id, milestone_id,
        amount_bdt, currency, payment_method, gateway_tx_id,
        paid_at, status, created_at
    ) VALUES (
        p_payment_id, v_invoice_id, v_receipt_number, v_payment.client_id,
        v_payment.service_request_id, v_payment.project_id, v_payment.project_milestone_id,
        v_payment.total_amount, 'BDT',
        COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'),
        COALESCE(p_gateway_tx_id, p_val_id, 'sslcommerz'),
        v_now, 'Paid', v_now
    )
    ON CONFLICT (payment_id) DO NOTHING;

    SELECT receipt_number INTO v_receipt_number
    FROM public.payment_receipts
    WHERE payment_id = p_payment_id
    LIMIT 1;

    IF v_worker_profile_id IS NOT NULL THEN
        INSERT INTO public.worker_earnings (
            worker_profile_id, payment_id, amount, status, allocation_percent, created_at
        ) VALUES (
            v_worker_profile_id, p_payment_id, v_worker_amount, 'Pending', 100.00, v_now
        )
        ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
        RETURNING earning_id INTO v_earning_id;
    ELSIF v_payment.project_id IS NOT NULL THEN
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
                        worker_profile_id, payment_id, project_milestone_id, amount, status, allocation_percent, created_at
                    ) VALUES (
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

                    IF v_first_earning_id IS NULL THEN v_first_earning_id := v_earning_id; END IF;
                    v_allocated_sum := v_allocated_sum + v_member_share;
                END IF;
            END LOOP;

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
        'receipt_number', v_receipt_number,
        'transaction_id', v_tx_id,
        'earning_id', v_earning_id,
        'amount', v_payment.total_amount,
        'status', 'Completed',
        'paid_at', v_now
    );
END;
$$;

-- 3. Harden privileged-field triggers to BEFORE INSERT OR UPDATE (blocking client escalation on INSERT too)
CREATE OR REPLACE FUNCTION public.protect_users_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF NEW.active_mode IN ('admin', 'staff')
           AND (TG_OP = 'INSERT' OR NEW.active_mode IS DISTINCT FROM OLD.active_mode) THEN
            RAISE EXCEPTION 'Direct client assignment of internal active_mode is prohibited.' USING ERRCODE = '42501';
        END IF;

        IF TG_OP = 'INSERT' THEN
            NEW.status := 'Active';
            NEW.account_status := 'active';
            IF COALESCE(NEW.verification_status, '') NOT IN ('unverified', 'pending') THEN
                NEW.verification_status := 'unverified';
            END IF;
        ELSE
            IF NEW.status IS DISTINCT FROM OLD.status
               OR NEW.account_status IS DISTINCT FROM OLD.account_status THEN
                RAISE EXCEPTION 'Direct client modification of account status is prohibited.' USING ERRCODE = '42501';
            END IF;
            IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
               AND COALESCE(NEW.verification_status, '') NOT IN ('unverified', 'pending') THEN
                RAISE EXCEPTION 'Direct client modification of verification_status to "%" is prohibited.', NEW.verification_status USING ERRCODE = '42501';
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_users_privileged_fields ON public.users;
CREATE TRIGGER trg_protect_users_privileged_fields
    BEFORE INSERT OR UPDATE ON public.users
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_users_privileged_fields();

CREATE OR REPLACE FUNCTION public.protect_worker_profiles_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF TG_OP = 'INSERT' THEN
            NEW.rating_average := 0.00;
            NEW.total_reviews := 0;
            NEW.completed_jobs := 0;
            IF COALESCE(NEW.verification_status, '') NOT IN ('Unverified', 'Pending') THEN
                NEW.verification_status := 'Unverified';
            END IF;
        ELSE
            IF NEW.rating_average IS DISTINCT FROM OLD.rating_average
               OR NEW.total_reviews IS DISTINCT FROM OLD.total_reviews
               OR NEW.completed_jobs IS DISTINCT FROM OLD.completed_jobs THEN
                RAISE EXCEPTION 'Direct client modification of reputation/job counters is prohibited.' USING ERRCODE = '42501';
            END IF;
            IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
               AND COALESCE(NEW.verification_status, '') NOT IN ('Unverified', 'Pending') THEN
                RAISE EXCEPTION 'Direct client modification of worker verification_status to "%" is prohibited.', NEW.verification_status USING ERRCODE = '42501';
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_worker_profiles_privileged_fields ON public.worker_profiles;
CREATE TRIGGER trg_protect_worker_profiles_privileged_fields
    BEFORE INSERT OR UPDATE ON public.worker_profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_worker_profiles_privileged_fields();

CREATE OR REPLACE FUNCTION public.fn_protect_service_request_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF TG_OP = 'INSERT' THEN
            IF COALESCE(NEW.status, 'Requested') NOT IN ('Requested', 'AwaitingPayment')
               OR COALESCE(NEW.payment_status, 'Unpaid') NOT IN ('Unpaid', 'Pending')
               OR COALESCE(NEW.escrow_status, 'None') <> 'None'
               OR NEW.otp_hash IS NOT NULL
               OR NEW.otp_verified_at IS NOT NULL
               OR NEW.completed_at IS NOT NULL THEN
                RAISE EXCEPTION 'Direct client insertion of privileged service_request state is prohibited.' USING ERRCODE = '42501';
            END IF;
        ELSE
            IF (
                OLD.client_id IS DISTINCT FROM NEW.client_id
                OR OLD.worker_profile_id IS DISTINCT FROM NEW.worker_profile_id
                OR OLD.status IS DISTINCT FROM NEW.status
                OR OLD.payment_status IS DISTINCT FROM NEW.payment_status
                OR OLD.escrow_status IS DISTINCT FROM NEW.escrow_status
                OR OLD.agreed_price IS DISTINCT FROM NEW.agreed_price
                OR OLD.otp_hash IS DISTINCT FROM NEW.otp_hash
                OR OLD.otp_verified_at IS DISTINCT FROM NEW.otp_verified_at
                OR OLD.completed_at IS DISTINCT FROM NEW.completed_at
            ) THEN
                RAISE EXCEPTION 'Privileged service_request lifecycle or financial fields cannot be modified directly by client.'
                    USING ERRCODE = '42501';
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_service_request_privileged_fields ON public.service_requests;
CREATE TRIGGER trg_protect_service_request_privileged_fields
    BEFORE INSERT OR UPDATE ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_protect_service_request_privileged_fields();

-- 4. Tighten client milestone creation status + trigger REVOKE & clean role bypass checks
DROP POLICY IF EXISTS "Project Milestones Client Insert" ON public.project_milestones;
CREATE POLICY "Project Milestones Client Insert" ON public.project_milestones
    FOR INSERT TO authenticated
    WITH CHECK (
        status = 'Pending'
        AND EXISTS (
            SELECT 1 FROM public.projects p
            WHERE p.project_id = project_milestones.project_id
              AND p.client_id = (SELECT public.skavia_uid())
        )
    );

CREATE OR REPLACE FUNCTION public.fn_protect_conversation_immutable_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user NOT IN ('anon', 'authenticated') OR public.is_skavia_admin() THEN
        RETURN NEW;
    END IF;

    IF NEW.participant_one IS DISTINCT FROM OLD.participant_one
       OR NEW.participant_two IS DISTINCT FROM OLD.participant_two
       OR NEW.service_request_id IS DISTINCT FROM OLD.service_request_id
       OR NEW.project_id IS DISTINCT FROM OLD.project_id THEN
        RAISE EXCEPTION 'Conversation participants and booking/project scope are immutable.';
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_protect_conversation_immutable_fields() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fn_protect_user_session_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user NOT IN ('anon', 'authenticated') THEN
        RETURN NEW;
    END IF;

    IF OLD.app_scope = 'admin_web' OR NEW.app_scope = 'admin_web' THEN
        RAISE EXCEPTION 'Administrative sessions can only be managed by backend services.';
    END IF;

    IF NEW.step_up_expires_at IS DISTINCT FROM OLD.step_up_expires_at
       OR NEW.revoked_at IS DISTINCT FROM OLD.revoked_at
       OR NEW.revoked_by IS DISTINCT FROM OLD.revoked_by
       OR NEW.is_revoked IS DISTINCT FROM OLD.is_revoked
       OR NEW.expires_at IS DISTINCT FROM OLD.expires_at
       OR NEW.permission_version_snapshot IS DISTINCT FROM OLD.permission_version_snapshot
       OR NEW.user_id IS DISTINCT FROM OLD.user_id THEN
        RAISE EXCEPTION 'Privileged session columns cannot be modified directly by client.';
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_protect_user_session_privileged_fields() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fn_protect_organization_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user NOT IN ('anon', 'authenticated') OR public.is_skavia_admin() THEN
        RETURN NEW;
    END IF;

    IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
       OR NEW.is_active IS DISTINCT FROM OLD.is_active
       OR NEW.owner_user_id IS DISTINCT FROM OLD.owner_user_id THEN
        RAISE EXCEPTION 'Organization verification status and ownership are restricted to SKAVIA administrators.';
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_protect_organization_privileged_fields() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fn_protect_support_ticket_requester_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user NOT IN ('anon', 'authenticated') OR public.is_skavia_admin() THEN
        RETURN NEW;
    END IF;

    IF OLD.status NOT IN ('RESOLVED', 'CLOSED') OR NEW.status <> 'OPEN' THEN
        RAISE EXCEPTION 'Requesters may only reopen resolved or closed tickets.';
    END IF;

    IF NEW.assigned_to IS DISTINCT FROM OLD.assigned_to
       OR NEW.priority IS DISTINCT FROM OLD.priority
       OR NEW.escalated_to_admin IS DISTINCT FROM OLD.escalated_to_admin
       OR NEW.requester_id IS DISTINCT FROM OLD.requester_id
       OR NEW.ticket_number IS DISTINCT FROM OLD.ticket_number THEN
        RAISE EXCEPTION 'Protected support ticket fields cannot be altered directly.';
    END IF;

    NEW.reopened_count := OLD.reopened_count + 1;
    NEW.resolved_at := NULL;
    NEW.closed_at := NULL;
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_protect_support_ticket_requester_update() FROM PUBLIC, anon, authenticated;

-- 5. Safe Client RPCs for Sessions, FCM Tokens, and Requirement Bidding
CREATE OR REPLACE FUNCTION public.revoke_own_session(p_session_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_updated UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' OR p_session_id IS NULL THEN
        RETURN FALSE;
    END IF;

    UPDATE public.user_sessions
    SET is_revoked = TRUE,
        revoked_at = NOW(),
        revoked_by = v_uid
    WHERE session_id = p_session_id
      AND user_id = v_uid
      AND app_scope = 'mobile_app'
      AND is_revoked = FALSE
    RETURNING session_id INTO v_updated;

    RETURN v_updated IS NOT NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.revoke_own_session(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.revoke_own_session(UUID) TO authenticated;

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
        user_id, device_token, platform, is_active, last_seen_at, updated_at
    ) VALUES (
        v_uid, v_clean_token, v_clean_platform, TRUE, NOW(), NOW()
    )
    ON CONFLICT (device_token) DO UPDATE
    SET user_id = v_uid,
        platform = EXCLUDED.platform,
        is_active = TRUE,
        last_seen_at = NOW(),
        updated_at = NOW();

    RETURN TRUE;
END;
$$;

REVOKE ALL ON FUNCTION public.register_fcm_token(TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_fcm_token(TEXT, TEXT) TO authenticated;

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
        proposal_note, status, created_at, updated_at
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
        proposal_note = EXCLUDED.proposal_note,
        status = 'Submitted',
        updated_at = NOW()
    WHERE public.post_bids.status IN ('Submitted', 'Withdrawn')
    RETURNING bid_id INTO v_bid_id;

    IF v_bid_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Existing accepted/declined proposal cannot be overwritten.');
    END IF;

    INSERT INTO public.notifications (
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

-- 6. Guard accept_requirement_bid against non-Submitted bids or closed requirements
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
        status, scheduled_at, agreed_price, service_notes
    )
    VALUES (
        v_bid.requirement_id, v_uid, v_bid.worker_profile_id, v_bid.branch_id,
        'Requested', NOW() + INTERVAL '2 hours', v_bid.proposed_price,
        format('Accepted Bid for %s (%s)', v_bid.title, v_bid.estimated_arrival)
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

-- 7. Enable Storage FOR UPDATE on project-files so upsert: true object re-uploads succeed cleanly
DROP POLICY IF EXISTS "Project Files Authorized Update" ON storage.objects;
CREATE POLICY "Project Files Authorized Update" ON storage.objects
    FOR UPDATE TO authenticated
    USING (
        bucket_id = 'project-files'
        AND (
            (storage.foldername(name))[1] = (SELECT public.skavia_uid())
            OR EXISTS (
                SELECT 1 FROM public.projects p
                LEFT JOIN public.teams t ON t.project_id = p.project_id
                LEFT JOIN public.team_members tm ON tm.team_id = t.team_id
                LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
                WHERE p.project_id::text = (storage.foldername(name))[1]
                  AND (p.client_id = (SELECT public.skavia_uid()) OR wp.user_id = (SELECT public.skavia_uid()))
            )
        )
    )
    WITH CHECK (
        bucket_id = 'project-files'
        AND (
            (storage.foldername(name))[1] = (SELECT public.skavia_uid())
            OR EXISTS (
                SELECT 1 FROM public.projects p
                LEFT JOIN public.teams t ON t.project_id = p.project_id
                LEFT JOIN public.team_members tm ON tm.team_id = t.team_id
                LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
                WHERE p.project_id::text = (storage.foldername(name))[1]
                  AND (p.client_id = (SELECT public.skavia_uid()) OR wp.user_id = (SELECT public.skavia_uid()))
            )
        )
    );

-- 8. Firebase-authenticated server bridge for the atomic booking OTP RPC.
-- The Next.js API verifies the Firebase token, then calls this service-role-only
-- wrapper with that verified UID. Completion side effects remain in one RPC transaction.
CREATE OR REPLACE FUNCTION public.verify_job_otp_for_worker(
    p_worker_user_id TEXT,
    p_service_request_id UUID,
    p_otp TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_previous_sub TEXT;
    v_result JSONB;
    v_verified_at TIMESTAMPTZ;
BEGIN
    IF NULLIF(trim(p_worker_user_id), '') IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authenticated worker identity is required.');
    END IF;

    v_previous_sub := current_setting('request.jwt.claim.sub', true);
    PERFORM set_config('request.jwt.claim.sub', trim(p_worker_user_id), true);
    v_result := public.verify_job_otp_and_release_escrow(p_service_request_id, p_otp);

    IF v_result ->> 'success' = 'true' THEN
        SELECT verified_at INTO v_verified_at
        FROM public.service_request_otps
        WHERE service_request_id = p_service_request_id;
        v_result := v_result || jsonb_build_object('verified_at', v_verified_at);
    END IF;

    PERFORM set_config('request.jwt.claim.sub', COALESCE(v_previous_sub, ''), true);
    RETURN v_result;
EXCEPTION WHEN OTHERS THEN
    PERFORM set_config('request.jwt.claim.sub', COALESCE(v_previous_sub, ''), true);
    RAISE;
END;
$$;

REVOKE ALL ON FUNCTION public.verify_job_otp_for_worker(TEXT, UUID, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.verify_job_otp_for_worker(TEXT, UUID, TEXT) TO service_role;

-- A booking can only become Completed after an accepted/in-progress job's OTP
-- has been atomically marked verified. This protects Flutter and web paths alike.
CREATE OR REPLACE FUNCTION public.fn_require_verified_job_otp_for_completion()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.status = 'Completed' AND OLD.status IS DISTINCT FROM 'Completed' THEN
        IF OLD.status NOT IN ('Accepted', 'In Progress') THEN
            RAISE EXCEPTION 'Booking completion is only allowed from Accepted or In Progress status.'
                USING ERRCODE = '23514';
        END IF;

        IF NOT EXISTS (
            SELECT 1
            FROM public.service_request_otps o
            WHERE o.service_request_id = OLD.service_request_id
              AND o.verified_at IS NOT NULL
        ) THEN
            RAISE EXCEPTION 'Booking completion requires a verified job OTP.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_require_verified_job_otp_for_completion ON public.service_requests;
CREATE TRIGGER trg_require_verified_job_otp_for_completion
    BEFORE UPDATE OF status ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_require_verified_job_otp_for_completion();

-- Preserve the Business Client / Organization subtype selected in Flutter while
-- keeping user, role, and profile creation inside the trusted onboarding RPC.
CREATE OR REPLACE FUNCTION public.complete_user_onboarding_for_app(
    p_role_mode VARCHAR,
    p_full_name TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_mode TEXT := lower(trim(COALESCE(p_role_mode, 'customer')));
    v_customer_type TEXT;
    v_result JSONB;
    v_rows INTEGER;
BEGIN
    v_result := public.complete_user_onboarding(p_role_mode, p_full_name, p_phone);
    IF COALESCE(v_result ->> 'success', 'false') <> 'true' THEN
        RETURN v_result;
    END IF;

    IF v_mode IN ('business', 'enterprise', 'organization') THEN
        v_customer_type := CASE WHEN v_mode = 'organization' THEN 'Organization' ELSE 'Business Client' END;
        UPDATE public.customer_profiles
        SET customer_type = v_customer_type
        WHERE user_id = v_uid;
        GET DIAGNOSTICS v_rows = ROW_COUNT;

        IF v_rows <> 1 THEN
            RAISE EXCEPTION 'Business profile was not created during onboarding.'
                USING ERRCODE = '23514';
        END IF;

        RETURN v_result || jsonb_build_object('customer_type', v_customer_type);
    END IF;

    RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.complete_user_onboarding_for_app(VARCHAR, TEXT, TEXT)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_user_onboarding_for_app(VARCHAR, TEXT, TEXT)
    TO authenticated;
