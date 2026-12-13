-- =============================================================================
-- SKAVIA MIGRATION 20261213000001:
-- ULTIMATE FINANCIAL ECOSYSTEM, DOUBLE-ENTRY GENERAL LEDGER,
-- TAX & POLICY CONFIG, EXPENSE LIFECYCLE, GENERALIZED FINANCIAL DOCUMENTS,
-- RECONCILIATION LINE ITEMS & CONTROLLED SUPER ADMIN BOOTSTRAP
-- =============================================================================
-- Additive and forward-only. Preserves all existing historical rows,
-- roles, branches, categories, services, and active Primary Super Admin.
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. CONTROLLED INITIAL SUPER ADMIN BOOTSTRAP LOCK
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.system_bootstrap_state (
    bootstrap_key VARCHAR(40) PRIMARY KEY DEFAULT 'primary_super_admin',
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    bootstrapped_user_id TEXT REFERENCES public.users(user_id) ON DELETE RESTRICT,
    bootstrapped_email VARCHAR(200),
    setup_token_hash TEXT,
    token_expires_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.system_bootstrap_state ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.system_bootstrap_state FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.system_bootstrap_state TO service_role;

INSERT INTO public.system_bootstrap_state (
    bootstrap_key, is_completed, bootstrapped_user_id, bootstrapped_email, completed_at
)
SELECT
    'primary_super_admin', TRUE, ap.user_id, u.email, COALESCE(ap.created_at, NOW())
FROM public.admin_profiles ap
JOIN public.users u ON u.user_id = ap.user_id
WHERE ap.is_primary_super_admin = TRUE
ORDER BY ap.created_at ASC
LIMIT 1
ON CONFLICT (bootstrap_key) DO NOTHING;

INSERT INTO public.system_bootstrap_state (bootstrap_key, is_completed)
VALUES ('primary_super_admin', FALSE)
ON CONFLICT (bootstrap_key) DO NOTHING;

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

    INSERT INTO public.audit_logs (actor_user_id, action, entity_type, entity_id, details, created_at)
    VALUES (p_user_id, 'system.super_admin.bootstrapped', 'system_bootstrap_state', 'primary_super_admin',
            jsonb_build_object('email', lower(trim(p_email)), 'completed_at', v_now), v_now);

    RETURN jsonb_build_object('success', true, 'user_id', p_user_id, 'email', lower(trim(p_email)), 'completed_at', v_now);
END;
$$;

REVOKE ALL ON FUNCTION public.bootstrap_primary_super_admin_atomic(TEXT, TEXT, TEXT, VARCHAR) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.bootstrap_primary_super_admin_atomic(TEXT, TEXT, TEXT, VARCHAR) TO service_role;

-- -----------------------------------------------------------------------------
-- 2. TAX & FINANCIAL POLICY CONFIGURATION
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.tax_configurations (
    tax_config_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_code VARCHAR(30) NOT NULL UNIQUE,
    tax_name VARCHAR(120) NOT NULL,
    rate_percent DECIMAL(6, 4) NOT NULL DEFAULT 0.0000 CHECK (rate_percent >= 0.0000 AND rate_percent <= 0.5000),
    applies_to VARCHAR(30) NOT NULL DEFAULT 'platform_fee' CHECK (applies_to IN ('gross_amount', 'platform_fee', 'none')),
    tax_registration_number VARCHAR(80),
    jurisdiction VARCHAR(60) NOT NULL DEFAULT 'BD',
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    effective_from TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    approved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.tax_configurations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tax_configurations FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.tax_configurations TO authenticated;
GRANT ALL ON TABLE public.tax_configurations TO service_role;

DROP POLICY IF EXISTS "Tax Config Read Authenticated" ON public.tax_configurations;
CREATE POLICY "Tax Config Read Authenticated" ON public.tax_configurations FOR SELECT TO authenticated USING (TRUE);

INSERT INTO public.tax_configurations (tax_code, tax_name, rate_percent, applies_to, tax_registration_number, jurisdiction, is_active)
VALUES ('BD-VAT-UNCONFIGURED', 'Bangladesh VAT (Disabled until Tax Registration Verified)', 0.0000, 'none', NULL, 'BD', TRUE)
ON CONFLICT (tax_code) DO NOTHING;

CREATE OR REPLACE FUNCTION public.resolve_commission_rate(p_branch_id UUID DEFAULT NULL, p_category_id UUID DEFAULT NULL)
RETURNS DECIMAL(5, 4)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
    SELECT COALESCE(
        (SELECT fee_percent FROM public.commission_rules WHERE is_active = TRUE AND branch_id IS NOT DISTINCT FROM p_branch_id AND category_id IS NOT DISTINCT FROM p_category_id ORDER BY effective_from DESC LIMIT 1),
        (SELECT fee_percent FROM public.commission_rules WHERE is_active = TRUE AND branch_id IS NOT DISTINCT FROM p_branch_id AND category_id IS NULL ORDER BY effective_from DESC LIMIT 1),
        (SELECT fee_percent FROM public.commission_rules WHERE is_active = TRUE AND branch_id IS NULL AND category_id IS NOT DISTINCT FROM p_category_id ORDER BY effective_from DESC LIMIT 1),
        (SELECT fee_percent FROM public.commission_rules WHERE is_active = TRUE AND branch_id IS NULL AND category_id IS NULL ORDER BY effective_from DESC LIMIT 1),
        0.1500
    );
$$;

REVOKE ALL ON FUNCTION public.resolve_commission_rate(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_commission_rate(UUID, UUID) TO authenticated, service_role;

-- -----------------------------------------------------------------------------
-- 3. DOUBLE-ENTRY GENERAL LEDGER
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.chart_of_accounts (
    account_code VARCHAR(20) PRIMARY KEY,
    account_name VARCHAR(120) NOT NULL,
    account_type VARCHAR(20) NOT NULL CHECK (account_type IN ('Asset', 'Liability', 'Equity', 'Revenue', 'Expense')),
    normal_balance VARCHAR(10) NOT NULL CHECK (normal_balance IN ('Debit', 'Credit')),
    description TEXT NOT NULL,
    is_system_account BOOLEAN NOT NULL DEFAULT TRUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.chart_of_accounts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.chart_of_accounts FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.chart_of_accounts TO service_role;

INSERT INTO public.chart_of_accounts (account_code, account_name, account_type, normal_balance, description) VALUES
    ('1010', 'Gateway Clearing Receivable (SSLCommerz / MFS)', 'Asset', 'Debit', 'Settled online payment proceeds held in gateway clearing or awaiting bank settlement'),
    ('1020', 'Platform Operating Cash & Bank', 'Asset', 'Debit', 'SKAVIA primary operating bank and MFS merchant settlement balance'),
    ('1030', 'Worker Cash Commission & Recovery Receivable', 'Asset', 'Debit', 'Commission owed by workers on Cash-on-Completion jobs or withdrawn refund shares'),
    ('2010', 'Customer Escrow Liability', 'Liability', 'Credit', 'Client advance payments protected in escrow awaiting Job OTP or milestone completion'),
    ('2020', 'Worker Earnings Payable', 'Liability', 'Credit', 'Verified worker net earnings released from escrow and available for withdrawal'),
    ('2030', 'Tax & VAT Payable', 'Liability', 'Credit', 'Statutory VAT/tax collected on platform fees awaiting remittance'),
    ('2040', 'Pending Refunds Payable', 'Liability', 'Credit', 'Approved customer refunds queued or in transit through gateway'),
    ('4010', 'Platform Commission Revenue', 'Revenue', 'Credit', 'Recognized SKAVIA platform service fees earned upon job completion or cash commission accrual'),
    ('4020', 'Adjustment & Miscellaneous Fee Revenue', 'Revenue', 'Credit', 'Other verified platform fee adjustments'),
    ('5010', 'Payment Gateway Charges Expense', 'Expense', 'Debit', 'Merchant transaction charges assessed by payment gateways'),
    ('5020', 'Operating & Administrative Expenses', 'Expense', 'Debit', 'Approved company and branch operating expenses'),
    ('5030', 'Refund Absorption & Write-off Expense', 'Expense', 'Debit', 'Platform-absorbed refund variance or unrecovered adjustment')
ON CONFLICT (account_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.journal_entries (
    journal_entry_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entry_number VARCHAR(40) NOT NULL UNIQUE,
    entry_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    source_type VARCHAR(40) NOT NULL CHECK (
        source_type IN ('PAYMENT_CAPTURED', 'ESCROW_RELEASED', 'CASH_COMMISSION_ACCRUED', 'CASH_COMMISSION_OFFSET', 'REFUND_SETTLED', 'PAYOUT_DISBURSED', 'EXPENSE_PAID', 'MANUAL_REVERSAL')
    ),
    source_id UUID,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    description TEXT NOT NULL,
    currency VARCHAR(10) NOT NULL DEFAULT 'BDT',
    total_debit_bdt DECIMAL(14, 2) NOT NULL CHECK (total_debit_bdt > 0),
    total_credit_bdt DECIMAL(14, 2) NOT NULL CHECK (total_credit_bdt > 0),
    idempotency_key VARCHAR(160) NOT NULL UNIQUE,
    posted_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    reverses_journal_entry_id UUID REFERENCES public.journal_entries(journal_entry_id) ON DELETE RESTRICT,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (total_debit_bdt = total_credit_bdt)
);

CREATE TABLE IF NOT EXISTS public.journal_lines (
    journal_line_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    journal_entry_id UUID NOT NULL REFERENCES public.journal_entries(journal_entry_id) ON DELETE RESTRICT,
    line_no INTEGER NOT NULL CHECK (line_no > 0),
    account_code VARCHAR(20) NOT NULL REFERENCES public.chart_of_accounts(account_code) ON DELETE RESTRICT,
    debit_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0 CHECK (debit_bdt >= 0),
    credit_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0 CHECK (credit_bdt >= 0),
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    worker_profile_id UUID REFERENCES public.worker_profiles(worker_profile_id) ON DELETE SET NULL,
    client_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    memo TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK ((debit_bdt > 0 AND credit_bdt = 0) OR (credit_bdt > 0 AND debit_bdt = 0)),
    UNIQUE (journal_entry_id, line_no)
);

CREATE INDEX IF NOT EXISTS idx_journal_entries_source ON public.journal_entries(source_type, source_id);
CREATE INDEX IF NOT EXISTS idx_journal_entries_branch_date ON public.journal_entries(branch_id, entry_date DESC);
CREATE INDEX IF NOT EXISTS idx_journal_lines_account ON public.journal_lines(account_code, created_at DESC);

ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_lines ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.journal_entries FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.journal_lines FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.journal_entries TO service_role;
GRANT ALL ON TABLE public.journal_lines TO service_role;

CREATE OR REPLACE FUNCTION public.fn_prevent_journal_mutation()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION 'Double-entry journal entries and lines are immutable; post a reversing entry instead.';
END;
$$;

DROP TRIGGER IF EXISTS trg_journal_entries_immutable ON public.journal_entries;
CREATE TRIGGER trg_journal_entries_immutable BEFORE UPDATE OR DELETE ON public.journal_entries FOR EACH ROW EXECUTE FUNCTION public.fn_prevent_journal_mutation();
DROP TRIGGER IF EXISTS trg_journal_lines_immutable ON public.journal_lines;
CREATE TRIGGER trg_journal_lines_immutable BEFORE UPDATE OR DELETE ON public.journal_lines FOR EACH ROW EXECUTE FUNCTION public.fn_prevent_journal_mutation();
-- -----------------------------------------------------------------------------
-- 4. ATOMIC DOCUMENT NUMBERING SEQUENCE & GENERALIZED FINANCIAL DOCUMENTS
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.document_sequences (
    doc_type VARCHAR(40) PRIMARY KEY,
    prefix VARCHAR(16) NOT NULL,
    seq_year INTEGER NOT NULL DEFAULT EXTRACT(YEAR FROM NOW())::INTEGER,
    last_value BIGINT NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.document_sequences ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.document_sequences FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.document_sequences TO service_role;

INSERT INTO public.document_sequences (doc_type, prefix) VALUES
    ('payment_receipt', 'SKV-RCP'),
    ('service_invoice', 'SKV-INV'),
    ('milestone_invoice', 'SKV-MIL'),
    ('quotation', 'SKV-QTN'),
    ('agreement_summary', 'SKV-AGR'),
    ('refund_credit_note', 'SKV-CRN'),
    ('payout_receipt', 'SKV-PAY'),
    ('expense_voucher', 'SKV-EXP'),
    ('earnings_statement', 'SKV-ERN'),
    ('branch_statement', 'SKV-BRS'),
    ('journal_entry', 'SKV-JRN')
ON CONFLICT (doc_type) DO NOTHING;

CREATE OR REPLACE FUNCTION public.next_skavia_document_number(p_doc_type VARCHAR)
RETURNS VARCHAR
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_seq public.document_sequences%ROWTYPE;
    v_curr_year INTEGER := EXTRACT(YEAR FROM NOW())::INTEGER;
    v_next BIGINT;
BEGIN
    SELECT * INTO v_seq FROM public.document_sequences WHERE doc_type = p_doc_type FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Unsupported SKAVIA document sequence type: %', p_doc_type;
    END IF;
    IF v_seq.seq_year <> v_curr_year THEN v_next := 1; ELSE v_next := v_seq.last_value + 1; END IF;
    UPDATE public.document_sequences SET seq_year = v_curr_year, last_value = v_next, updated_at = NOW() WHERE doc_type = p_doc_type;
    RETURN v_seq.prefix || '-' || v_curr_year::text || '-' || LPAD(v_next::text, 6, '0');
END;
$$;

REVOKE ALL ON FUNCTION public.next_skavia_document_number(VARCHAR) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.next_skavia_document_number(VARCHAR) TO service_role;

CREATE TABLE IF NOT EXISTS public.financial_documents (
    document_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_number VARCHAR(40) NOT NULL UNIQUE,
    document_type VARCHAR(40) NOT NULL CHECK (
        document_type IN ('payment_receipt', 'service_invoice', 'milestone_invoice', 'quotation', 'agreement_summary', 'refund_credit_note', 'payout_receipt', 'expense_voucher', 'earnings_statement', 'branch_statement')
    ),
    status VARCHAR(24) NOT NULL DEFAULT 'Issued' CHECK (status IN ('Draft', 'Issued', 'Paid', 'PartiallyRefunded', 'Refunded', 'Superseded', 'Void')),
    version_no INTEGER NOT NULL DEFAULT 1 CHECK (version_no > 0),
    supersedes_document_id UUID REFERENCES public.financial_documents(document_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    owner_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    counterparty_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    payment_id UUID REFERENCES public.payments(payment_id) ON DELETE SET NULL,
    service_request_id UUID REFERENCES public.service_requests(service_request_id) ON DELETE SET NULL,
    project_id UUID REFERENCES public.projects(project_id) ON DELETE SET NULL,
    milestone_id UUID REFERENCES public.project_milestones(milestone_id) ON DELETE SET NULL,
    refund_request_id UUID REFERENCES public.refund_requests(refund_id) ON DELETE SET NULL,
    payout_id UUID REFERENCES public.payout_requests(payout_id) ON DELETE SET NULL,
    currency VARCHAR(10) NOT NULL DEFAULT 'BDT',
    subtotal_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    platform_fee_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    tax_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    discount_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    total_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    verification_token_hash TEXT UNIQUE,
    payload_snapshot JSONB NOT NULL DEFAULT '{}'::jsonb,
    idempotency_key VARCHAR(160) UNIQUE,
    issued_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.financial_document_line_items (
    line_item_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID NOT NULL REFERENCES public.financial_documents(document_id) ON DELETE CASCADE,
    line_order INTEGER NOT NULL DEFAULT 1,
    item_code VARCHAR(40),
    description TEXT NOT NULL,
    quantity DECIMAL(12, 3) NOT NULL DEFAULT 1,
    unit_price_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    tax_rate DECIMAL(6, 4) NOT NULL DEFAULT 0,
    line_total_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE TABLE IF NOT EXISTS public.financial_document_events (
    event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID NOT NULL REFERENCES public.financial_documents(document_id) ON DELETE CASCADE,
    event_type VARCHAR(40) NOT NULL CHECK (event_type IN ('ISSUED', 'VIEWED', 'DOWNLOADED', 'PRINTED', 'EMAILED', 'VERIFIED_QR', 'SUPERSEDED', 'VOIDED')),
    actor_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    channel VARCHAR(40),
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_financial_docs_owner ON public.financial_documents(owner_user_id, issued_at DESC);
CREATE INDEX IF NOT EXISTS idx_financial_docs_counterparty ON public.financial_documents(counterparty_user_id, issued_at DESC);
CREATE INDEX IF NOT EXISTS idx_financial_docs_type_branch ON public.financial_documents(document_type, branch_id, issued_at DESC);
CREATE INDEX IF NOT EXISTS idx_financial_docs_payment ON public.financial_documents(payment_id);

ALTER TABLE public.financial_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.financial_document_line_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.financial_document_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.financial_documents FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.financial_document_line_items FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.financial_document_events FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.financial_documents TO authenticated;
GRANT SELECT ON TABLE public.financial_document_line_items TO authenticated;
GRANT ALL ON TABLE public.financial_documents TO service_role;
GRANT ALL ON TABLE public.financial_document_line_items TO service_role;
GRANT ALL ON TABLE public.financial_document_events TO service_role;

DROP POLICY IF EXISTS "Financial Docs Owner Or Counterparty Read" ON public.financial_documents;
CREATE POLICY "Financial Docs Owner Or Counterparty Read" ON public.financial_documents FOR SELECT TO authenticated
USING (owner_user_id = (SELECT public.skavia_uid()) OR counterparty_user_id = (SELECT public.skavia_uid()));

DROP POLICY IF EXISTS "Financial Doc Items Party Read" ON public.financial_document_line_items;
CREATE POLICY "Financial Doc Items Party Read" ON public.financial_document_line_items FOR SELECT TO authenticated
USING (EXISTS (
    SELECT 1 FROM public.financial_documents fd
    WHERE fd.document_id = financial_document_line_items.document_id
      AND (fd.owner_user_id = (SELECT public.skavia_uid()) OR fd.counterparty_user_id = (SELECT public.skavia_uid()))
));

-- -----------------------------------------------------------------------------
-- 5. OPERATIONAL EXPENSE LIFECYCLE & RECONCILIATION ITEMS
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.expenses (
    expense_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_number VARCHAR(40) NOT NULL UNIQUE,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    category VARCHAR(60) NOT NULL CHECK (category IN ('Operations', 'Support', 'GatewayFee', 'Marketing', 'Infrastructure', 'StaffPayroll', 'RefundAbsorption', 'OfficeSupplies', 'Other')),
    vendor_name VARCHAR(150) NOT NULL,
    description TEXT NOT NULL,
    amount_bdt DECIMAL(14, 2) NOT NULL CHECK (amount_bdt > 0),
    tax_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0 CHECK (tax_bdt >= 0),
    total_bdt DECIMAL(14, 2) GENERATED ALWAYS AS (amount_bdt + tax_bdt) STORED,
    currency VARCHAR(10) NOT NULL DEFAULT 'BDT',
    payment_method VARCHAR(40) NOT NULL DEFAULT 'BankTransfer' CHECK (payment_method IN ('BankTransfer', 'bKash', 'Nagad', 'Cash', 'CorporateCard', 'GatewayDeduction')),
    external_reference VARCHAR(120),
    receipt_attachment_url TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'Submitted' CHECK (status IN ('Draft', 'Submitted', 'Approved', 'Paid', 'Rejected', 'Archived')),
    approval_id UUID REFERENCES public.maker_checker_approvals(approval_id) ON DELETE SET NULL,
    financial_document_id UUID REFERENCES public.financial_documents(document_id) ON DELETE SET NULL,
    journal_entry_id UUID REFERENCES public.journal_entries(journal_entry_id) ON DELETE SET NULL,
    submitted_by TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    approved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    paid_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    incurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    approved_at TIMESTAMPTZ,
    paid_at TIMESTAMPTZ,
    rejection_reason TEXT,
    idempotency_key VARCHAR(120) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_expenses_branch_status ON public.expenses(branch_id, status, incurred_at DESC);
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.expenses FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.expenses TO service_role;

CREATE TABLE IF NOT EXISTS public.reconciliation_items (
    item_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    run_id UUID NOT NULL REFERENCES public.reconciliation_runs(run_id) ON DELETE CASCADE,
    item_type VARCHAR(40) NOT NULL CHECK (item_type IN ('Payment', 'Refund', 'Payout', 'Expense', 'GatewaySettlement')),
    reference_id UUID,
    external_ref VARCHAR(150),
    expected_amount_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    actual_amount_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    variance_bdt DECIMAL(14, 2) NOT NULL DEFAULT 0,
    status VARCHAR(30) NOT NULL CHECK (status IN ('Matched', 'AmountVariance', 'MissingInGateway', 'MissingInLedger', 'Resolved')),
    resolution_notes TEXT,
    resolved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_recon_items_run ON public.reconciliation_items(run_id, status);
ALTER TABLE public.reconciliation_items ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.reconciliation_items FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.reconciliation_items TO service_role;

CREATE OR REPLACE FUNCTION public.post_balanced_journal_entry(
    p_source_type VARCHAR, p_source_id UUID, p_branch_id UUID, p_description TEXT,
    p_idempotency_key VARCHAR, p_lines JSONB, p_posted_by TEXT DEFAULT NULL, p_metadata JSONB DEFAULT '{}'::jsonb
)
RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_existing_id UUID; v_entry_id UUID; v_entry_number VARCHAR(40);
    v_total_debit DECIMAL(14, 2) := 0; v_total_credit DECIMAL(14, 2) := 0;
    v_line JSONB; v_idx INTEGER := 0; v_debit DECIMAL(14, 2); v_credit DECIMAL(14, 2);
BEGIN
    SELECT journal_entry_id INTO v_existing_id FROM public.journal_entries WHERE idempotency_key = p_idempotency_key;
    IF v_existing_id IS NOT NULL THEN RETURN v_existing_id; END IF;
    IF jsonb_typeof(p_lines) <> 'array' OR jsonb_array_length(p_lines) < 2 THEN
        RAISE EXCEPTION 'Double-entry journal requires at least two lines.';
    END IF;
    FOR v_line IN SELECT * FROM jsonb_array_elements(p_lines) LOOP
        v_debit := ROUND(COALESCE((v_line->>'debit_bdt')::DECIMAL, 0), 2);
        v_credit := ROUND(COALESCE((v_line->>'credit_bdt')::DECIMAL, 0), 2);
        v_total_debit := v_total_debit + v_debit;
        v_total_credit := v_total_credit + v_credit;
    END LOOP;
    IF v_total_debit <= 0 OR v_total_debit <> v_total_credit THEN
        RAISE EXCEPTION 'Unbalanced double-entry journal: debits (%) <> credits (%)', v_total_debit, v_total_credit;
    END IF;
    v_entry_number := public.next_skavia_document_number('journal_entry');
    INSERT INTO public.journal_entries (entry_number, source_type, source_id, branch_id, description, total_debit_bdt, total_credit_bdt, idempotency_key, posted_by, metadata)
    VALUES (v_entry_number, p_source_type, p_source_id, p_branch_id, p_description, v_total_debit, v_total_credit, p_idempotency_key, p_posted_by, COALESCE(p_metadata, '{}'::jsonb))
    RETURNING journal_entry_id INTO v_entry_id;
    FOR v_line IN SELECT * FROM jsonb_array_elements(p_lines) LOOP
        v_debit := ROUND(COALESCE((v_line->>'debit_bdt')::DECIMAL, 0), 2);
        v_credit := ROUND(COALESCE((v_line->>'credit_bdt')::DECIMAL, 0), 2);
        IF v_debit = 0 AND v_credit = 0 THEN
            CONTINUE;
        END IF;
        v_idx := v_idx + 1;
        INSERT INTO public.journal_lines (journal_entry_id, line_no, account_code, debit_bdt, credit_bdt, branch_id, worker_profile_id, client_id, memo)
        VALUES (v_entry_id, v_idx, v_line->>'account_code', v_debit, v_credit,
                COALESCE(NULLIF(v_line->>'branch_id', '')::UUID, p_branch_id), NULLIF(v_line->>'worker_profile_id', '')::UUID, NULLIF(v_line->>'client_id', ''), v_line->>'memo');
    END LOOP;
    RETURN v_entry_id;
END;
$$;

REVOKE ALL ON FUNCTION public.post_balanced_journal_entry(VARCHAR, UUID, UUID, TEXT, VARCHAR, JSONB, TEXT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_balanced_journal_entry(VARCHAR, UUID, UUID, TEXT, VARCHAR, JSONB, TEXT, JSONB) TO service_role;
-- -----------------------------------------------------------------------------
-- 7. UPGRADED PAYMENT SETTLEMENT + ESCROW RELEASE + REFUND LEDGER HOOKS
-- -----------------------------------------------------------------------------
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
        COALESCE(v_payment.currency, 'BDT'), v_worker_amount, v_skavia_fee, 0, v_payment.total_amount,
        encode(sha256(convert_to(v_invoice_number || ':' || p_payment_id::text, 'UTF8')), 'hex'),
        jsonb_build_object('client_name', v_client_name, 'gateway_name', p_gateway_name, 'gateway_tx_id', p_gateway_tx_id),
        'doc_invoice:' || p_payment_id::text, v_payment.client_id, v_now
    ) ON CONFLICT (idempotency_key) DO NOTHING;

    INSERT INTO public.financial_documents (
        document_number, document_type, status, branch_id, owner_user_id, payment_id, service_request_id, project_id, milestone_id,
        currency, subtotal_bdt, platform_fee_bdt, tax_bdt, total_bdt, verification_token_hash, payload_snapshot, idempotency_key, issued_by, issued_at
    ) VALUES (
        v_receipt_number, 'payment_receipt', 'Paid', v_payment.branch_id, v_payment.client_id, p_payment_id, v_payment.service_request_id, v_payment.project_id, v_payment.project_milestone_id,
        COALESCE(v_payment.currency, 'BDT'), v_worker_amount, v_skavia_fee, 0, v_payment.total_amount,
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
        FROM public.payments WHERE service_request_id = p_service_request_id AND status = 'Completed'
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

-- Atomic AFTER triggers for Credit Notes, Disbursed Payouts, and Paid Expenses -> Financial Docs + Double-Entry Ledger
CREATE OR REPLACE FUNCTION public.fn_credit_note_sync_ledger_and_doc()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_pay RECORD; v_alloc RECORD;
BEGIN
    SELECT payment_id, branch_id, service_request_id, project_id, project_milestone_id INTO v_pay FROM public.payments WHERE payment_id = NEW.payment_id;
    SELECT skavia_share_refund, worker_share_refund INTO v_alloc FROM public.refund_financial_allocations WHERE refund_request_id = NEW.refund_request_id LIMIT 1;

    INSERT INTO public.financial_documents (
        document_number, document_type, status, branch_id, owner_user_id, payment_id, service_request_id, project_id, milestone_id, refund_request_id,
        currency, subtotal_bdt, platform_fee_bdt, total_bdt, verification_token_hash, payload_snapshot, idempotency_key, issued_at
    ) VALUES (
        NEW.credit_note_number, 'refund_credit_note', 'Issued', v_pay.branch_id, NEW.client_id, NEW.payment_id, v_pay.service_request_id, v_pay.project_id, v_pay.project_milestone_id, NEW.refund_request_id,
        COALESCE(NEW.currency, 'BDT'), COALESCE(v_alloc.worker_share_refund, NEW.refund_amount), COALESCE(v_alloc.skavia_share_refund, 0), NEW.refund_amount,
        encode(sha256(convert_to(NEW.credit_note_number || ':' || NEW.credit_note_id::text, 'UTF8')), 'hex'),
        jsonb_build_object('gateway_refund_id', NEW.gateway_refund_id, 'reason', NEW.reason),
        'doc_credit_note:' || NEW.refund_request_id::text, NEW.issued_at
    ) ON CONFLICT (idempotency_key) DO NOTHING;

    PERFORM public.post_balanced_journal_entry(
        'REFUND_SETTLED', NEW.refund_request_id, v_pay.branch_id,
        format('Approved customer refund settled (%s)', NEW.credit_note_number), 'refund_settled:' || NEW.refund_request_id::text,
        jsonb_build_array(
            jsonb_build_object('account_code', '4010', 'debit_bdt', GREATEST(COALESCE(v_alloc.skavia_share_refund, 0), 0), 'credit_bdt', 0, 'client_id', NEW.client_id, 'memo', 'Reverse platform commission share on refund'),
            jsonb_build_object('account_code', '2010', 'debit_bdt', GREATEST(NEW.refund_amount - GREATEST(COALESCE(v_alloc.skavia_share_refund, 0), 0), 0), 'credit_bdt', 0, 'client_id', NEW.client_id, 'memo', 'Refund liability release'),
            jsonb_build_object('account_code', '1010', 'debit_bdt', 0, 'credit_bdt', NEW.refund_amount, 'client_id', NEW.client_id, 'memo', 'Gateway refund credit to customer')
        ), NULL, jsonb_build_object('credit_note_number', NEW.credit_note_number)
    );
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_credit_note_sync_ledger_and_doc() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_credit_note_sync_ledger_and_doc ON public.credit_notes;
CREATE TRIGGER trg_credit_note_sync_ledger_and_doc AFTER INSERT ON public.credit_notes FOR EACH ROW EXECUTE FUNCTION public.fn_credit_note_sync_ledger_and_doc();

CREATE OR REPLACE FUNCTION public.fn_payout_disbursed_sync_ledger_and_doc()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_wp RECORD; v_doc_num VARCHAR(40);
BEGIN
    IF NEW.status = 'Disbursed' AND (OLD.status IS DISTINCT FROM 'Disbursed') THEN
        SELECT wp.user_id, wp.branch_id, u.full_name INTO v_wp FROM public.worker_profiles wp JOIN public.users u ON u.user_id = wp.user_id WHERE wp.worker_profile_id = NEW.worker_profile_id;
        v_doc_num := public.next_skavia_document_number('payout_receipt');
        INSERT INTO public.financial_documents (
            document_number, document_type, status, branch_id, owner_user_id, payout_id,
            currency, subtotal_bdt, total_bdt, verification_token_hash, payload_snapshot, idempotency_key, issued_at
        ) VALUES (
            v_doc_num, 'payout_receipt', 'Paid', v_wp.branch_id, v_wp.user_id, NEW.payout_id,
            'BDT', NEW.amount, NEW.amount, encode(sha256(convert_to(v_doc_num || ':' || NEW.payout_id::text, 'UTF8')), 'hex'),
            jsonb_build_object('worker_name', v_wp.full_name, 'channel', NEW.channel, 'destination_masked', NEW.destination_masked, 'gateway_payout_ref', NEW.gateway_payout_ref),
            'doc_payout:' || NEW.payout_id::text, COALESCE(NEW.processed_at, NOW())
        ) ON CONFLICT (idempotency_key) DO NOTHING;

        PERFORM public.post_balanced_journal_entry(
            'PAYOUT_DISBURSED', NEW.payout_id, v_wp.branch_id,
            format('Worker payout disbursed (%s / %s)', NEW.channel, COALESCE(NEW.gateway_payout_ref, 'manual-ref')), 'payout_disbursed:' || NEW.payout_id::text,
            jsonb_build_array(
                jsonb_build_object('account_code', '2020', 'debit_bdt', NEW.amount, 'credit_bdt', 0, 'worker_profile_id', NEW.worker_profile_id, 'memo', 'Settle worker earnings payable'),
                jsonb_build_object('account_code', '1020', 'debit_bdt', 0, 'credit_bdt', NEW.amount, 'worker_profile_id', NEW.worker_profile_id, 'memo', 'Bank/MFS disbursement out')
            ), NULL, jsonb_build_object('document_number', v_doc_num, 'channel', NEW.channel)
        );
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_payout_disbursed_sync_ledger_and_doc() FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE FUNCTION public.fn_expense_paid_sync_ledger_and_doc()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
    v_doc_num VARCHAR(40);
BEGIN
    IF NEW.status = 'Paid' AND (OLD.status IS DISTINCT FROM 'Paid') THEN
        v_doc_num := public.next_skavia_document_number('expense_voucher');
        INSERT INTO public.financial_documents (
            document_number, document_type, status, branch_id, owner_user_id,
            currency, subtotal_bdt, tax_bdt, total_bdt, verification_token_hash, payload_snapshot, idempotency_key, issued_by, issued_at
        ) VALUES (
            v_doc_num, 'expense_voucher', 'Paid', NEW.branch_id, NEW.submitted_by,
            COALESCE(NEW.currency, 'BDT'), NEW.amount_bdt, NEW.tax_bdt, NEW.amount_bdt + NEW.tax_bdt,
            encode(sha256(convert_to(v_doc_num || ':' || NEW.expense_id::text, 'UTF8')), 'hex'),
            jsonb_build_object('expense_number', NEW.expense_number, 'category', NEW.category, 'vendor_name', NEW.vendor_name, 'payment_method', NEW.payment_method, 'external_reference', NEW.external_reference),
            'doc_expense:' || NEW.expense_id::text, COALESCE(NEW.paid_by, NEW.approved_by, NEW.submitted_by), COALESCE(NEW.paid_at, NOW())
        ) ON CONFLICT (idempotency_key) DO NOTHING;

        PERFORM public.post_balanced_journal_entry(
            'EXPENSE_PAID', NEW.expense_id, NEW.branch_id,
            format('Paid expense %s (%s - %s)', NEW.expense_number, NEW.category, NEW.vendor_name), 'expense_paid:' || NEW.expense_id::text,
            jsonb_build_array(
                jsonb_build_object('account_code', CASE WHEN NEW.category = 'GatewayFee' THEN '5010' WHEN NEW.category = 'RefundAbsorption' THEN '5030' ELSE '5020' END, 'debit_bdt', NEW.amount_bdt + NEW.tax_bdt, 'credit_bdt', 0, 'memo', NEW.description),
                jsonb_build_object('account_code', '1020', 'debit_bdt', 0, 'credit_bdt', NEW.amount_bdt + NEW.tax_bdt, 'memo', format('Disbursement via %s', NEW.payment_method))
            ), COALESCE(NEW.paid_by, NEW.approved_by, NEW.submitted_by), jsonb_build_object('expense_number', NEW.expense_number, 'document_number', v_doc_num)
        );
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_expense_paid_sync_ledger_and_doc() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_expense_paid_sync_ledger_and_doc ON public.expenses;
CREATE TRIGGER trg_expense_paid_sync_ledger_and_doc AFTER UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION public.fn_expense_paid_sync_ledger_and_doc();

DROP TRIGGER IF EXISTS trg_payout_disbursed_sync_ledger_and_doc ON public.payout_requests;
CREATE TRIGGER trg_payout_disbursed_sync_ledger_and_doc AFTER UPDATE ON public.payout_requests FOR EACH ROW EXECUTE FUNCTION public.fn_payout_disbursed_sync_ledger_and_doc();

COMMIT;


