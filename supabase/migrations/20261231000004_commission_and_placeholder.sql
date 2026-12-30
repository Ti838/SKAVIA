-- 1) Cash commission paid to the company by hand (bKash, cash) can be recorded.
-- 2) The empty "Citizen Member" profile that NID submission creates is never
--    treated as a specialist. Additive and safe to re-run.
--
-- A placeholder is: title 'Citizen Member', no rate and no category. It stays in
-- worker_profiles because verifications.worker_profile_id needs it.
BEGIN;

-- -----------------------------------------------------------------------------
-- 1. Cash commission received by hand
-- -----------------------------------------------------------------------------
ALTER TABLE public.worker_commission_ledger
    ADD COLUMN IF NOT EXISTS external_reference VARCHAR(120);

CREATE UNIQUE INDEX IF NOT EXISTS uq_worker_commission_ledger_external_reference
    ON public.worker_commission_ledger (external_reference)
    WHERE external_reference IS NOT NULL;

-- The receipt is an EARNINGS_OFFSET_APPLIED row, which every outstanding-due
-- calculation already subtracts.
CREATE OR REPLACE FUNCTION public.record_cash_commission_receipt(
    p_worker_profile_id UUID,
    p_amount NUMERIC,
    p_method TEXT,
    p_reference TEXT,
    p_actor_user_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_reference TEXT := upper(trim(COALESCE(p_reference, '')));
    v_amount DECIMAL(12, 2) := ROUND(p_amount, 2);
    v_user_id TEXT;
    v_branch_id UUID;
    v_existing public.worker_commission_ledger%ROWTYPE;
    v_due DECIMAL(14, 2);
    v_offset DECIMAL(14, 2);
    v_rate DECIMAL(5, 4);
    v_outstanding DECIMAL(14, 2);
    v_ledger_id UUID;
BEGIN
    IF length(v_reference) < 4 OR length(v_reference) > 120 THEN
        RAISE EXCEPTION 'A payment reference of 4 to 120 characters is required.';
    END IF;
    IF v_amount IS NULL OR v_amount <= 0 THEN
        RAISE EXCEPTION 'The amount must be greater than zero.';
    END IF;
    IF p_method IS NULL OR p_method NOT IN ('bKash', 'Nagad', 'Bank', 'Cash') THEN
        RAISE EXCEPTION 'Unsupported payment method.';
    END IF;

    -- Same lock as payout settlement, so the due cannot be cleared twice.
    SELECT user_id, branch_id INTO v_user_id, v_branch_id
    FROM public.worker_profiles
    WHERE worker_profile_id = p_worker_profile_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Specialist not found.';
    END IF;

    SELECT
        COALESCE(SUM(amount_bdt) FILTER (WHERE entry_type = 'CASH_COMMISSION_DUE'), 0),
        COALESCE(SUM(amount_bdt) FILTER (WHERE entry_type = 'EARNINGS_OFFSET_APPLIED'), 0),
        SUM(amount_bdt * commission_percent_snapshot) FILTER (WHERE entry_type = 'CASH_COMMISSION_DUE')
            / NULLIF(SUM(amount_bdt) FILTER (WHERE entry_type = 'CASH_COMMISSION_DUE'), 0)
    INTO v_due, v_offset, v_rate
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = p_worker_profile_id;
    v_outstanding := GREATEST(0, v_due - v_offset);

    SELECT * INTO v_existing
    FROM public.worker_commission_ledger
    WHERE external_reference = v_reference;
    IF FOUND THEN
        IF v_existing.worker_profile_id <> p_worker_profile_id OR v_existing.amount_bdt <> v_amount THEN
            RAISE EXCEPTION 'This reference is already recorded for a different payment.';
        END IF;
        RETURN jsonb_build_object(
            'already_recorded', true,
            'ledger_id', v_existing.ledger_id,
            'user_id', v_user_id,
            'amount', v_existing.amount_bdt,
            'outstanding', v_outstanding
        );
    END IF;

    IF v_amount > v_outstanding THEN
        RAISE EXCEPTION 'The amount (BDT %) is more than the commission due (BDT %).', v_amount, v_outstanding;
    END IF;

    INSERT INTO public.worker_commission_ledger (
        worker_profile_id, entry_type, amount_bdt, commission_percent_snapshot,
        notes, created_by, external_reference
    ) VALUES (
        p_worker_profile_id, 'EARNINGS_OFFSET_APPLIED', v_amount, COALESCE(v_rate, 0.1500),
        format('Cash commission received by hand (%s), reference %s', p_method, v_reference),
        p_actor_user_id, v_reference
    )
    RETURNING ledger_id INTO v_ledger_id;

    PERFORM public.post_balanced_journal_entry(
        'CASH_COMMISSION_OFFSET',
        v_ledger_id,
        v_branch_id,
        format('Cash commission received by %s, reference %s', p_method, v_reference),
        'cash-commission-receipt:' || v_ledger_id::text,
        jsonb_build_array(
            jsonb_build_object('account_code', '1020', 'debit_bdt', v_amount, 'worker_profile_id', p_worker_profile_id),
            jsonb_build_object('account_code', '1030', 'credit_bdt', v_amount, 'worker_profile_id', p_worker_profile_id)
        ),
        p_actor_user_id,
        jsonb_build_object('method', p_method, 'reference', v_reference)
    );

    RETURN jsonb_build_object(
        'already_recorded', false,
        'ledger_id', v_ledger_id,
        'user_id', v_user_id,
        'amount', v_amount,
        'outstanding', v_outstanding - v_amount
    );
END;
$$;

REVOKE ALL ON FUNCTION public.record_cash_commission_receipt(UUID, NUMERIC, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_cash_commission_receipt(UUID, NUMERIC, TEXT, TEXT, TEXT) TO service_role;

-- Summed in the database so a long ledger is never cut off at the API row limit.
CREATE OR REPLACE FUNCTION public.list_cash_commission_dues(p_branch_ids UUID[] DEFAULT NULL)
RETURNS TABLE (
    worker_profile_id UUID,
    worker_name TEXT,
    branch_id UUID,
    outstanding_bdt NUMERIC
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT
        wp.worker_profile_id,
        u.full_name::TEXT,
        wp.branch_id,
        COALESCE(SUM(l.amount_bdt) FILTER (WHERE l.entry_type = 'CASH_COMMISSION_DUE'), 0)
            - COALESCE(SUM(l.amount_bdt) FILTER (WHERE l.entry_type = 'EARNINGS_OFFSET_APPLIED'), 0)
    FROM public.worker_commission_ledger l
    JOIN public.worker_profiles wp ON wp.worker_profile_id = l.worker_profile_id
    JOIN public.users u ON u.user_id = wp.user_id
    WHERE p_branch_ids IS NULL OR wp.branch_id = ANY(p_branch_ids)
    GROUP BY wp.worker_profile_id, u.full_name, wp.branch_id
    HAVING COALESCE(SUM(l.amount_bdt) FILTER (WHERE l.entry_type = 'CASH_COMMISSION_DUE'), 0)
         > COALESCE(SUM(l.amount_bdt) FILTER (WHERE l.entry_type = 'EARNINGS_OFFSET_APPLIED'), 0)
    ORDER BY 4 DESC;
$$;

REVOKE ALL ON FUNCTION public.list_cash_commission_dues(UUID[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.list_cash_commission_dues(UUID[]) TO service_role;

-- -----------------------------------------------------------------------------
-- 2. NID placeholder profiles are not specialists
-- -----------------------------------------------------------------------------
-- Same projection and security as 20261212000005, minus placeholders.
CREATE OR REPLACE VIEW public.marketplace_public_profiles
WITH (security_barrier = true, security_invoker = false) AS
SELECT
    wp.worker_profile_id,
    wp.user_id,
    u.full_name,
    u.full_name AS display_name,
    u.avatar_url,
    wp.branch_id,
    b.name AS branch_name,
    b.code AS branch_code,
    wp.category_id,
    c.name AS category_name,
    wp.title,
    wp.bio,
    wp.location,
    wp.working_area,
    wp.expected_rate,
    wp.years_experience,
    wp.verification_status,
    wp.rating_average,
    wp.total_reviews,
    wp.completed_jobs,
    wp.is_available,
    wp.created_at,
    wp.updated_at
FROM public.worker_profiles AS wp
JOIN public.users AS u ON u.user_id = wp.user_id
LEFT JOIN public.branches AS b ON b.branch_id = wp.branch_id
LEFT JOIN public.categories AS c ON c.category_id = wp.category_id
WHERE u.status = 'Active'
  AND COALESCE(u.account_status, 'active') = 'active'
  AND NOT (wp.title = 'Citizen Member' AND wp.expected_rate = 0 AND wp.category_id IS NULL);

-- Onboarding keeps an existing profile, so a placeholder owner who then chooses
-- the Specialist role would otherwise stay hidden.
CREATE OR REPLACE FUNCTION public.fn_claim_placeholder_worker_profile()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM public.roles WHERE role_id = NEW.role_id AND role_name = 'Worker') THEN
        UPDATE public.worker_profiles
        SET title = 'Skilled Specialist', is_available = TRUE, updated_at = NOW()
        WHERE user_id = NEW.user_id
          AND title = 'Citizen Member' AND expected_rate = 0 AND category_id IS NULL;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_claim_placeholder_worker_profile() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_claim_placeholder_worker_profile ON public.user_roles;
CREATE TRIGGER trg_claim_placeholder_worker_profile
    AFTER INSERT ON public.user_roles
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_claim_placeholder_worker_profile();

-- People who already chose the Specialist role while holding a placeholder.
UPDATE public.worker_profiles AS wp
SET title = 'Skilled Specialist', updated_at = NOW()
WHERE wp.title = 'Citizen Member' AND wp.expected_rate = 0 AND wp.category_id IS NULL
  AND EXISTS (
      SELECT 1 FROM public.user_roles ur
      JOIN public.roles r ON r.role_id = ur.role_id
      WHERE ur.user_id = wp.user_id AND r.role_name = 'Worker'
  );

-- The admin dashboard counts and global search from 20261223000001, with
-- placeholders left out of the specialist figures and hits.
CREATE OR REPLACE FUNCTION public.get_admin_dashboard_metrics(
  p_branch_ids UUID[] DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_total_customers BIGINT := 0;
  v_total_workers BIGINT := 0;
  v_verified_workers BIGINT := 0;
  v_pending_verifications BIGINT := 0;
  v_active_bookings BIGINT := 0;
  v_open_disputes BIGINT := 0;
  v_completed_volume NUMERIC := 0;
  v_pending_approvals BIGINT := 0;
  v_open_incidents BIGINT := 0;
  v_branch_breakdown JSONB := '[]'::jsonb;
BEGIN
  IF p_branch_ids IS NOT NULL AND COALESCE(array_length(p_branch_ids, 1), 0) = 0 THEN
    RETURN jsonb_build_object(
      'totalCustomers', 0,
      'totalWorkers', 0,
      'verifiedWorkers', 0,
      'pendingVerifications', 0,
      'activeBookings', 0,
      'openDisputes', 0,
      'completedPaymentsVolume', 0,
      'pendingFinancialApprovals', 0,
      'openSecurityIncidents', 0,
      'branchBreakdown', '[]'::jsonb
    );
  END IF;

  IF p_branch_ids IS NULL THEN
    SELECT COUNT(*) INTO v_total_customers
    FROM public.customer_profiles;
  ELSE
    SELECT COUNT(DISTINCT cp.user_id) INTO v_total_customers
    FROM public.customer_profiles cp
    INNER JOIN public.service_requests sr ON sr.client_id = cp.user_id
    WHERE sr.branch_id = ANY(p_branch_ids);
  END IF;

  SELECT
    COUNT(*),
    COUNT(*) FILTER (WHERE wp.verification_status = 'Verified')
  INTO v_total_workers, v_verified_workers
  FROM public.worker_profiles wp
  WHERE (p_branch_ids IS NULL OR wp.branch_id = ANY(p_branch_ids))
    AND NOT (wp.title = 'Citizen Member' AND wp.expected_rate = 0 AND wp.category_id IS NULL);

  SELECT COUNT(*) INTO v_pending_verifications
  FROM public.verifications v
  INNER JOIN public.worker_profiles wp ON wp.worker_profile_id = v.worker_profile_id
  WHERE v.status = 'Pending'
    AND (p_branch_ids IS NULL OR wp.branch_id = ANY(p_branch_ids));

  SELECT COUNT(*) INTO v_active_bookings
  FROM public.service_requests sr
  LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
  WHERE sr.status IN ('Requested', 'Accepted', 'In Progress')
    AND (p_branch_ids IS NULL OR COALESCE(sr.branch_id, wp.branch_id) = ANY(p_branch_ids));

  SELECT COUNT(*) INTO v_open_disputes
  FROM public.disputes d
  INNER JOIN public.complaints c ON c.complaint_id = d.complaint_id
  WHERE d.status = 'Investigating'
    AND (p_branch_ids IS NULL OR c.branch_id = ANY(p_branch_ids));

  SELECT COALESCE(SUM(p.total_amount), 0) INTO v_completed_volume
  FROM public.payments p
  WHERE p.status = 'Completed'
    AND (p_branch_ids IS NULL OR p.branch_id = ANY(p_branch_ids));

  SELECT COUNT(*) INTO v_pending_approvals
  FROM public.maker_checker_approvals mca
  WHERE mca.status = 'Pending'
    AND (p_branch_ids IS NULL OR mca.branch_id = ANY(p_branch_ids));

  SELECT COUNT(*) INTO v_open_incidents
  FROM public.security_incidents si
  WHERE si.status IN ('Open', 'Investigating');

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'branch_id', b.branch_id,
        'code', b.code,
        'name', b.name,
        'activeBookings', COALESCE(bk.cnt, 0),
        'workersCount', COALESCE(wk.cnt, 0),
        'volumeBdt', COALESCE(py.vol, 0)
      )
      ORDER BY b.name ASC
    ),
    '[]'::jsonb
  ) INTO v_branch_breakdown
  FROM public.branches b
  LEFT JOIN (
    SELECT wp.branch_id, COUNT(*) AS cnt
    FROM public.worker_profiles wp
    WHERE wp.branch_id IS NOT NULL
      AND NOT (wp.title = 'Citizen Member' AND wp.expected_rate = 0 AND wp.category_id IS NULL)
    GROUP BY wp.branch_id
  ) wk ON wk.branch_id = b.branch_id
  LEFT JOIN (
    SELECT COALESCE(sr.branch_id, wp.branch_id) AS eff_branch_id, COUNT(*) AS cnt
    FROM public.service_requests sr
    LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    WHERE sr.status IN ('Requested', 'Accepted', 'In Progress')
      AND COALESCE(sr.branch_id, wp.branch_id) IS NOT NULL
    GROUP BY COALESCE(sr.branch_id, wp.branch_id)
  ) bk ON bk.eff_branch_id = b.branch_id
  LEFT JOIN (
    SELECT p.branch_id, COALESCE(SUM(p.total_amount), 0) AS vol
    FROM public.payments p
    WHERE p.status = 'Completed' AND p.branch_id IS NOT NULL
    GROUP BY p.branch_id
  ) py ON py.branch_id = b.branch_id
  WHERE p_branch_ids IS NULL OR b.branch_id = ANY(p_branch_ids);

  RETURN jsonb_build_object(
    'totalCustomers', v_total_customers,
    'totalWorkers', v_total_workers,
    'verifiedWorkers', v_verified_workers,
    'pendingVerifications', v_pending_verifications,
    'activeBookings', v_active_bookings,
    'openDisputes', v_open_disputes,
    'completedPaymentsVolume', v_completed_volume,
    'pendingFinancialApprovals', v_pending_approvals,
    'openSecurityIncidents', v_open_incidents,
    'branchBreakdown', v_branch_breakdown
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_admin_dashboard_metrics(UUID[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_admin_dashboard_metrics(UUID[]) TO service_role;

CREATE OR REPLACE FUNCTION public.admin_global_search(
  p_query TEXT,
  p_branch_ids UUID[] DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_q TEXT := lower(trim(COALESCE(p_query, '')));
  v_like TEXT;
  v_hits JSONB := '[]'::jsonb;
BEGIN
  IF length(v_q) = 0 THEN
    RETURN '[]'::jsonb;
  END IF;

  IF p_branch_ids IS NOT NULL AND COALESCE(array_length(p_branch_ids, 1), 0) = 0 THEN
    RETURN '[]'::jsonb;
  END IF;

  v_like := '%' || replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_') || '%';

  WITH customer_hits AS (
    SELECT
      'customer'::text AS type,
      u.user_id::text AS id,
      u.full_name AS title,
      (CASE WHEN cp.customer_type = 'Business' THEN 'Business Client' ELSE cp.customer_type END)
        || ' • ' || COALESCE(u.email, u.user_id::text) AS subtitle,
      '/customers?q=' || u.user_id::text AS href,
      1 AS sort_group
    FROM public.customer_profiles cp
    INNER JOIN public.users u ON u.user_id = cp.user_id
    WHERE (
      lower(u.full_name) LIKE v_like ESCAPE '\'
      OR lower(COALESCE(u.email, '')) LIKE v_like ESCAPE '\'
      OR lower(COALESCE(u.phone, '')) LIKE v_like ESCAPE '\'
      OR lower(COALESCE(cp.company_name, '')) LIKE v_like ESCAPE '\'
      OR lower(u.user_id::text) LIKE v_like ESCAPE '\'
    )
      AND (
        p_branch_ids IS NULL
        OR EXISTS (
          SELECT 1 FROM public.service_requests sr
          WHERE sr.client_id = cp.user_id AND sr.branch_id = ANY(p_branch_ids)
        )
      )
    ORDER BY cp.created_at DESC
    LIMIT 4
  ),
  worker_hits AS (
    SELECT
      'worker'::text AS type,
      wp.worker_profile_id::text AS id,
      u.full_name AS title,
      wp.title || ' • ' || COALESCE(b.name, 'Unassigned') AS subtitle,
      '/workers?q=' || wp.worker_profile_id::text AS href,
      2 AS sort_group
    FROM public.worker_profiles wp
    INNER JOIN public.users u ON u.user_id = wp.user_id
    LEFT JOIN public.branches b ON b.branch_id = wp.branch_id
    WHERE (p_branch_ids IS NULL OR wp.branch_id = ANY(p_branch_ids))
      AND NOT (wp.title = 'Citizen Member' AND wp.expected_rate = 0 AND wp.category_id IS NULL)
      AND (
        lower(u.full_name) LIKE v_like ESCAPE '\'
        OR lower(wp.title) LIKE v_like ESCAPE '\'
        OR lower(wp.location) LIKE v_like ESCAPE '\'
        OR lower(wp.worker_profile_id::text) LIKE v_like ESCAPE '\'
        OR EXISTS (
          SELECT 1 FROM public.worker_skills ws
          INNER JOIN public.skills s ON s.skill_id = ws.skill_id
          WHERE ws.worker_profile_id = wp.worker_profile_id
            AND lower(s.name) LIKE v_like ESCAPE '\'
        )
      )
    ORDER BY wp.created_at DESC
    LIMIT 4
  ),
  booking_hits AS (
    SELECT
      'booking'::text AS type,
      sr.service_request_id::text AS id,
      'Booking ' || left(sr.service_request_id::text, 8) AS title,
      COALESCE(cu.full_name, 'Client') || ' -> ' || COALESCE(wu.full_name, 'Assigned Specialist') || ' (' || sr.status || ')' AS subtitle,
      '/bookings?id=' || sr.service_request_id::text AS href,
      3 AS sort_group
    FROM public.service_requests sr
    LEFT JOIN public.users cu ON cu.user_id = sr.client_id
    LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    LEFT JOIN public.users wu ON wu.user_id = wp.user_id
    WHERE (p_branch_ids IS NULL OR COALESCE(sr.branch_id, wp.branch_id) = ANY(p_branch_ids))
      AND (
        lower(sr.service_request_id::text) LIKE v_like ESCAPE '\'
        OR lower(COALESCE(cu.full_name, '')) LIKE v_like ESCAPE '\'
      )
    ORDER BY sr.created_at DESC
    LIMIT 4
  ),
  branch_hits AS (
    SELECT
      'branch'::text AS type,
      b.branch_id::text AS id,
      b.name AS title,
      'Branch Code: ' || b.code AS subtitle,
      '/branches'::text AS href,
      4 AS sort_group
    FROM public.branches b
    WHERE (p_branch_ids IS NULL OR b.branch_id = ANY(p_branch_ids))
      AND (
        lower(b.name) LIKE v_like ESCAPE '\'
        OR lower(b.code) LIKE v_like ESCAPE '\'
      )
    ORDER BY b.name ASC
    LIMIT 4
  ),
  combined AS (
    SELECT * FROM customer_hits
    UNION ALL
    SELECT * FROM worker_hits
    UNION ALL
    SELECT * FROM booking_hits
    UNION ALL
    SELECT * FROM branch_hits
    LIMIT 12
  )
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'type', c.type,
        'id', c.id,
        'title', c.title,
        'subtitle', c.subtitle,
        'href', c.href
      )
      ORDER BY c.sort_group ASC
    ),
    '[]'::jsonb
  ) INTO v_hits
  FROM combined c;

  RETURN v_hits;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_global_search(TEXT, UUID[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_global_search(TEXT, UUID[]) TO service_role;

COMMIT;
