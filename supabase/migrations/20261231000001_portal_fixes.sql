-- Who may invite whom. The portal routes check this first; these triggers hold it
-- at the table, so no other server path can get around it.
--   Super Admin:    any invitation.
--   Company Admin:  Branch Manager and staff invitations only.
--   Branch Manager: 'Staff' invitations only (unchanged).
-- No invitation may target a Super Admin's email, and only a Super Admin may
-- invite the email of a Company Admin. Existing rows are not checked or changed.

BEGIN;

CREATE OR REPLACE FUNCTION public.enforce_invitation_hierarchy()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_row JSONB := to_jsonb(NEW);
    v_email TEXT := lower(trim(to_jsonb(NEW)->>'email'));
    v_super BOOLEAN;
    v_company BOOLEAN;
    v_branch BOOLEAN;
    v_allowed BOOLEAN;
BEGIN
    SELECT COALESCE(bool_or(r.role_name = 'Super Admin'), FALSE),
           COALESCE(bool_or(r.role_name = 'Company Admin'), FALSE),
           COALESCE(bool_or(r.role_name = 'Branch Manager'), FALSE)
    INTO v_super, v_company, v_branch
    FROM public.user_roles ur
    JOIN public.roles r ON r.role_id = ur.role_id
    WHERE ur.user_id = v_row->>'invited_by';

    IF TG_TABLE_NAME = 'admin_invitations' THEN
        v_allowed := v_super OR (v_company AND v_row->>'role_name' = 'Branch Manager');
    ELSE
        v_allowed := v_super OR v_company OR (v_branch AND v_row->>'staff_role' = 'Staff');
    END IF;

    IF NOT v_allowed THEN
        RAISE EXCEPTION 'This account may not send this invitation.' USING ERRCODE = '42501';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.users u
        JOIN public.user_roles ur ON ur.user_id = u.user_id
        JOIN public.roles r ON r.role_id = ur.role_id
        WHERE lower(trim(u.email)) = v_email
          AND (r.role_name = 'Super Admin' OR (r.role_name = 'Company Admin' AND NOT v_super))
    ) THEN
        RAISE EXCEPTION 'This email belongs to an administrator you cannot change.' USING ERRCODE = '42501';
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.enforce_invitation_hierarchy() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_admin_invitation_hierarchy ON public.admin_invitations;
CREATE TRIGGER trg_admin_invitation_hierarchy
    BEFORE INSERT OR UPDATE OF email, role_name ON public.admin_invitations
    FOR EACH ROW EXECUTE FUNCTION public.enforce_invitation_hierarchy();

DROP TRIGGER IF EXISTS trg_staff_invitation_hierarchy ON public.staff_invitations;
CREATE TRIGGER trg_staff_invitation_hierarchy
    BEFORE INSERT OR UPDATE OF email, staff_role ON public.staff_invitations
    FOR EACH ROW EXECUTE FUNCTION public.enforce_invitation_hierarchy();

COMMIT;
