-- Allow Business Client and Organization users to open a direct 1-to-1
-- conversation with the SKAVIA Company Desk (active Company Admin, falling
-- back to primary Super Admin) without exposing admin_profiles tables.

CREATE OR REPLACE FUNCTION public.open_company_desk_conversation()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_uid TEXT := public.skavia_uid();
  v_company_uid TEXT;
  v_conv_id UUID;
BEGIN
  IF v_uid IS NULL OR v_uid = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
  END IF;

  -- Prefer an active Company Admin other than the caller
  SELECT ur.user_id INTO v_company_uid
  FROM public.user_roles ur
  JOIN public.roles r ON r.role_id = ur.role_id
  JOIN public.users u ON u.user_id = ur.user_id
  WHERE r.role_name = 'Company Admin'
    AND u.account_status = 'active'
    AND ur.user_id <> v_uid
  ORDER BY ur.assigned_at ASC
  LIMIT 1;

  -- Fallback to primary Super Admin
  IF v_company_uid IS NULL THEN
    SELECT ap.user_id INTO v_company_uid
    FROM public.admin_profiles ap
    JOIN public.users u ON u.user_id = ap.user_id
    WHERE ap.is_primary_super_admin = true
      AND u.account_status = 'active'
      AND ap.user_id <> v_uid
    LIMIT 1;
  END IF;

  IF v_company_uid IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'SKAVIA Company Desk is currently unavailable.');
  END IF;

  -- Reuse single canonical 1-to-1 conversation
  SELECT c.conversation_id INTO v_conv_id
  FROM public.conversations c
  WHERE c.project_id IS NULL
    AND LEAST(c.participant_one, c.participant_two) = LEAST(v_uid, v_company_uid)
    AND GREATEST(c.participant_one, c.participant_two) = GREATEST(v_uid, v_company_uid)
  LIMIT 1;

  IF v_conv_id IS NULL THEN
    INSERT INTO public.conversations (
      participant_one,
      participant_two,
      last_message_at,
      created_at
    ) VALUES (
      v_uid,
      v_company_uid,
      NOW(),
      NOW()
    )
    RETURNING conversation_id INTO v_conv_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'conversation_id', v_conv_id,
    'company_user_id', v_company_uid,
    'company_name', 'SKAVIA Company Desk'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.open_company_desk_conversation()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.open_company_desk_conversation()
  TO authenticated;
