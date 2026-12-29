-- Restore public.complete_user_onboarding_for_app in production so
-- RoleSelectionScreen works for all 4 mobile profiles (Individual Customer,
-- Business Client, Organization, and Worker / Specialist).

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
  IF v_uid IS NULL OR v_uid = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
  END IF;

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

    IF v_mode = 'organization' THEN
      UPDATE public.users
      SET active_mode = 'organization', updated_at = NOW()
      WHERE user_id = v_uid;

      -- Ensure Organization role row exists if seeded in public.roles
      INSERT INTO public.user_roles (user_id, role_id)
      SELECT v_uid, r.role_id
      FROM public.roles r
      WHERE r.role_name = 'Organization'
      LIMIT 1
      ON CONFLICT (user_id, role_id) DO NOTHING;

      RETURN v_result || jsonb_build_object(
        'active_mode', 'organization',
        'customer_type', v_customer_type
      );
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
