-- SKAVIA Migration 19: Critical Security Hotfixes, Centralized Email Logs, Payment Receipts & Credit Notes, and 6-Stage Support Ticketing

-- 1. Define missing public.is_skavia_admin() referenced in Migration 18 conversation trigger
CREATE OR REPLACE FUNCTION public.is_skavia_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.user_roles ur
        JOIN public.roles r ON r.role_id = ur.role_id
        JOIN public.users u ON u.user_id = ur.user_id
        WHERE ur.user_id = public.skavia_uid()
          AND r.role_name IN ('Super Admin', 'Company Admin', 'Branch Manager')
          AND u.status = 'Active'
          AND COALESCE(u.account_status, 'active') = 'active'
    );
$$;

REVOKE ALL ON FUNCTION public.is_skavia_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_skavia_admin() TO authenticated, service_role;

-- 2. Lock down user_sessions RLS so authenticated users cannot mutate admin_web sessions or security timestamps
DROP POLICY IF EXISTS "User Sessions Owner Access" ON public.user_sessions;
CREATE POLICY "User Sessions Mobile Owner Access" ON public.user_sessions
    FOR ALL TO authenticated
    USING (
        user_id = (SELECT public.skavia_uid())
        AND app_scope = 'mobile_app'
    )
    WITH CHECK (
        user_id = (SELECT public.skavia_uid())
        AND app_scope = 'mobile_app'
    );

CREATE OR REPLACE FUNCTION public.fn_protect_user_session_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_setting('role', true) = 'service_role' THEN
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

DROP TRIGGER IF EXISTS trg_protect_user_session_privileged_fields ON public.user_sessions;
CREATE TRIGGER trg_protect_user_session_privileged_fields
    BEFORE UPDATE ON public.user_sessions
    FOR EACH ROW EXECUTE FUNCTION public.fn_protect_user_session_privileged_fields();

-- 3. Lock privileged fields on organization_profiles
CREATE OR REPLACE FUNCTION public.fn_protect_organization_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_setting('role', true) = 'service_role' OR public.is_skavia_admin() THEN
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

DROP TRIGGER IF EXISTS trg_protect_organization_privileged_fields ON public.organization_profiles;
CREATE TRIGGER trg_protect_organization_privileged_fields
    BEFORE UPDATE ON public.organization_profiles
    FOR EACH ROW EXECUTE FUNCTION public.fn_protect_organization_privileged_fields();

-- 4. Lock audit_logs to service_role and add optional branch_id scoping column
ALTER TABLE public.audit_logs
    ADD COLUMN IF NOT EXISTS branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL;

DROP POLICY IF EXISTS "Audit Logs Access" ON public.audit_logs;
CREATE INDEX IF NOT EXISTS idx_audit_logs_branch_id ON public.audit_logs(branch_id, created_at DESC);

-- 5. Centralized Transactional Email Delivery Logs (Brevo + Resend + SMTP)
CREATE TABLE IF NOT EXISTS public.email_delivery_logs (
    delivery_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key TEXT UNIQUE,
    provider VARCHAR(30) NOT NULL CHECK (provider IN ('brevo', 'resend', 'smtp', 'none')),
    provider_message_id VARCHAR(180),
    template_key VARCHAR(80) NOT NULL,
    recipient_email VARCHAR(180) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'Pending' CHECK (
        status IN ('Pending', 'Sent', 'Delivered', 'Failed', 'NotConfigured', 'Bounced', 'Blocked')
    ),
    error_summary TEXT,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.email_delivery_logs ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_email_delivery_logs_recipient ON public.email_delivery_logs(lower(recipient_email), created_at DESC);
CREATE INDEX IF NOT EXISTS idx_email_delivery_logs_provider_msg ON public.email_delivery_logs(provider_message_id) WHERE provider_message_id IS NOT NULL;

-- 6. Genuine Payment Receipts & Refund Credit Notes (distinct from Invoices)
CREATE TABLE IF NOT EXISTS public.payment_receipts (
    receipt_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id UUID NOT NULL UNIQUE REFERENCES public.payments(payment_id) ON DELETE RESTRICT,
    invoice_id UUID REFERENCES public.invoices(invoice_id) ON DELETE SET NULL,
    receipt_number VARCHAR(40) NOT NULL UNIQUE,
    client_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    service_request_id UUID REFERENCES public.service_requests(service_request_id) ON DELETE SET NULL,
    project_id UUID REFERENCES public.projects(project_id) ON DELETE SET NULL,
    milestone_id UUID REFERENCES public.project_milestones(milestone_id) ON DELETE SET NULL,
    amount_bdt DECIMAL(12, 2) NOT NULL CHECK (amount_bdt > 0),
    currency VARCHAR(10) NOT NULL DEFAULT 'BDT',
    payment_method VARCHAR(80) NOT NULL,
    gateway_tx_id VARCHAR(150) NOT NULL,
    paid_at TIMESTAMPTZ NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'Paid' CHECK (status IN ('Paid', 'PartiallyRefunded', 'Refunded')),
    email_delivery_status VARCHAR(30) DEFAULT 'Pending',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.payment_receipts ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_payment_receipts_client_id ON public.payment_receipts(client_id, paid_at DESC);

DROP POLICY IF EXISTS "Payment Receipts Client Read" ON public.payment_receipts;
CREATE POLICY "Payment Receipts Client Read" ON public.payment_receipts
    FOR SELECT TO authenticated
    USING (client_id = (SELECT public.skavia_uid()));

CREATE TABLE IF NOT EXISTS public.credit_notes (
    credit_note_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    refund_request_id UUID NOT NULL UNIQUE REFERENCES public.refund_requests(refund_id) ON DELETE RESTRICT,
    payment_id UUID NOT NULL REFERENCES public.payments(payment_id) ON DELETE RESTRICT,
    credit_note_number VARCHAR(40) NOT NULL UNIQUE,
    client_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    refund_amount DECIMAL(12, 2) NOT NULL CHECK (refund_amount > 0),
    currency VARCHAR(10) NOT NULL DEFAULT 'BDT',
    gateway_refund_id VARCHAR(150),
    reason TEXT,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.credit_notes ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_credit_notes_client_id ON public.credit_notes(client_id, issued_at DESC);

DROP POLICY IF EXISTS "Credit Notes Client Read" ON public.credit_notes;
CREATE POLICY "Credit Notes Client Read" ON public.credit_notes
    FOR SELECT TO authenticated
    USING (client_id = (SELECT public.skavia_uid()));

-- Update complete_payment_transaction to automatically create a distinct payment_receipts row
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
    v_invoice_number VARCHAR(40);
    v_receipt_number VARCHAR(40);
    v_invoice_id UUID;
    v_now TIMESTAMPTZ := NOW();
    v_worker_profile_id UUID;
    v_team_id UUID;
    v_member RECORD;
    v_total_shares DECIMAL(12, 2) := 0;
    v_allocated DECIMAL(12, 2) := 0;
    v_member_share DECIMAL(12, 2);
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

    IF v_payment.status IN ('Completed', 'EscrowHeld') THEN
        SELECT invoice_number INTO v_invoice_number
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
            'invoice_number', v_invoice_number,
            'receipt_number', v_receipt_number
        );
    END IF;

    IF v_payment.status <> 'Pending' THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'INVALID_PAYMENT_STATE',
            'message', 'Payment cannot be completed from current status: ' || v_payment.status
        );
    END IF;

    IF ABS(COALESCE(p_verified_amount, 0) - v_payment.total_amount) > 1.0 THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'AMOUNT_MISMATCH',
            'message', 'Verified gateway amount does not match SKAVIA server total.'
        );
    END IF;

    UPDATE public.payments
    SET status = 'Completed',
        val_id = p_val_id,
        bank_tran_id = COALESCE(p_bank_tran_id, bank_tran_id),
        paid_at = COALESCE(paid_at, v_now)
    WHERE payment_id = p_payment_id;

    INSERT INTO public.transactions (
        payment_id, gateway_name, gateway_tx_id, amount, currency, status, raw_payload, created_at
    )
    VALUES (
        p_payment_id, COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'),
        p_gateway_tx_id, p_verified_amount, COALESCE(v_payment.currency, 'BDT'),
        'Success', COALESCE(p_raw_payload, '{}'::jsonb), v_now
    );

    SELECT full_name INTO v_client_name
    FROM public.users
    WHERE user_id = v_payment.client_id;

    v_invoice_number := 'INV-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_payment_id::text, '-', ''), 1, 8));
    v_receipt_number := 'RCP-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_payment_id::text, '-', ''), 1, 8));

    INSERT INTO public.invoices (
        payment_id, invoice_number, client_name, worker_amount, skavia_fee, total_amount, issued_at
    )
    VALUES (
        p_payment_id, v_invoice_number, COALESCE(NULLIF(trim(v_client_name), ''), 'SKAVIA Customer'),
        v_payment.worker_amount, v_payment.skavia_fee, v_payment.total_amount, v_now
    )
    ON CONFLICT (payment_id) DO UPDATE
    SET invoice_number = public.invoices.invoice_number
    RETURNING invoice_id INTO v_invoice_id;

    INSERT INTO public.payment_receipts (
        payment_id, invoice_id, receipt_number, client_id, service_request_id, project_id, milestone_id,
        amount_bdt, currency, payment_method, gateway_tx_id, paid_at, status, created_at
    )
    VALUES (
        p_payment_id, v_invoice_id, v_receipt_number, v_payment.client_id, v_payment.service_request_id,
        v_payment.project_id, v_payment.milestone_id, p_verified_amount, COALESCE(v_payment.currency, 'BDT'),
        COALESCE(NULLIF(trim(p_gateway_name), ''), 'sslcommerz'), p_gateway_tx_id, v_now, 'Paid', v_now
    )
    ON CONFLICT (payment_id) DO NOTHING;

    IF v_payment.service_request_id IS NOT NULL THEN
        UPDATE public.service_requests
        SET payment_status = 'EscrowHeld',
            escrow_status = 'Held',
            updated_at = v_now
        WHERE service_request_id = v_payment.service_request_id
        RETURNING worker_profile_id INTO v_worker_profile_id;

        IF v_worker_profile_id IS NOT NULL THEN
            INSERT INTO public.worker_earnings (
                worker_profile_id, payment_id, service_request_id, project_id, amount, status
            )
            VALUES (
                v_worker_profile_id, p_payment_id, v_payment.service_request_id, NULL, v_payment.worker_amount, 'Pending'
            )
            ON CONFLICT (payment_id, worker_profile_id) DO NOTHING;
        END IF;
    ELSIF v_payment.milestone_id IS NOT NULL THEN
        UPDATE public.project_milestones
        SET status = 'EscrowHeld',
            updated_at = v_now
        WHERE milestone_id = v_payment.milestone_id;

        SELECT t.team_id INTO v_team_id
        FROM public.teams t
        WHERE t.project_id = v_payment.project_id
        LIMIT 1;

        IF v_team_id IS NOT NULL THEN
            SELECT COALESCE(SUM(COALESCE(NULLIF(allocation_percent, 0), 100.0 / GREATEST((SELECT COUNT(*) FROM public.team_members tm2 WHERE tm2.team_id = v_team_id AND tm2.status = 'Active'), 1))), 0)
            INTO v_total_shares
            FROM public.team_members tm
            WHERE tm.team_id = v_team_id AND tm.status = 'Active';

            FOR v_member IN
                SELECT tm.worker_profile_id,
                       ROW_NUMBER() OVER (ORDER BY tm.is_team_leader DESC, tm.joined_at ASC) AS rn,
                       COUNT(*) OVER () AS cnt,
                       COALESCE(NULLIF(tm.allocation_percent, 0), 0) AS alloc_pct
                FROM public.team_members tm
                WHERE tm.team_id = v_team_id AND tm.status = 'Active'
            LOOP
                IF v_member.rn = v_member.cnt THEN
                    v_member_share := GREATEST(v_payment.worker_amount - v_allocated, 0);
                ELSE
                    v_member_share := ROUND(
                        v_payment.worker_amount * (
                            CASE WHEN v_total_shares > 0 AND v_member.alloc_pct > 0
                                 THEN v_member.alloc_pct / v_total_shares
                                 ELSE 1.0 / GREATEST(v_member.cnt, 1)
                            END
                        ),
                        2
                    );
                    v_allocated := v_allocated + v_member_share;
                END IF;

                IF v_member_share > 0 THEN
                    INSERT INTO public.worker_earnings (
                        worker_profile_id, payment_id, service_request_id, project_id, amount, status
                    )
                    VALUES (
                        v_member.worker_profile_id, p_payment_id, NULL, v_payment.project_id, v_member_share, 'Pending'
                    )
                    ON CONFLICT (payment_id, worker_profile_id) DO NOTHING;
                END IF;
            END LOOP;
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'already_settled', false,
        'payment_id', p_payment_id,
        'invoice_number', v_invoice_number,
        'receipt_number', v_receipt_number,
        'amount', p_verified_amount
    );
END;
$$;

REVOKE ALL ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) TO service_role;

-- 7. Support Ticketing System (Customer + Worker + Staff + Admin 6-Stage Lifecycle)
CREATE SEQUENCE IF NOT EXISTS public.skavia_ticket_seq START 1001;

CREATE TABLE IF NOT EXISTS public.support_tickets (
    ticket_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_number VARCHAR(32) NOT NULL UNIQUE DEFAULT ('SKV-TKT-' || LPAD(nextval('public.skavia_ticket_seq')::text, 6, '0')),
    requester_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    requester_role VARCHAR(30) NOT NULL CHECK (requester_role IN ('customer', 'worker', 'business', 'team_leader', 'staff', 'admin')),
    category VARCHAR(80) NOT NULL,
    priority VARCHAR(20) NOT NULL DEFAULT 'Medium' CHECK (priority IN ('Low', 'Medium', 'High', 'Urgent')),
    subject VARCHAR(180) NOT NULL,
    description TEXT NOT NULL,
    attachment_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    status VARCHAR(30) NOT NULL DEFAULT 'OPEN' CHECK (
        status IN ('OPEN', 'ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_USER', 'RESOLVED', 'CLOSED')
    ),
    assigned_to TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    service_request_id UUID REFERENCES public.service_requests(service_request_id) ON DELETE SET NULL,
    project_id UUID REFERENCES public.projects(project_id) ON DELETE SET NULL,
    escalated_to_admin BOOLEAN NOT NULL DEFAULT FALSE,
    first_response_at TIMESTAMPTZ,
    resolved_at TIMESTAMPTZ,
    closed_at TIMESTAMPTZ,
    reopened_count INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_support_tickets_requester ON public.support_tickets(requester_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_support_tickets_status ON public.support_tickets(status, priority, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_support_tickets_assigned ON public.support_tickets(assigned_to) WHERE assigned_to IS NOT NULL;

DROP POLICY IF EXISTS "Support Tickets Requester Read" ON public.support_tickets;
CREATE POLICY "Support Tickets Requester Read" ON public.support_tickets
    FOR SELECT TO authenticated
    USING (requester_id = (SELECT public.skavia_uid()));

DROP POLICY IF EXISTS "Support Tickets Requester Insert" ON public.support_tickets;
CREATE POLICY "Support Tickets Requester Insert" ON public.support_tickets
    FOR INSERT TO authenticated
    WITH CHECK (
        requester_id = (SELECT public.skavia_uid())
        AND status = 'OPEN'
        AND assigned_to IS NULL
        AND escalated_to_admin = FALSE
    );

DROP POLICY IF EXISTS "Support Tickets Requester Reopen" ON public.support_tickets;
CREATE POLICY "Support Tickets Requester Reopen" ON public.support_tickets
    FOR UPDATE TO authenticated
    USING (
        requester_id = (SELECT public.skavia_uid())
        AND status IN ('RESOLVED', 'CLOSED')
    )
    WITH CHECK (
        requester_id = (SELECT public.skavia_uid())
        AND status = 'OPEN'
    );

CREATE OR REPLACE FUNCTION public.fn_protect_support_ticket_requester_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_setting('role', true) = 'service_role' OR public.is_skavia_admin() THEN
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

DROP TRIGGER IF EXISTS trg_protect_support_ticket_requester_update ON public.support_tickets;
CREATE TRIGGER trg_protect_support_ticket_requester_update
    BEFORE UPDATE ON public.support_tickets
    FOR EACH ROW EXECUTE FUNCTION public.fn_protect_support_ticket_requester_update();

CREATE TABLE IF NOT EXISTS public.ticket_messages (
    message_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL REFERENCES public.support_tickets(ticket_id) ON DELETE CASCADE,
    sender_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    sender_role VARCHAR(30) NOT NULL,
    is_internal_note BOOLEAN NOT NULL DEFAULT FALSE,
    body TEXT NOT NULL,
    attachment_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.ticket_messages ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_ticket_messages_ticket_id ON public.ticket_messages(ticket_id, created_at ASC);

DROP POLICY IF EXISTS "Ticket Messages Requester Read" ON public.ticket_messages;
CREATE POLICY "Ticket Messages Requester Read" ON public.ticket_messages
    FOR SELECT TO authenticated
    USING (
        is_internal_note = FALSE
        AND EXISTS (
            SELECT 1 FROM public.support_tickets st
            WHERE st.ticket_id = ticket_messages.ticket_id
              AND st.requester_id = (SELECT public.skavia_uid())
        )
    );

DROP POLICY IF EXISTS "Ticket Messages Requester Insert" ON public.ticket_messages;
CREATE POLICY "Ticket Messages Requester Insert" ON public.ticket_messages
    FOR INSERT TO authenticated
    WITH CHECK (
        sender_id = (SELECT public.skavia_uid())
        AND is_internal_note = FALSE
        AND EXISTS (
            SELECT 1 FROM public.support_tickets st
            WHERE st.ticket_id = ticket_messages.ticket_id
              AND st.requester_id = (SELECT public.skavia_uid())
        )
    );
