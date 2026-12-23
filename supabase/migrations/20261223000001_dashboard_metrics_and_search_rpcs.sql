-- ==============================================================================
-- MIGRATION 40: DASHBOARD METRICS AGGREGATION & GLOBAL SEARCH RPCS + INDEXES
-- Additive, RLS-safe, service_role-only admin analytics & search optimization.
-- ==============================================================================

-- 1. Targeted composite indexes for dashboard aggregations & branch-scoped queries
CREATE INDEX IF NOT EXISTS idx_payments_status_branch
  ON public.payments(status, branch_id);

CREATE INDEX IF NOT EXISTS idx_service_requests_branch_status
  ON public.service_requests(branch_id, status);

CREATE INDEX IF NOT EXISTS idx_maker_checker_approvals_status_branch
  ON public.maker_checker_approvals(status, branch_id);

CREATE INDEX IF NOT EXISTS idx_verifications_status_created
  ON public.verifications(status, created_at DESC);

-- 2. Single-round-trip DB aggregation for Admin Dashboard Metrics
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
  WHERE p_branch_ids IS NULL OR wp.branch_id = ANY(p_branch_ids);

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

-- 3. Targeted single-round-trip Admin Global Search RPC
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
