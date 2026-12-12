-- SKAVIA internal staff categories and explicit, auditable staff permissions.
-- Additive; preserves the existing staff identity and invitation records.
-- Apply only after reviewing the production migration plan and verified backup.

BEGIN;

ALTER TABLE public.staff_profiles
    ADD COLUMN IF NOT EXISTS employee_category TEXT;

ALTER TABLE public.staff_invitations
    ADD COLUMN IF NOT EXISTS employee_category TEXT;

ALTER TABLE public.staff_invitations
    ADD COLUMN IF NOT EXISTS permission_keys TEXT[] NOT NULL DEFAULT ARRAY['staff.self']::TEXT[];

-- Category is organizational metadata only. This mapping does not grant permissions.
UPDATE public.staff_profiles
SET employee_category = CASE staff_role
    WHEN 'HR Manager' THEN 'HR and Recruitment'
    WHEN 'Support Agent' THEN 'Customer Support'
    WHEN 'Finance Officer' THEN 'Finance and Accounts'
    WHEN 'Operations Coordinator' THEN 'Operations'
    ELSE 'Operations'
END
WHERE employee_category IS NULL;

UPDATE public.staff_invitations
SET employee_category = CASE staff_role
    WHEN 'HR Manager' THEN 'HR and Recruitment'
    WHEN 'Support Agent' THEN 'Customer Support'
    WHEN 'Finance Officer' THEN 'Finance and Accounts'
    WHEN 'Operations Coordinator' THEN 'Operations'
    ELSE 'Operations'
END
WHERE employee_category IS NULL;

ALTER TABLE public.staff_profiles
    ALTER COLUMN employee_category SET DEFAULT 'Operations',
    ALTER COLUMN employee_category SET NOT NULL;

ALTER TABLE public.staff_invitations
    ALTER COLUMN employee_category SET DEFAULT 'Operations',
    ALTER COLUMN employee_category SET NOT NULL;

ALTER TABLE public.staff_profiles
    DROP CONSTRAINT IF EXISTS staff_profiles_employee_category_check;
ALTER TABLE public.staff_profiles
    ADD CONSTRAINT staff_profiles_employee_category_check
    CHECK (employee_category = ANY(ARRAY[
        'Customer Support', 'Finance and Accounts', 'Operations',
        'HR and Recruitment', 'Technical Support', 'Marketing'
    ]::TEXT[]));

ALTER TABLE public.staff_invitations
    DROP CONSTRAINT IF EXISTS staff_invitations_employee_category_check;
ALTER TABLE public.staff_invitations
    ADD CONSTRAINT staff_invitations_employee_category_check
    CHECK (employee_category = ANY(ARRAY[
        'Customer Support', 'Finance and Accounts', 'Operations',
        'HR and Recruitment', 'Technical Support', 'Marketing'
    ]::TEXT[]));

ALTER TABLE public.staff_invitations
    DROP CONSTRAINT IF EXISTS staff_invitations_permission_keys_check;
ALTER TABLE public.staff_invitations
    ADD CONSTRAINT staff_invitations_permission_keys_check
    CHECK (
        cardinality(permission_keys) > 0
        AND 'staff.self' = ANY(permission_keys)
        AND permission_keys <@ ARRAY[
            'staff.self', 'hr.directory.view', 'hr.recruitment.manage',
            'hr.leave.manage', 'hr.staff.manage'
        ]::TEXT[]
    );

CREATE TABLE IF NOT EXISTS public.staff_permission_assignments (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    staff_id UUID NOT NULL REFERENCES public.staff_profiles(staff_id) ON DELETE RESTRICT,
    permission_key TEXT NOT NULL CHECK (permission_key = ANY(ARRAY[
        'staff.self', 'hr.directory.view', 'hr.recruitment.manage',
        'hr.leave.manage', 'hr.staff.manage'
    ]::TEXT[])),
    assigned_by TEXT REFERENCES public.users(user_id) ON DELETE RESTRICT,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reason TEXT NOT NULL CHECK (length(trim(reason)) > 0),
    revoked_by TEXT REFERENCES public.users(user_id) ON DELETE RESTRICT,
    revoked_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_staff_permission_assignments_active
    ON public.staff_permission_assignments (staff_id, permission_key)
    WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_staff_permission_assignments_staff_active
    ON public.staff_permission_assignments (staff_id, permission_key)
    WHERE revoked_at IS NULL;

ALTER TABLE public.staff_permission_assignments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Staff permissions server only" ON public.staff_permission_assignments;
CREATE POLICY "Staff permissions server only" ON public.staff_permission_assignments
    FOR ALL TO anon, authenticated USING (FALSE) WITH CHECK (FALSE);
REVOKE ALL ON public.staff_permission_assignments FROM anon, authenticated;

-- Existing employees retain the staff self-service portal. Existing HR Manager
-- designation grants are materialized as explicit staff permission records so
-- access does not depend on category labels or implicit role-name checks.
INSERT INTO public.staff_permission_assignments (staff_id, permission_key, assigned_by, reason)
SELECT sp.staff_id, 'staff.self', sp.manager_user_id,
       'Existing employee self-service access migrated to an explicit permission assignment'
FROM public.staff_profiles sp
ON CONFLICT DO NOTHING;

INSERT INTO public.staff_permission_assignments (staff_id, permission_key, assigned_by, reason)
SELECT sp.staff_id, p.permission_key, sp.manager_user_id,
       'Existing HR Manager access migrated to an explicit permission assignment'
FROM public.staff_profiles sp
CROSS JOIN unnest(ARRAY[
    'hr.directory.view', 'hr.recruitment.manage',
    'hr.leave.manage', 'hr.staff.manage'
]::TEXT[]) AS p(permission_key)
WHERE sp.staff_role = 'HR Manager'
ON CONFLICT DO NOTHING;

CREATE OR REPLACE FUNCTION public.prevent_staff_permission_history_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Staff permission history is immutable; revoke an assignment instead';
    END IF;

    IF OLD.revoked_at IS NOT NULL
       OR NEW.assignment_id <> OLD.assignment_id
       OR NEW.staff_id <> OLD.staff_id
       OR NEW.permission_key <> OLD.permission_key
       OR NEW.assigned_by IS DISTINCT FROM OLD.assigned_by
       OR NEW.assigned_at <> OLD.assigned_at
       OR NEW.reason <> OLD.reason
       OR NEW.revoked_at IS NULL
       OR NEW.revoked_by IS NULL THEN
        RAISE EXCEPTION 'Only a single permission revocation can update a staff permission record';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS staff_permission_history_immutable
    ON public.staff_permission_assignments;
CREATE TRIGGER staff_permission_history_immutable
    BEFORE UPDATE OR DELETE ON public.staff_permission_assignments
    FOR EACH ROW EXECUTE FUNCTION public.prevent_staff_permission_history_mutation();

CREATE OR REPLACE FUNCTION public.replace_staff_permission_assignments(
    p_staff_id UUID,
    p_permission_keys TEXT[],
    p_actor_user_id TEXT,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_now TIMESTAMPTZ := NOW();
    v_keys TEXT[];
BEGIN
    IF p_actor_user_id IS NULL OR length(trim(p_reason)) < 5 THEN
        RAISE EXCEPTION 'A verified actor and a meaningful reason are required';
    END IF;

    SELECT ARRAY(
        SELECT DISTINCT item.permission_key
        FROM unnest(p_permission_keys) AS item(permission_key)
        ORDER BY item.permission_key
    )
    INTO v_keys;

    IF cardinality(v_keys) = 0
       OR NOT ('staff.self' = ANY(v_keys))
       OR NOT (v_keys <@ ARRAY[
           'staff.self', 'hr.directory.view', 'hr.recruitment.manage',
           'hr.leave.manage', 'hr.staff.manage'
       ]::TEXT[]) THEN
        RAISE EXCEPTION 'Invalid staff permission assignment set';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.staff_profiles WHERE staff_id = p_staff_id) THEN
        RAISE EXCEPTION 'Staff profile not found';
    END IF;

    UPDATE public.staff_permission_assignments
    SET revoked_by = p_actor_user_id, revoked_at = v_now
    WHERE staff_id = p_staff_id AND revoked_at IS NULL;

    INSERT INTO public.staff_permission_assignments (
        staff_id, permission_key, assigned_by, assigned_at, reason
    )
    SELECT p_staff_id, key, p_actor_user_id, v_now, trim(p_reason)
    FROM unnest(v_keys) AS item(permission_key);

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        p_actor_user_id,
        'hr.staff.permissions.updated',
        'staff_profile',
        p_staff_id::TEXT,
        jsonb_build_object('permission_keys', v_keys, 'reason', trim(p_reason))
    );
END;
$$;

REVOKE ALL ON FUNCTION public.replace_staff_permission_assignments(UUID, TEXT[], TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.replace_staff_permission_assignments(UUID, TEXT[], TEXT, TEXT)
    TO service_role;

CREATE OR REPLACE FUNCTION public.activate_staff_invitation(
    p_invitation_id UUID,
    p_user_id TEXT,
    p_email TEXT
)
RETURNS TABLE (
    staff_id UUID,
    employee_code VARCHAR,
    designation VARCHAR,
    staff_role VARCHAR,
    employee_category TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_inv public.staff_invitations%ROWTYPE;
    v_role_id UUID;
    v_staff_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_inv
    FROM public.staff_invitations
    WHERE invitation_id = p_invitation_id
    FOR UPDATE;

    IF NOT FOUND
       OR v_inv.status NOT IN ('Draft', 'Invited', 'Delivered', 'Opened')
       OR v_inv.expires_at <= v_now THEN
        RAISE EXCEPTION 'Staff invitation is invalid, expired, or already used';
    END IF;

    IF lower(trim(v_inv.email)) <> lower(trim(p_email)) THEN
        RAISE EXCEPTION 'Verified account email does not match the invitation';
    END IF;

    IF EXISTS (SELECT 1 FROM public.staff_profiles WHERE user_id = p_user_id) THEN
        RAISE EXCEPTION 'This account already has a staff profile';
    END IF;

    SELECT role_id INTO v_role_id
    FROM public.roles
    WHERE role_name = v_inv.staff_role;
    IF v_role_id IS NULL THEN
        RAISE EXCEPTION 'The invited staff role is not configured';
    END IF;

    INSERT INTO public.users (
        user_id, full_name, email, status, account_status,
        verification_status, active_mode
    )
    VALUES (
        p_user_id, v_inv.full_name,
        lower(trim(v_inv.email)), 'Active', 'active', 'Verified', 'staff'
    )
    ON CONFLICT (user_id) DO NOTHING;

    -- An existing marketplace identity may also be hired as an employee. Preserve its
    -- existing profile and active mode, and fail closed if that identity is inactive
    -- or the verified email does not match the invitation.
    IF NOT EXISTS (
        SELECT 1
        FROM public.users u
        WHERE u.user_id = p_user_id
          AND lower(trim(u.email)) = lower(trim(v_inv.email))
          AND u.status = 'Active'
          AND (u.account_status IS NULL OR u.account_status = 'active')
    ) THEN
        RAISE EXCEPTION 'The verified account is not eligible for staff activation';
    END IF;

    INSERT INTO public.user_roles (user_id, role_id)
    VALUES (p_user_id, v_role_id)
    ON CONFLICT (user_id, role_id) DO NOTHING;

    INSERT INTO public.staff_profiles (
        user_id, department_id, branch_id, designation, staff_role,
        employee_category, employment_type, employment_status, manager_user_id
    )
    VALUES (
        p_user_id, v_inv.department_id, v_inv.branch_id, v_inv.designation,
        v_inv.staff_role, v_inv.employee_category, v_inv.employment_type,
        'Active', v_inv.invited_by
    )
    RETURNING staff_profiles.staff_id INTO v_staff_id;

    INSERT INTO public.staff_permission_assignments (
        staff_id, permission_key, assigned_by, assigned_at, reason
    )
    SELECT v_staff_id, key, v_inv.invited_by, v_now,
           'Explicit permission selected by inviter during staff onboarding'
    FROM (
        SELECT DISTINCT unnest(v_inv.permission_keys) AS key
    ) AS granted;

    UPDATE public.staff_invitations
    SET status = 'Activated',
        activated_user_id = p_user_id,
        activated_at = v_now,
        updated_at = v_now
    WHERE invitation_id = p_invitation_id;

    IF v_inv.application_id IS NOT NULL THEN
        UPDATE public.job_applications
        SET stage = 'Hired', updated_at = v_now
        WHERE application_id = v_inv.application_id;
    END IF;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        p_user_id, 'hr.staff.activated', 'staff_profile', v_staff_id::TEXT,
        jsonb_build_object(
            'employee_code', (SELECT employee_code FROM public.staff_profiles WHERE staff_id = v_staff_id),
            'staff_role', v_inv.staff_role,
            'employee_category', v_inv.employee_category,
            'permission_keys', v_inv.permission_keys,
            'invitation_id', p_invitation_id
        )
    );

    RETURN QUERY
    SELECT sp.staff_id, sp.employee_code, sp.designation, sp.staff_role, sp.employee_category
    FROM public.staff_profiles sp
    WHERE sp.staff_id = v_staff_id;
END;
$$;

REVOKE ALL ON FUNCTION public.activate_staff_invitation(UUID, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.activate_staff_invitation(UUID, TEXT, TEXT)
    TO service_role;

COMMIT;
