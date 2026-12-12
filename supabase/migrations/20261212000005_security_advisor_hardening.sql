BEGIN;

-- This SECURITY DEFINER function is invoked by a PostgreSQL DDL event trigger,
-- not through the public RPC API. Remove inherited API-role EXECUTE grants.
REVOKE ALL ON FUNCTION public.rls_auto_enable()
  FROM PUBLIC, anon, authenticated;

ALTER FUNCTION public.rls_auto_enable()
  SET search_path = pg_catalog, public;

-- Pin the trigger function's lookup path even though it currently uses no
-- relation lookups, so future edits cannot inherit a caller-controlled path.
ALTER FUNCTION public.prevent_staff_permission_history_mutation()
  SET search_path = pg_catalog, public;

-- `users` stores contact and identity fields. Keep table access for the
-- authenticated app limited to display fields; backend service_role retains
-- its existing full access. The app reads a member's complete row only through
-- get_my_private_profile(), which is bound to the JWT subject.
REVOKE ALL PRIVILEGES ON TABLE public.users FROM anon, authenticated;
GRANT SELECT (user_id, full_name, avatar_url) ON TABLE public.users
  TO authenticated;
GRANT INSERT, UPDATE ON TABLE public.users TO authenticated;

DROP POLICY IF EXISTS "Users Read Access" ON public.users;
CREATE POLICY "Users Read Access" ON public.users
  FOR SELECT TO authenticated
  USING (
    user_id = (SELECT public.skavia_uid())
    OR EXISTS (
      SELECT 1 FROM public.worker_profiles AS wp
      WHERE wp.user_id = users.user_id
    )
    OR EXISTS (
      SELECT 1 FROM public.service_requests AS sr
      LEFT JOIN public.worker_profiles AS wp
        ON wp.worker_profile_id = sr.worker_profile_id
      WHERE (sr.client_id = (SELECT public.skavia_uid()) AND wp.user_id = users.user_id)
         OR (wp.user_id = (SELECT public.skavia_uid()) AND sr.client_id = users.user_id)
    )
    OR EXISTS (
      SELECT 1 FROM public.conversations AS c
      WHERE (c.participant_one = (SELECT public.skavia_uid()) AND c.participant_two = users.user_id)
         OR (c.participant_two = (SELECT public.skavia_uid()) AND c.participant_one = users.user_id)
    )
    OR EXISTS (
      SELECT 1 FROM public.reviews AS r
      WHERE r.client_id = users.user_id
    )
  );

-- Keep the public directory on a narrowly scoped projection. The view returns
-- only marketplace profile fields and never email, phone, DOB, or ID records.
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
  AND COALESCE(u.account_status, 'active') = 'active';

COMMENT ON VIEW public.marketplace_public_profiles IS
  'Public marketplace projection. SECURITY DEFINER is intentional; columns are limited to active worker profile display data and exclude account contact, identity, and authentication fields.';
REVOKE ALL ON public.marketplace_public_profiles FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT ON public.marketplace_public_profiles TO anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.get_my_private_profile()
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT to_jsonb(u)
  FROM public.users AS u
  WHERE u.user_id = public.skavia_uid()
$$;

REVOKE ALL ON FUNCTION public.get_my_private_profile() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_private_profile() TO authenticated;

-- Expose a counterpart's phone only during an accepted/in-progress booking,
-- and only when that counterpart has opted into phone sharing.
CREATE OR REPLACE FUNCTION public.get_service_request_contact_phone(
  p_service_request_id UUID
)
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT target.phone
  FROM public.service_requests AS sr
  JOIN public.worker_profiles AS wp ON wp.worker_profile_id = sr.worker_profile_id
  JOIN public.users AS client_user ON client_user.user_id = sr.client_id
  JOIN public.users AS worker_user ON worker_user.user_id = wp.user_id
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN sr.client_id = public.skavia_uid() THEN worker_user.phone
      ELSE client_user.phone
    END AS phone,
    CASE
      WHEN sr.client_id = public.skavia_uid() THEN worker_user.privacy_settings
      ELSE client_user.privacy_settings
    END AS privacy_settings
  ) AS target
  WHERE sr.service_request_id = p_service_request_id
    AND sr.status IN ('Accepted', 'In Progress')
    AND public.skavia_uid() IN (sr.client_id, wp.user_id)
    AND COALESCE(target.privacy_settings->>'share_phone_with_assigned_specialist', 'true') = 'true'
    AND NULLIF(btrim(target.phone), '') IS NOT NULL
  LIMIT 1
$$;

REVOKE ALL ON FUNCTION public.get_service_request_contact_phone(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_service_request_contact_phone(UUID) TO authenticated;

-- Membership predicates are also callable over PostgREST. Restrict arbitrary
-- identity probing while preserving their RLS use (policies pass skavia_uid()).
CREATE OR REPLACE FUNCTION public.is_project_participant(
  p_project_id UUID,
  p_user_id TEXT,
  p_leader_or_owner_only BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT (
    p_user_id = public.skavia_uid()
    OR COALESCE(auth.role(), '') = 'service_role'
    OR public.is_skavia_admin()
  ) AND (
    EXISTS (
      SELECT 1 FROM public.projects AS p
      WHERE p.project_id = p_project_id AND p.client_id = p_user_id
    )
    OR EXISTS (
      SELECT 1
      FROM public.teams AS t
      JOIN public.team_members AS tm ON tm.team_id = t.team_id
      JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
      WHERE t.project_id = p_project_id
        AND wp.user_id = p_user_id
        AND (NOT p_leader_or_owner_only OR tm.is_team_leader = TRUE)
    )
  )
$$;

CREATE OR REPLACE FUNCTION public.is_team_participant(
  p_team_id UUID,
  p_user_id TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT (
    p_user_id = public.skavia_uid()
    OR COALESCE(auth.role(), '') = 'service_role'
    OR public.is_skavia_admin()
  ) AND (
    EXISTS (
      SELECT 1
      FROM public.teams AS t
      JOIN public.projects AS p ON p.project_id = t.project_id
      WHERE t.team_id = p_team_id AND p.client_id = p_user_id
    )
    OR EXISTS (
      SELECT 1
      FROM public.team_members AS tm
      JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
      WHERE tm.team_id = p_team_id AND wp.user_id = p_user_id
    )
  )
$$;

CREATE OR REPLACE FUNCTION public.is_organization_participant(
  p_organization_id UUID,
  p_user_id TEXT,
  p_owner_only BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT (
    p_user_id = public.skavia_uid()
    OR COALESCE(auth.role(), '') = 'service_role'
    OR public.is_skavia_admin()
  ) AND (
    EXISTS (
      SELECT 1 FROM public.organization_profiles AS op
      WHERE op.organization_id = p_organization_id
        AND op.owner_user_id = p_user_id
    )
    OR (
      NOT p_owner_only
      AND EXISTS (
        SELECT 1 FROM public.organization_members AS om
        WHERE om.organization_id = p_organization_id
          AND om.user_id = p_user_id
          AND om.status = 'Active'
      )
    )
  )
$$;

CREATE OR REPLACE FUNCTION public.can_users_converse(
  p_uid_a TEXT,
  p_uid_b TEXT,
  p_service_request_id UUID DEFAULT NULL,
  p_project_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT (
    p_uid_a IS NOT NULL
    AND p_uid_b IS NOT NULL
    AND p_uid_a <> ''
    AND p_uid_b <> ''
    AND p_uid_a <> p_uid_b
    AND (
      public.skavia_uid() IN (p_uid_a, p_uid_b)
      OR COALESCE(auth.role(), '') = 'service_role'
      OR public.is_skavia_admin()
    )
  ) AND (
    (p_service_request_id IS NOT NULL AND EXISTS (
      SELECT 1
      FROM public.service_requests AS sr
      JOIN public.worker_profiles AS wp ON wp.worker_profile_id = sr.worker_profile_id
      WHERE sr.service_request_id = p_service_request_id
        AND ((sr.client_id = p_uid_a AND wp.user_id = p_uid_b)
          OR (sr.client_id = p_uid_b AND wp.user_id = p_uid_a))
    ))
    OR (p_project_id IS NOT NULL AND (
      EXISTS (
        SELECT 1
        FROM public.projects AS p
        JOIN public.teams AS t ON t.project_id = p.project_id
        JOIN public.team_members AS tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE p.project_id = p_project_id
          AND p.client_id = p_uid_a AND wp.user_id = p_uid_b
      )
      OR EXISTS (
        SELECT 1
        FROM public.projects AS p
        JOIN public.teams AS t ON t.project_id = p.project_id
        JOIN public.team_members AS tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE p.project_id = p_project_id
          AND p.client_id = p_uid_b AND wp.user_id = p_uid_a
      )
      OR (
        EXISTS (
          SELECT 1 FROM public.teams AS t
          JOIN public.team_members AS tm ON tm.team_id = t.team_id
          JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
          WHERE t.project_id = p_project_id AND wp.user_id = p_uid_a
        )
        AND EXISTS (
          SELECT 1 FROM public.teams AS t
          JOIN public.team_members AS tm ON tm.team_id = t.team_id
          JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
          WHERE t.project_id = p_project_id AND wp.user_id = p_uid_b
        )
      )
    ))
    OR (p_service_request_id IS NULL AND p_project_id IS NULL AND (
      EXISTS (
        SELECT 1
        FROM public.service_requests AS sr
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = sr.worker_profile_id
        WHERE (sr.client_id = p_uid_a AND wp.user_id = p_uid_b)
           OR (sr.client_id = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1
        FROM public.post_bids AS pb
        JOIN public.requirements AS r ON r.requirement_id = pb.requirement_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = pb.worker_profile_id
        WHERE (r.submitted_by = p_uid_a AND wp.user_id = p_uid_b)
           OR (r.submitted_by = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1
        FROM public.match_results AS mr
        JOIN public.requirements AS r ON r.requirement_id = mr.requirement_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = mr.worker_profile_id
        WHERE (r.submitted_by = p_uid_a AND wp.user_id = p_uid_b)
           OR (r.submitted_by = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1
        FROM public.projects AS p
        JOIN public.teams AS t ON t.project_id = p.project_id
        JOIN public.team_members AS tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE (p.client_id = p_uid_a AND wp.user_id = p_uid_b)
           OR (p.client_id = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1 FROM public.conversations AS c
        WHERE (c.participant_one = p_uid_a AND c.participant_two = p_uid_b)
           OR (c.participant_one = p_uid_b AND c.participant_two = p_uid_a)
      )
    ))
  )
$$;

-- SECURITY DEFINER profile RPCs accept a user id for admin/backend workflows,
-- but ordinary authenticated callers may only inspect their own profile.
CREATE OR REPLACE FUNCTION public.calculate_profile_completion(p_user_id TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_address_count INTEGER := 0;
    v_total_points INTEGER := 0;
    v_missing_fields TEXT[] := ARRAY[]::TEXT[];
    v_full_name TEXT := NULL;
    v_email TEXT := NULL;
    v_phone TEXT := NULL;
    v_avatar_url TEXT := NULL;
    v_dob DATE := NULL;
    v_emergency_phone TEXT := NULL;
BEGIN
    IF p_user_id IS NULL OR NOT (
      p_user_id = public.skavia_uid()
      OR COALESCE(auth.role(), '') = 'service_role'
      OR public.is_skavia_admin()
    ) THEN
      RAISE EXCEPTION 'Profile access denied' USING ERRCODE = '42501';
    END IF;

    SELECT full_name, email, phone, avatar_url, date_of_birth, emergency_contact_phone
    INTO v_full_name, v_email, v_phone, v_avatar_url, v_dob, v_emergency_phone
    FROM public.users WHERE user_id = p_user_id;

    IF v_full_name IS NOT NULL AND length(trim(v_full_name)) > 2 THEN v_total_points := v_total_points + 15;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Full Name'); END IF;
    IF v_email IS NOT NULL AND length(trim(v_email)) > 4 THEN v_total_points := v_total_points + 15;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Email Address'); END IF;
    IF v_phone IS NOT NULL AND length(trim(v_phone)) > 6 THEN v_total_points := v_total_points + 10;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Phone Number'); END IF;
    IF v_avatar_url IS NOT NULL THEN v_total_points := v_total_points + 10;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Profile Photo'); END IF;

    SELECT count(*) INTO v_address_count FROM public.user_addresses WHERE user_id = p_user_id;
    IF v_address_count > 0 THEN v_total_points := v_total_points + 20;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Saved Delivery Address'); END IF;
    IF v_dob IS NOT NULL THEN v_total_points := v_total_points + 15;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Date of Birth'); END IF;
    IF v_emergency_phone IS NOT NULL AND length(trim(v_emergency_phone)) > 6 THEN v_total_points := v_total_points + 15;
    ELSE v_missing_fields := array_append(v_missing_fields, 'Emergency Contact'); END IF;

    v_total_points := LEAST(100, v_total_points);
    UPDATE public.users
    SET profile_completion_percentage = v_total_points, updated_at = NOW()
    WHERE user_id = p_user_id;

    RETURN jsonb_build_object(
      'user_id', p_user_id,
      'completion_percentage', v_total_points,
      'missing_fields', to_jsonb(v_missing_fields),
      'is_profile_complete', (v_total_points >= 80)
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.check_feature_eligibility(
    p_user_id TEXT,
    p_feature_name TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_address_count INTEGER := 0;
    v_is_eligible BOOLEAN := false;
    v_reasons TEXT[] := ARRAY[]::TEXT[];
    v_account_status TEXT := 'active';
    v_phone TEXT := NULL;
BEGIN
    IF p_user_id IS NULL OR NOT (
      p_user_id = public.skavia_uid()
      OR COALESCE(auth.role(), '') = 'service_role'
      OR public.is_skavia_admin()
    ) THEN
      RAISE EXCEPTION 'Profile access denied' USING ERRCODE = '42501';
    END IF;

    SELECT account_status, phone INTO v_account_status, v_phone
    FROM public.users WHERE user_id = p_user_id;
    IF v_account_status IN ('suspended', 'deactivated', 'deleted') THEN
      RETURN jsonb_build_object('eligible', false, 'reason', 'Account is suspended or deactivated');
    END IF;
    IF p_feature_name = 'book_service' THEN
      SELECT count(*) INTO v_address_count FROM public.user_addresses WHERE user_id = p_user_id;
      IF v_address_count = 0 THEN v_reasons := array_append(v_reasons, 'A saved service address is required before booking.'); END IF;
      IF v_phone IS NULL OR length(trim(v_phone)) < 6 THEN v_reasons := array_append(v_reasons, 'A contact phone number is required for booking dispatch.'); END IF;
      v_is_eligible := array_length(v_reasons, 1) IS NULL;
    ELSE
      v_is_eligible := true;
    END IF;
    RETURN jsonb_build_object('eligible', v_is_eligible, 'feature', p_feature_name, 'reasons', to_jsonb(v_reasons));
END;
$$;

NOTIFY pgrst, 'reload schema';

COMMIT;
