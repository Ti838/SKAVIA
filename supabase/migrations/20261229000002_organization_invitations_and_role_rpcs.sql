-- ==============================================================================
-- MIGRATION: ORGANIZATION INVITATIONS, ROLE MANAGEMENT & OWNERSHIP TRANSFER RPCS
-- Additive migration for complete Organization membership lifecycle.
-- ==============================================================================

-- 1. Organization Invitations Table (Expiring, Single-Use SHA-256 Token)
CREATE TABLE IF NOT EXISTS public.organization_invitations (
    invitation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES public.organization_profiles(organization_id) ON DELETE CASCADE,
    invitee_email VARCHAR(150) NOT NULL,
    invitee_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    org_role VARCHAR(30) NOT NULL DEFAULT 'Member' CHECK (org_role IN ('Admin', 'Manager', 'Member')),
    token_hash TEXT NOT NULL UNIQUE,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending' CHECK (
        status IN ('Pending', 'Accepted', 'Rejected', 'Cancelled', 'Revoked', 'Expired')
    ),
    invited_by TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days'),
    responded_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_org_invitations_org_status
    ON public.organization_invitations(organization_id, status);
CREATE INDEX IF NOT EXISTS idx_org_invitations_invitee_email
    ON public.organization_invitations(lower(invitee_email));
CREATE INDEX IF NOT EXISTS idx_org_invitations_invitee_uid
    ON public.organization_invitations(invitee_user_id);

ALTER TABLE public.organization_invitations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Org Invitations Read" ON public.organization_invitations;
CREATE POLICY "Org Invitations Read" ON public.organization_invitations
    FOR SELECT TO authenticated
    USING (
        invitee_user_id = (SELECT public.skavia_uid())
        OR EXISTS (
            SELECT 1 FROM public.users u
            WHERE u.user_id = (SELECT public.skavia_uid())
              AND lower(u.email) = lower(organization_invitations.invitee_email)
        )
        OR EXISTS (
            SELECT 1 FROM public.organization_profiles op
            WHERE op.organization_id = organization_invitations.organization_id
              AND op.is_active = TRUE
              AND (
                  op.owner_user_id = (SELECT public.skavia_uid())
                  OR EXISTS (
                      SELECT 1 FROM public.organization_members om
                      WHERE om.organization_id = op.organization_id
                        AND om.user_id = (SELECT public.skavia_uid())
                        AND om.status = 'Active'
                        AND om.org_role IN ('Owner', 'Admin')
                  )
              )
        )
    );

DROP POLICY IF EXISTS "Org Invitations No Direct Write" ON public.organization_invitations;
CREATE POLICY "Org Invitations No Direct Write" ON public.organization_invitations
    FOR ALL TO anon, authenticated
    USING (false)
    WITH CHECK (false);

-- Helper: returns TRUE if caller is Owner or Active Admin on an active org
CREATE OR REPLACE FUNCTION public.is_organization_admin_or_owner(
    p_organization_id UUID,
    p_user_id TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.organization_profiles op
        WHERE op.organization_id = p_organization_id
          AND op.is_active = TRUE
          AND (
              op.owner_user_id = p_user_id
              OR EXISTS (
                  SELECT 1 FROM public.organization_members om
                  WHERE om.organization_id = op.organization_id
                    AND om.user_id = p_user_id
                    AND om.status = 'Active'
                    AND om.org_role IN ('Owner', 'Admin')
              )
          )
    );
$$;
REVOKE ALL ON FUNCTION public.is_organization_admin_or_owner(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_organization_admin_or_owner(UUID, TEXT) TO authenticated, service_role;

-- 2. Invite Organization Member RPC
CREATE OR REPLACE FUNCTION public.invite_organization_member(
    p_organization_id UUID,
    p_invitee_email TEXT,
    p_org_role VARCHAR(30) DEFAULT 'Member'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, extensions
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_clean_email TEXT := lower(trim(COALESCE(p_invitee_email, '')));
    v_role TEXT := COALESCE(NULLIF(trim(p_org_role), ''), 'Member');
    v_org_name TEXT;
    v_invitee_uid TEXT;
    v_raw_token TEXT;
    v_token_hash TEXT;
    v_inv_id UUID;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF v_clean_email = '' OR v_clean_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
        RETURN jsonb_build_object('success', false, 'error', 'A valid invitee email is required.');
    END IF;
    IF v_role NOT IN ('Admin', 'Manager', 'Member') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invited role must be Admin, Manager, or Member.');
    END IF;
    IF NOT public.is_organization_admin_or_owner(p_organization_id, v_uid) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only organization Owners and Admins can invite members.');
    END IF;

    SELECT name INTO v_org_name FROM public.organization_profiles WHERE organization_id = p_organization_id;

    SELECT user_id INTO v_invitee_uid
    FROM public.users
    WHERE lower(email) = v_clean_email
    LIMIT 1;

    IF v_invitee_uid IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.organization_members om
        WHERE om.organization_id = p_organization_id
          AND om.user_id = v_invitee_uid
          AND om.status = 'Active'
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'This user is already an active member of the organization.');
    END IF;

    -- Cancel prior pending invites for the same email in this org
    UPDATE public.organization_invitations
    SET status = 'Cancelled', updated_at = NOW()
    WHERE organization_id = p_organization_id
      AND lower(invitee_email) = v_clean_email
      AND status = 'Pending';

    v_raw_token := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
    v_token_hash := encode(extensions.digest(v_raw_token, 'sha256'), 'hex');

    INSERT INTO public.organization_invitations (
        organization_id, invitee_email, invitee_user_id, org_role, token_hash, invited_by
    )
    VALUES (
        p_organization_id, v_clean_email, v_invitee_uid, v_role, v_token_hash, v_uid
    )
    RETURNING invitation_id INTO v_inv_id;

    IF v_invitee_uid IS NOT NULL THEN
        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (
            v_invitee_uid,
            'Organization Invitation',
            format('You were invited to join %s as %s.', COALESCE(v_org_name, 'an Organization'), v_role),
            'organization_invitation',
            v_inv_id::text
        );
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'invitation_id', v_inv_id,
        'invitee_email', v_clean_email,
        'org_role', v_role,
        'token', v_raw_token
    );
END;
$$;
REVOKE ALL ON FUNCTION public.invite_organization_member(UUID, TEXT, VARCHAR) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.invite_organization_member(UUID, TEXT, VARCHAR) TO authenticated;

-- 3. Respond to Organization Invitation (Accept / Reject)
CREATE OR REPLACE FUNCTION public.respond_organization_invitation(
    p_invitation_id UUID,
    p_action VARCHAR(20),
    p_token TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, extensions
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_user_email TEXT;
    v_inv public.organization_invitations%ROWTYPE;
    v_action TEXT := lower(trim(COALESCE(p_action, '')));
    v_org_name TEXT;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF v_action NOT IN ('accept', 'reject') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Action must be accept or reject.');
    END IF;

    SELECT lower(email) INTO v_user_email FROM public.users WHERE user_id = v_uid;

    SELECT * INTO v_inv
    FROM public.organization_invitations
    WHERE invitation_id = p_invitation_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invitation not found.');
    END IF;
    IF v_inv.status <> 'Pending' THEN
        RETURN jsonb_build_object('success', false, 'error', format('Invitation is already %s.', v_inv.status));
    END IF;
    IF v_inv.expires_at <= NOW() THEN
        UPDATE public.organization_invitations SET status = 'Expired', updated_at = NOW()
        WHERE invitation_id = p_invitation_id;
        RETURN jsonb_build_object('success', false, 'error', 'Invitation has expired.');
    END IF;

    IF p_token IS NOT NULL AND trim(p_token) <> '' THEN
        IF encode(extensions.digest(trim(p_token), 'sha256'), 'hex') <> v_inv.token_hash THEN
            RETURN jsonb_build_object('success', false, 'error', 'Invalid invitation token.');
        END IF;
    END IF;

    IF v_inv.invitee_user_id IS DISTINCT FROM v_uid AND lower(v_inv.invitee_email) IS DISTINCT FROM v_user_email THEN
        RETURN jsonb_build_object('success', false, 'error', 'This invitation belongs to a different account.');
    END IF;

    SELECT name INTO v_org_name FROM public.organization_profiles WHERE organization_id = v_inv.organization_id;

    IF v_action = 'accept' THEN
        INSERT INTO public.organization_members (organization_id, user_id, org_role, invited_by, status)
        VALUES (v_inv.organization_id, v_uid, v_inv.org_role, v_inv.invited_by, 'Active')
        ON CONFLICT (organization_id, user_id) DO UPDATE
        SET org_role = EXCLUDED.org_role,
            status = 'Active',
            invited_by = EXCLUDED.invited_by;

        UPDATE public.organization_invitations
        SET status = 'Accepted', invitee_user_id = v_uid, responded_at = NOW(), updated_at = NOW()
        WHERE invitation_id = p_invitation_id;

        INSERT INTO public.customer_profiles (user_id, organization_id, customer_type, company_name)
        VALUES (v_uid, v_inv.organization_id, 'Organization', v_org_name)
        ON CONFLICT (user_id) DO UPDATE
        SET organization_id = COALESCE(public.customer_profiles.organization_id, v_inv.organization_id),
            customer_type = CASE
                WHEN public.customer_profiles.customer_type = 'Individual' THEN 'Organization'
                ELSE public.customer_profiles.customer_type
            END;

        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (
            v_inv.invited_by,
            'Invitation Accepted',
            format('%s accepted your invitation to %s.', COALESCE(v_user_email, 'A member'), COALESCE(v_org_name, 'the organization')),
            'organization_membership',
            v_inv.organization_id::text
        );
    ELSE
        UPDATE public.organization_invitations
        SET status = 'Rejected', invitee_user_id = v_uid, responded_at = NOW(), updated_at = NOW()
        WHERE invitation_id = p_invitation_id;

        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (
            v_inv.invited_by,
            'Invitation Declined',
            format('%s declined your invitation to %s.', COALESCE(v_user_email, 'A user'), COALESCE(v_org_name, 'the organization')),
            'organization_membership',
            v_inv.organization_id::text
        );
    END IF;

    RETURN jsonb_build_object('success', true, 'status', CASE WHEN v_action = 'accept' THEN 'Accepted' ELSE 'Rejected' END);
END;
$$;
REVOKE ALL ON FUNCTION public.respond_organization_invitation(UUID, VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.respond_organization_invitation(UUID, VARCHAR, TEXT) TO authenticated;

-- 4. Manage Organization Invitation (Cancel / Revoke / Resend)
CREATE OR REPLACE FUNCTION public.manage_organization_invitation(
    p_invitation_id UUID,
    p_action VARCHAR(20)
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, extensions
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_inv public.organization_invitations%ROWTYPE;
    v_action TEXT := lower(trim(COALESCE(p_action, '')));
    v_raw_token TEXT;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    SELECT * INTO v_inv FROM public.organization_invitations WHERE invitation_id = p_invitation_id FOR UPDATE;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invitation not found.');
    END IF;
    IF NOT public.is_organization_admin_or_owner(v_inv.organization_id, v_uid) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Not authorized to manage this invitation.');
    END IF;

    IF v_action IN ('cancel', 'revoke') THEN
        UPDATE public.organization_invitations
        SET status = CASE WHEN v_action = 'revoke' THEN 'Revoked' ELSE 'Cancelled' END,
            updated_at = NOW()
        WHERE invitation_id = p_invitation_id AND status = 'Pending';
        RETURN jsonb_build_object('success', true);
    ELSIF v_action = 'resend' THEN
        v_raw_token := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
        UPDATE public.organization_invitations
        SET status = 'Pending',
            token_hash = encode(extensions.digest(v_raw_token, 'sha256'), 'hex'),
            expires_at = NOW() + INTERVAL '7 days',
            updated_at = NOW()
        WHERE invitation_id = p_invitation_id;
        RETURN jsonb_build_object('success', true, 'token', v_raw_token);
    END IF;

    RETURN jsonb_build_object('success', false, 'error', 'Unsupported action.');
END;
$$;
REVOKE ALL ON FUNCTION public.manage_organization_invitation(UUID, VARCHAR) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.manage_organization_invitation(UUID, VARCHAR) TO authenticated;

-- 5. Change Organization Member Role (Prevents Owner Escalation & Protects Owner)
CREATE OR REPLACE FUNCTION public.change_organization_member_role(
    p_organization_id UUID,
    p_member_id UUID,
    p_new_role VARCHAR(30)
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_target public.organization_members%ROWTYPE;
    v_is_owner BOOLEAN;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF p_new_role NOT IN ('Admin', 'Manager', 'Member') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Role must be Admin, Manager, or Member.');
    END IF;
    IF NOT public.is_organization_admin_or_owner(p_organization_id, v_uid) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Not authorized to change roles.');
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.organization_profiles
        WHERE organization_id = p_organization_id AND owner_user_id = v_uid AND is_active = TRUE
    ) INTO v_is_owner;

    SELECT * INTO v_target
    FROM public.organization_members
    WHERE member_id = p_member_id AND organization_id = p_organization_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Member not found.');
    END IF;
    IF v_target.org_role = 'Owner' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Use ownership transfer to change the Owner.');
    END IF;
    IF NOT v_is_owner AND (v_target.org_role = 'Admin' OR p_new_role = 'Admin') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the Owner can assign or modify Admin roles.');
    END IF;

    UPDATE public.organization_members
    SET org_role = p_new_role
    WHERE member_id = p_member_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        v_target.user_id,
        'Organization Role Updated',
        format('Your organization role was updated to %s.', p_new_role),
        'organization_membership',
        p_organization_id::text
    );

    RETURN jsonb_build_object('success', true, 'org_role', p_new_role);
END;
$$;
REVOKE ALL ON FUNCTION public.change_organization_member_role(UUID, UUID, VARCHAR) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.change_organization_member_role(UUID, UUID, VARCHAR) TO authenticated;

-- 6. Remove Organization Member (or Self-Leave, Protecting Final Owner)
CREATE OR REPLACE FUNCTION public.remove_organization_member(
    p_organization_id UUID,
    p_member_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_target public.organization_members%ROWTYPE;
    v_is_owner BOOLEAN;
    v_is_admin BOOLEAN;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT * INTO v_target
    FROM public.organization_members
    WHERE member_id = p_member_id AND organization_id = p_organization_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Member not found.');
    END IF;
    IF v_target.org_role = 'Owner' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Cannot remove the Organization Owner. Transfer ownership first.');
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.organization_profiles
        WHERE organization_id = p_organization_id AND owner_user_id = v_uid AND is_active = TRUE
    ) INTO v_is_owner;
    v_is_admin := public.is_organization_admin_or_owner(p_organization_id, v_uid);

    IF v_target.user_id <> v_uid AND NOT v_is_owner THEN
        IF NOT v_is_admin OR v_target.org_role = 'Admin' THEN
            RETURN jsonb_build_object('success', false, 'error', 'Not authorized to remove this member.');
        END IF;
    END IF;

    DELETE FROM public.organization_members WHERE member_id = p_member_id;

    IF v_target.user_id <> v_uid THEN
        INSERT INTO public.notifications (user_id, title, body, type, reference_id)
        VALUES (
            v_target.user_id,
            'Removed from Organization',
            'Your membership in the organization has been removed.',
            'organization_membership',
            p_organization_id::text
        );
    END IF;

    RETURN jsonb_build_object('success', true);
END;
$$;
REVOKE ALL ON FUNCTION public.remove_organization_member(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.remove_organization_member(UUID, UUID) TO authenticated;

-- 7. Transfer Organization Ownership
CREATE OR REPLACE FUNCTION public.transfer_organization_ownership(
    p_organization_id UUID,
    p_new_owner_user_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_org public.organization_profiles%ROWTYPE;
    v_target_member public.organization_members%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT * INTO v_org
    FROM public.organization_profiles
    WHERE organization_id = p_organization_id AND is_active = TRUE
    FOR UPDATE;

    IF NOT FOUND OR v_org.owner_user_id <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the current active Owner can transfer ownership.');
    END IF;
    IF p_new_owner_user_id = v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'You are already the Owner.');
    END IF;

    SELECT * INTO v_target_member
    FROM public.organization_members
    WHERE organization_id = p_organization_id
      AND user_id = p_new_owner_user_id
      AND status = 'Active'
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'New owner must be an active member of the organization.');
    END IF;

    UPDATE public.organization_members
    SET org_role = 'Owner'
    WHERE member_id = v_target_member.member_id;

    UPDATE public.organization_profiles
    SET owner_user_id = p_new_owner_user_id, updated_at = NOW()
    WHERE organization_id = p_organization_id;

    UPDATE public.organization_members
    SET org_role = 'Admin'
    WHERE organization_id = p_organization_id AND user_id = v_uid;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        p_new_owner_user_id,
        'Organization Ownership Transferred',
        format('You are now the Owner of %s.', v_org.name),
        'organization_membership',
        p_organization_id::text
    );

    RETURN jsonb_build_object('success', true, 'new_owner_user_id', p_new_owner_user_id);
END;
$$;
REVOKE ALL ON FUNCTION public.transfer_organization_ownership(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.transfer_organization_ownership(UUID, TEXT) TO authenticated;

-- 8. Pending Invitations for Current User
CREATE OR REPLACE FUNCTION public.get_my_pending_organization_invitations()
RETURNS TABLE (
    invitation_id UUID,
    organization_id UUID,
    organization_name TEXT,
    org_role VARCHAR(30),
    invited_by TEXT,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_email TEXT;
BEGIN
    IF v_uid IS NULL THEN RETURN; END IF;
    SELECT lower(email) INTO v_email FROM public.users WHERE user_id = v_uid;

    RETURN QUERY
    SELECT
        oi.invitation_id,
        oi.organization_id,
        op.name::TEXT AS organization_name,
        oi.org_role,
        oi.invited_by,
        oi.expires_at,
        oi.created_at
    FROM public.organization_invitations oi
    JOIN public.organization_profiles op ON op.organization_id = oi.organization_id
    WHERE oi.status = 'Pending'
      AND oi.expires_at > NOW()
      AND op.is_active = TRUE
      AND (oi.invitee_user_id = v_uid OR (v_email IS NOT NULL AND lower(oi.invitee_email) = v_email))
    ORDER BY oi.created_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.get_my_pending_organization_invitations() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_pending_organization_invitations() TO authenticated;

-- 9. Authorized Organization Financial & Report Summary (Owner / Active Admin Only)
CREATE OR REPLACE FUNCTION public.get_organization_financial_summary(
    p_organization_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_project_count INTEGER := 0;
    v_total_budget DECIMAL(12, 2) := 0;
    v_paid_total DECIMAL(12, 2) := 0;
    v_skavia_fee_total DECIMAL(12, 2) := 0;
    v_worker_pool_total DECIMAL(12, 2) := 0;
BEGIN
    IF v_uid IS NULL OR NOT public.is_organization_admin_or_owner(p_organization_id, v_uid) THEN
        RETURN jsonb_build_object('authorized', false);
    END IF;

    SELECT COUNT(*), COALESCE(SUM(total_budget), 0)
    INTO v_project_count, v_total_budget
    FROM public.projects
    WHERE organization_id = p_organization_id;

    SELECT
        COALESCE(SUM(pay.total_amount), 0),
        COALESCE(SUM(pay.skavia_fee), 0),
        COALESCE(SUM(pay.worker_amount), 0)
    INTO v_paid_total, v_skavia_fee_total, v_worker_pool_total
    FROM public.payments pay
    JOIN public.projects p ON p.project_id = pay.project_id
    WHERE p.organization_id = p_organization_id
      AND pay.status IN ('Paid', 'HeldInEscrow', 'Released', 'Completed');

    RETURN jsonb_build_object(
        'authorized', true,
        'project_count', v_project_count,
        'total_budget', v_total_budget,
        'paid_total', v_paid_total,
        'skavia_fee_total', v_skavia_fee_total,
        'worker_pool_total', v_worker_pool_total
    );
END;
$$;
REVOKE ALL ON FUNCTION public.get_organization_financial_summary(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_organization_financial_summary(UUID) TO authenticated;
