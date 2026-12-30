-- ==============================================================================
-- MIGRATION: ORGANIZATION CREATE, INVITATION READ & PROJECT LINKING FIXES
-- ==============================================================================

-- 1. INSERT ... RETURNING could not pass the SELECT policy: the STABLE
-- participant function cannot see the row being inserted. Test the owner column
-- directly (same active-only rule as the function).
DROP POLICY IF EXISTS "Organizations Member Read" ON public.organization_profiles;
CREATE POLICY "Organizations Member Read" ON public.organization_profiles
    FOR SELECT TO authenticated
    USING (
        (owner_user_id = (SELECT public.skavia_uid()) AND is_active = TRUE)
        OR public.is_organization_participant(organization_id, (SELECT public.skavia_uid()), FALSE)
    );

-- Every new organization gets its Owner member row, even if the app stops
-- right after the insert.
CREATE OR REPLACE FUNCTION public.add_organization_owner_member()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.owner_user_id = public.skavia_uid()
       OR COALESCE(auth.role(), '') = 'service_role' THEN
        INSERT INTO public.organization_members (organization_id, user_id, org_role, status)
        VALUES (NEW.organization_id, NEW.owner_user_id, 'Owner', 'Active')
        ON CONFLICT (organization_id, user_id) DO NOTHING;
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.add_organization_owner_member() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_add_organization_owner_member ON public.organization_profiles;
CREATE TRIGGER trg_add_organization_owner_member
    AFTER INSERT ON public.organization_profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.add_organization_owner_member();

-- 2. authenticated has no SELECT on users.email, so the invitation read policy
-- failed for everyone. Expose only the caller's own email to the policy.
CREATE OR REPLACE FUNCTION public.skavia_my_email()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT lower(u.email) FROM public.users u WHERE u.user_id = public.skavia_uid();
$$;
REVOKE ALL ON FUNCTION public.skavia_my_email() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.skavia_my_email() TO authenticated, service_role;

DROP POLICY IF EXISTS "Org Invitations Read" ON public.organization_invitations;
CREATE POLICY "Org Invitations Read" ON public.organization_invitations
    FOR SELECT TO authenticated
    USING (
        invitee_user_id = (SELECT public.skavia_uid())
        OR lower(invitee_email) = (SELECT public.skavia_my_email())
        OR public.is_organization_admin_or_owner(organization_id, (SELECT public.skavia_uid()))
    );

-- 3. Only an active Owner / Admin / Manager may attach a project to an
-- organization. create_project_with_team is SECURITY DEFINER and accepted any id.
CREATE OR REPLACE FUNCTION public.can_link_organization_project(
    p_organization_id UUID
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
              op.owner_user_id = public.skavia_uid()
              OR EXISTS (
                  SELECT 1 FROM public.organization_members om
                  WHERE om.organization_id = op.organization_id
                    AND om.user_id = public.skavia_uid()
                    AND om.status = 'Active'
                    AND om.org_role IN ('Owner', 'Admin', 'Manager')
              )
          )
    );
$$;
REVOKE ALL ON FUNCTION public.can_link_organization_project(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_link_organization_project(UUID) TO authenticated, service_role;

-- A trigger covers both the RPC and direct table writes.
CREATE OR REPLACE FUNCTION public.guard_project_organization_link()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF NEW.organization_id IS NULL
       OR (TG_OP = 'UPDATE' AND NEW.organization_id IS NOT DISTINCT FROM OLD.organization_id)
       OR public.skavia_uid() IS NULL
       OR COALESCE(auth.role(), '') = 'service_role'
       OR public.is_skavia_admin() THEN
        RETURN NEW;
    END IF;
    IF NOT public.can_link_organization_project(NEW.organization_id) THEN
        RAISE EXCEPTION 'You cannot create projects for this organization.'
            USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.guard_project_organization_link() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_guard_project_organization_link ON public.projects;
CREATE TRIGGER trg_guard_project_organization_link
    BEFORE INSERT OR UPDATE OF organization_id ON public.projects
    FOR EACH ROW
    EXECUTE FUNCTION public.guard_project_organization_link();

-- notifications.reference_id is a UUID. These functions passed text to it, so each call failed.
-- Same definitions as before without that cast. CREATE OR REPLACE keeps the grants.
CREATE OR REPLACE FUNCTION public.change_organization_member_role(p_organization_id uuid, p_member_id uuid, p_new_role character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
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
        p_organization_id
    );

    RETURN jsonb_build_object('success', true, 'org_role', p_new_role);
END;
$function$;

CREATE OR REPLACE FUNCTION public.invite_organization_member(p_organization_id uuid, p_invitee_email text, p_org_role character varying DEFAULT 'Member'::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'extensions'
AS $function$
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
            v_inv_id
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
$function$;

CREATE OR REPLACE FUNCTION public.remove_organization_member(p_organization_id uuid, p_member_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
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
            p_organization_id
        );
    END IF;

    RETURN jsonb_build_object('success', true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.respond_organization_invitation(p_invitation_id uuid, p_action character varying, p_token text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'extensions'
AS $function$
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
            v_inv.organization_id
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
            v_inv.organization_id
        );
    END IF;

    RETURN jsonb_build_object('success', true, 'status', CASE WHEN v_action = 'accept' THEN 'Accepted' ELSE 'Rejected' END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.transfer_organization_ownership(p_organization_id uuid, p_new_owner_user_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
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
        p_organization_id
    );

    RETURN jsonb_build_object('success', true, 'new_owner_user_id', p_new_owner_user_id);
END;
$function$;
