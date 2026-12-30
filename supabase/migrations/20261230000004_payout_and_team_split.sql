-- Payout settlement is one transaction, and a team milestone is never released
-- unless the 85% worker pool is recorded against someone. Safe to re-run.
-- Runs after 20261230000002 (uses payments.unapplied_reason).
BEGIN;

-- uq_worker_earnings_payment_worker allows one row per payment and worker, so the
-- withdrawn part of a split row carries no payment_id; this column traces it back.
ALTER TABLE public.worker_earnings
    ADD COLUMN IF NOT EXISTS split_from_earning_id UUID REFERENCES public.worker_earnings(earning_id) ON DELETE SET NULL;

CREATE OR REPLACE FUNCTION public.settle_payout_request(
    p_payout_id UUID,
    p_actor_user_id TEXT,
    p_gateway_payout_ref TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_payout public.payout_requests%ROWTYPE;
    v_row public.worker_earnings%ROWTYPE;
    v_remaining DECIMAL(12, 2);
    v_take DECIMAL(12, 2);
    v_settled INTEGER := 0;
    v_due_total DECIMAL(14, 2) := 0;
    v_offset_total DECIMAL(14, 2) := 0;
    v_rate DECIMAL(5, 4);
    v_outstanding DECIMAL(14, 2) := 0;
    v_available DECIMAL(14, 2) := 0;
    v_reserved DECIMAL(14, 2) := 0;
    v_to_offset DECIMAL(12, 2) := 0;
    v_applied DECIMAL(12, 2) := 0;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF COALESCE(trim(p_gateway_payout_ref), '') = '' THEN
        RAISE EXCEPTION 'A gateway payout reference is required.';
    END IF;

    SELECT * INTO v_payout FROM public.payout_requests WHERE payout_id = p_payout_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Payout request not found.';
    END IF;
    IF v_payout.archived_at IS NOT NULL THEN
        RAISE EXCEPTION 'Restore the archived payout request before settlement.';
    END IF;
    IF v_payout.status <> 'Approved' THEN
        RAISE EXCEPTION 'Payout must be Approved by Maker-Checker before settlement (current: %).', v_payout.status;
    END IF;

    -- One settlement per specialist at a time.
    PERFORM 1 FROM public.worker_profiles WHERE worker_profile_id = v_payout.worker_profile_id FOR UPDATE;
    PERFORM 1 FROM public.worker_earnings
    WHERE worker_profile_id = v_payout.worker_profile_id AND status = 'Available'
    ORDER BY created_at, earning_id
    FOR UPDATE;

    SELECT COALESCE(SUM(amount), 0) INTO v_available
    FROM public.worker_earnings
    WHERE worker_profile_id = v_payout.worker_profile_id AND status = 'Available';
    IF v_available < v_payout.amount THEN
        RAISE EXCEPTION 'Available balance (BDT %) is lower than the payout (BDT %). Nothing was changed.', v_available, v_payout.amount;
    END IF;

    SELECT
        COALESCE(SUM(amount_bdt) FILTER (WHERE entry_type = 'CASH_COMMISSION_DUE'), 0),
        COALESCE(SUM(amount_bdt) FILTER (WHERE entry_type = 'EARNINGS_OFFSET_APPLIED'), 0),
        SUM(amount_bdt * commission_percent_snapshot) FILTER (WHERE entry_type = 'CASH_COMMISSION_DUE')
            / NULLIF(SUM(amount_bdt) FILTER (WHERE entry_type = 'CASH_COMMISSION_DUE'), 0)
    INTO v_due_total, v_offset_total, v_rate
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = v_payout.worker_profile_id;
    v_outstanding := GREATEST(0, v_due_total - v_offset_total);

    -- The commission offset must not consume money held for other open payouts.
    SELECT COALESCE(SUM(amount), 0) INTO v_reserved
    FROM public.payout_requests
    WHERE worker_profile_id = v_payout.worker_profile_id
      AND payout_id <> p_payout_id
      AND status IN ('Requested', 'PendingApproval', 'Approved');
    v_to_offset := LEAST(v_outstanding, GREATEST(0, v_available - v_payout.amount - v_reserved));

    UPDATE public.payout_requests
    SET status = 'Disbursed', gateway_payout_ref = p_gateway_payout_ref, processed_at = v_now
    WHERE payout_id = p_payout_id;

    -- Oldest earnings first: the payout amount, then the commission offset.
    v_remaining := v_payout.amount + v_to_offset;
    FOR v_row IN
        SELECT * FROM public.worker_earnings
        WHERE worker_profile_id = v_payout.worker_profile_id AND status = 'Available' AND amount > 0
        ORDER BY created_at, earning_id
    LOOP
        EXIT WHEN v_remaining <= 0;
        v_take := LEAST(v_row.amount, v_remaining);
        IF v_take >= v_row.amount THEN
            UPDATE public.worker_earnings
            SET status = 'Withdrawn', payout_id = p_payout_id
            WHERE earning_id = v_row.earning_id;
        ELSE
            UPDATE public.worker_earnings SET amount = amount - v_take WHERE earning_id = v_row.earning_id;
            INSERT INTO public.worker_earnings (
                worker_profile_id, payment_id, project_milestone_id, payout_id, amount,
                allocation_percent, status, created_at, split_from_earning_id
            ) VALUES (
                v_row.worker_profile_id, NULL, v_row.project_milestone_id, p_payout_id, v_take,
                v_row.allocation_percent, 'Withdrawn', v_row.created_at, v_row.earning_id
            );
        END IF;
        v_remaining := v_remaining - v_take;
        v_settled := v_settled + 1;
    END LOOP;

    v_applied := v_to_offset;
    IF v_applied > 0 THEN
        INSERT INTO public.worker_commission_ledger (
            worker_profile_id, payout_id, entry_type, amount_bdt,
            commission_percent_snapshot, notes, created_by, created_at
        ) VALUES (
            v_payout.worker_profile_id, p_payout_id, 'EARNINGS_OFFSET_APPLIED', v_applied,
            COALESCE(v_rate, 0.1500),
            format('Automatic Cash-commission offset applied during payout %s', p_payout_id),
            p_actor_user_id, v_now
        );
    END IF;

    RETURN jsonb_build_object(
        'payout_id', p_payout_id,
        'worker_profile_id', v_payout.worker_profile_id,
        'amount', v_payout.amount,
        'channel', v_payout.channel,
        'destination_masked', v_payout.destination_masked,
        'settled_earnings_count', v_settled,
        'commission_offset', v_applied
    );
END;
$$;

REVOKE ALL ON FUNCTION public.settle_payout_request(UUID, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.settle_payout_request(UUID, TEXT, TEXT) TO service_role;

-- Records the worker pool of every captured payment on a milestone that has no
-- earnings yet. Configured allocations are used as weights; when none are set the
-- pool is split equally. Cumulative rounding makes the shares sum to the pool.
CREATE OR REPLACE FUNCTION public.ensure_milestone_earnings(p_milestone_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_payment RECORD;
    v_project_id UUID;
    v_pool DECIMAL(12, 2);
BEGIN
    SELECT project_id INTO v_project_id FROM public.project_milestones WHERE milestone_id = p_milestone_id;

    FOR v_payment IN
        SELECT payment_id, total_amount, skavia_fee, worker_amount
        FROM public.payments
        WHERE project_milestone_id = p_milestone_id
          AND status IN ('Completed', 'EscrowHeld')
          AND unapplied_reason IS NULL
        FOR UPDATE
    LOOP
        CONTINUE WHEN EXISTS (SELECT 1 FROM public.worker_earnings WHERE payment_id = v_payment.payment_id)
            OR EXISTS (SELECT 1 FROM public.refund_financial_allocations WHERE payment_id = v_payment.payment_id);
        v_pool := COALESCE(v_payment.worker_amount, ROUND(v_payment.total_amount - v_payment.skavia_fee, 2));

        WITH members AS (
            SELECT tm.worker_profile_id,
                   COALESCE(SUM(tm.allocation_value) FILTER (WHERE tm.allocation_type = 'FIXED_AMOUNT'), 0) AS fixed_value,
                   COALESCE(SUM(tm.allocation_value) FILTER (WHERE tm.allocation_type = 'PERCENTAGE'), 0) AS pct_value,
                   bool_or(tm.is_team_leader) AS is_leader,
                   MIN(tm.joined_at) AS joined_at
            FROM public.teams t
            JOIN public.team_members tm ON tm.team_id = t.team_id
            WHERE t.project_id = v_project_id
            GROUP BY tm.worker_profile_id
        ), weighted AS (
            SELECT worker_profile_id, is_leader, joined_at,
                   CASE
                       WHEN SUM(fixed_value) OVER () > 0 THEN fixed_value
                       WHEN SUM(pct_value) OVER () > 0 THEN pct_value
                       ELSE 1
                   END AS weight
            FROM members
        ), running AS (
            SELECT worker_profile_id, weight,
                   SUM(weight) OVER (ORDER BY is_leader DESC, joined_at, worker_profile_id) AS cumulative,
                   SUM(weight) OVER () AS total
            FROM weighted
        ), shares AS (
            SELECT worker_profile_id,
                   ROUND(v_pool * cumulative / total, 2) - ROUND(v_pool * (cumulative - weight) / total, 2) AS share
            FROM running
        )
        INSERT INTO public.worker_earnings (
            worker_profile_id, payment_id, project_milestone_id, amount, status, allocation_percent, created_at
        )
        SELECT worker_profile_id, v_payment.payment_id, p_milestone_id, share, 'Pending',
               ROUND(share / v_pool * 100, 2), NOW()
        FROM shares
        WHERE share > 0;
    END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public.ensure_milestone_earnings(UUID) FROM PUBLIC, anon, authenticated;

-- At payment capture, complete_payment_transaction records nothing for a team
-- without allocations. This fills that gap with the equal split.
CREATE OR REPLACE FUNCTION public.fn_split_unallocated_milestone_pool()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        WHERE t.project_id = NEW.project_id AND tm.allocation_value > 0
    ) THEN
        PERFORM public.ensure_milestone_earnings(NEW.milestone_id);
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_split_unallocated_milestone_pool() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_split_unallocated_milestone_pool ON public.project_milestones;
CREATE TRIGGER trg_split_unallocated_milestone_pool
    AFTER UPDATE OF status ON public.project_milestones
    FOR EACH ROW
    WHEN (NEW.status = 'EscrowHeld' AND OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.fn_split_unallocated_milestone_pool();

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

    SELECT pm.*, p.client_id INTO v_milestone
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

    -- Covers a team assigned after the milestone was paid.
    PERFORM public.ensure_milestone_earnings(p_milestone_id);
    IF NOT EXISTS (
        SELECT 1 FROM public.worker_earnings
        WHERE project_milestone_id = p_milestone_id AND status <> 'Reversed' AND amount > 0
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'No specialist can receive this payment yet. Assign the project team, then release the milestone.');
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
        WHERE project_milestone_id = p_milestone_id AND status = 'Pending'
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

REVOKE ALL ON FUNCTION public.approve_and_release_project_milestone(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.approve_and_release_project_milestone(UUID) TO authenticated;

COMMIT;
