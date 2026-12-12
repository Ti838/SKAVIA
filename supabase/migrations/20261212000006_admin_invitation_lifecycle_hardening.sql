-- Atomic administrative invitation activation and lifecycle constraints.
-- Additive and reviewed: no existing identity or invitation rows are deleted.

BEGIN;

ALTER TABLE public.admin_invitations
    DROP CONSTRAINT IF EXISTS admin_invitations_status_check;
ALTER TABLE public.admin_invitations
    ADD CONSTRAINT admin_invitations_status_check
    CHECK (status IN (
        'Draft', 'Invited', 'Delivered', 'Opened', 'SetupInProgress',
        'PendingApproval', 'Active', 'Expired', 'Revoked', 'Suspended', 'Failed'
    ));

-- Prevent concurrent duplicate open invitations for the same normalized email.
CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_invitations_unique_open_email
    ON public.admin_invitations (lower(email))
    WHERE status IN ('Draft', 'Invited', 'Delivered', 'Opened', 'SetupInProgress', 'PendingApproval');

CREATE OR REPLACE FUNCTION public.activate_admin_invitation_atomic(
    p_invitation_id UUID,
    p_user_id TEXT,
    p_email TEXT,
    p_full_name VARCHAR
)
RETURNS TABLE (
    invitation_status VARCHAR,
    role_name VARCHAR,
    activated_user_id TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_inv public.admin_invitations%ROWTYPE;
    v_role_id UUID;
    v_now TIMESTAMPTZ := NOW();
    v_target_status VARCHAR(30);
BEGIN
    SELECT * INTO v_inv
    FROM public.admin_invitations
    WHERE invitation_id = p_invitation_id
    FOR UPDATE;

    IF NOT FOUND
       OR v_inv.status NOT IN ('SetupInProgress', 'Opened', 'Invited', 'Delivered', 'Draft', 'Failed')
       OR v_inv.expires_at <= v_now
       OR v_inv.revoked_at IS NOT NULL THEN
        RAISE EXCEPTION 'Invitation is invalid, expired, revoked, or already used';
    END IF;

    IF lower(trim(v_inv.email)) <> lower(trim(p_email)) THEN
        RAISE EXCEPTION 'Verified account email does not match the invitation';
    END IF;

    SELECT role_id INTO v_role_id
    FROM public.roles
    WHERE role_name = v_inv.role_name;
    IF v_role_id IS NULL THEN
        RAISE EXCEPTION 'Invited administrative role is not configured';
    END IF;

    IF v_inv.role_name = 'Branch Manager'
       AND cardinality(v_inv.assigned_branch_ids) <> 1 THEN
        RAISE EXCEPTION 'Branch Manager invitation must assign exactly one branch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM unnest(v_inv.assigned_branch_ids) AS bid
        LEFT JOIN public.branches b ON b.branch_id = bid
        WHERE b.branch_id IS NULL OR b.is_active IS NOT TRUE
    ) THEN
        RAISE EXCEPTION 'Invitation contains an inactive or missing branch';
    END IF;

    v_target_status := CASE WHEN v_inv.require_approval THEN 'PendingApproval' ELSE 'Active' END;

    INSERT INTO public.users (
        user_id, full_name, email, status, account_status,
        verification_status, active_mode
    )
    VALUES (
        p_user_id, trim(p_full_name), lower(trim(p_email)),
        CASE WHEN v_target_status = 'Active' THEN 'Active' ELSE 'Inactive' END,
        CASE WHEN v_target_status = 'Active' THEN 'active' ELSE 'pending_approval' END,
        'Verified', 'admin'
    )
    ON CONFLICT (user_id) DO UPDATE
    SET full_name = EXCLUDED.full_name,
        email = EXCLUDED.email,
        status = CASE WHEN v_target_status = 'Active' THEN 'Active' ELSE public.users.status END,
        account_status = CASE WHEN v_target_status = 'Active' THEN 'active' ELSE public.users.account_status END,
        verification_status = 'Verified',
        active_mode = 'admin';

    INSERT INTO public.user_roles (user_id, role_id)
    VALUES (p_user_id, v_role_id)
    ON CONFLICT (user_id, role_id) DO NOTHING;

    INSERT INTO public.admin_profiles (
        user_id, mfa_enforced, permission_version, is_primary_super_admin
    )
    VALUES (p_user_id, TRUE, 1, FALSE)
    ON CONFLICT (user_id) DO UPDATE
    SET mfa_enforced = TRUE,
        permission_version = public.admin_profiles.permission_version + 1,
        is_primary_super_admin = FALSE;

    DELETE FROM public.admin_branch_assignments
    WHERE user_id = p_user_id;

    INSERT INTO public.admin_branch_assignments (
        user_id, branch_id, is_primary, is_active, assigned_by
    )
    SELECT p_user_id, bid, ROW_NUMBER() OVER () = 1, TRUE, v_inv.invited_by
    FROM unnest(v_inv.assigned_branch_ids) AS bid;

    DELETE FROM public.admin_workspace_assignments
    WHERE user_id = p_user_id;

    INSERT INTO public.admin_workspace_assignments (
        user_id, workspace_key, is_default, is_active, assigned_by
    )
    SELECT p_user_id, workspace_key, workspace_key = v_inv.default_workspace_key,
           TRUE, v_inv.invited_by
    FROM unnest(v_inv.assigned_workspace_keys) AS workspace_key;

    DELETE FROM public.user_permission_overrides
    WHERE user_id = p_user_id
      AND reason = 'Invited profile (' || p_invitation_id::TEXT || ')';

    INSERT INTO public.user_permission_overrides (
        user_id, permission_key, effect, reason, granted_by
    )
    SELECT p_user_id,
           item->>'permissionKey',
           item->>'effect',
           'Invited profile (' || p_invitation_id::TEXT || ')',
           v_inv.invited_by
    FROM jsonb_array_elements(v_inv.permission_profile) AS item
    WHERE item->>'effect' IN ('ALLOW', 'DENY')
      AND item->>'permissionKey' IS NOT NULL;

    UPDATE public.admin_invitations
    SET status = v_target_status,
        activated_user_id = p_user_id,
        activated_at = CASE WHEN v_target_status = 'Active' THEN v_now ELSE NULL END,
        setup_started_at = COALESCE(setup_started_at, v_now),
        updated_at = v_now
    WHERE invitation_id = p_invitation_id;

    INSERT INTO public.audit_logs (
        user_id, action, entity_type, entity_id, details
    )
    VALUES (
        p_user_id,
        'admin.invitation.activated.atomic',
        'admin_invitation',
        p_invitation_id::TEXT,
        jsonb_build_object(
            'role', v_inv.role_name,
            'target_status', v_target_status,
            'branch_ids', v_inv.assigned_branch_ids
        )
    );

    RETURN QUERY
    SELECT v_target_status, v_inv.role_name, p_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.activate_admin_invitation_atomic(UUID, TEXT, TEXT, VARCHAR)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.activate_admin_invitation_atomic(UUID, TEXT, TEXT, VARCHAR)
    TO service_role;

COMMIT;
