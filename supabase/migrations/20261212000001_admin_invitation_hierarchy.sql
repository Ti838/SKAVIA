-- SKAVIA invitation hierarchy and branch staff workspace access.
-- Additive only: preserves identities, existing assignments, and invitation records.
-- Apply only after a verified production backup and a reviewed migration plan.

BEGIN;

-- The code permission registry is shared by admin invitation and staff assignment APIs.
INSERT INTO public.permissions (
    permission_key, domain, risk_tier, requires_step_up, requires_maker_checker, description
)
SELECT keys.permission_key,
       split_part(keys.permission_key, '.', 1),
       CASE
           WHEN split_part(keys.permission_key, '.', 1) IN ('admin', 'payment', 'payout', 'hr')
               THEN 'High'
           ELSE 'Medium'
       END,
       keys.permission_key IN ('admin.invite', 'admin.create', 'admin.permission.update'),
       FALSE,
       'SKAVIA role permission: ' || keys.permission_key
FROM unnest(ARRAY[
    'analytics.global.view',
    'admin.view', 'admin.invite',
    'branch.analytics.view', 'branch.view', 'branch.staff.assign',
    'customer.view', 'customer.update', 'customer.suspend',
    'worker.view', 'worker.verify', 'worker.suspend', 'worker.branch.assign',
    'worker.availability.view',
    'service.view', 'service.manage', 'service.branch.manage',
    'booking.view', 'booking.manage', 'project.team.manage',
    'complaint.view', 'complaint.manage', 'dispute.view', 'dispute.resolve',
    'payment.view', 'payment.refund.request', 'payout.view', 'payout.request',
    'report.view', 'hr.view', 'hr.manage'
]::TEXT[]) AS keys(permission_key)
ON CONFLICT (permission_key) DO NOTHING;

DO $$
DECLARE
    company_admin_role UUID;
    branch_manager_role UUID;
    has_company_admin_grants BOOLEAN;
    has_branch_manager_grants BOOLEAN;
BEGIN
    SELECT role_id INTO company_admin_role
    FROM public.roles WHERE role_name = 'Company Admin';

    SELECT role_id INTO branch_manager_role
    FROM public.roles WHERE role_name = 'Branch Manager';

    IF company_admin_role IS NULL OR branch_manager_role IS NULL THEN
        RAISE EXCEPTION 'Required SKAVIA admin roles are missing';
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.role_permissions WHERE role_id = company_admin_role
    ) INTO has_company_admin_grants;

    SELECT EXISTS (
        SELECT 1 FROM public.role_permissions WHERE role_id = branch_manager_role
    ) INTO has_branch_manager_grants;

    -- When no database grants exist, materialize the application defaults so the first
    -- newly-added permission does not accidentally replace the rest of a role's defaults.
    IF NOT has_company_admin_grants THEN
        INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
        SELECT company_admin_role, p.permission_key, FALSE
        FROM public.permissions p
        WHERE p.permission_key = ANY(ARRAY[
            'analytics.global.view',
            'admin.view', 'admin.invite',
            'branch.analytics.view', 'branch.view',
            'customer.view', 'customer.update', 'customer.suspend',
            'worker.view', 'worker.verify', 'worker.suspend', 'worker.branch.assign',
            'worker.availability.view',
            'service.view', 'service.manage', 'service.branch.manage',
            'booking.view', 'booking.manage', 'project.team.manage',
            'complaint.view', 'complaint.manage', 'dispute.view', 'dispute.resolve',
            'payment.view', 'payment.refund.request', 'payout.view', 'payout.request',
            'report.view', 'hr.view', 'hr.manage'
        ]::TEXT[])
        ON CONFLICT DO NOTHING;
    ELSE
        INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
        SELECT company_admin_role, p.permission_key, FALSE
        FROM public.permissions p
        WHERE p.permission_key = ANY(ARRAY['admin.view', 'admin.invite', 'hr.view', 'hr.manage']::TEXT[])
        ON CONFLICT DO NOTHING;
    END IF;

    IF NOT has_branch_manager_grants THEN
        INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
        SELECT branch_manager_role, p.permission_key, TRUE
        FROM public.permissions p
        WHERE p.permission_key = ANY(ARRAY[
            'branch.analytics.view', 'branch.view', 'branch.staff.assign',
            'customer.view', 'worker.view', 'worker.verify', 'worker.suspend',
            'worker.availability.view',
            'service.view', 'service.branch.manage',
            'booking.view', 'booking.manage', 'project.team.manage',
            'complaint.view', 'complaint.manage', 'dispute.view',
            'report.view', 'payment.view', 'payout.view', 'hr.view', 'hr.manage'
        ]::TEXT[])
        ON CONFLICT DO NOTHING;
    ELSE
        INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
        SELECT branch_manager_role, p.permission_key, TRUE
        FROM public.permissions p
        WHERE p.permission_key = ANY(ARRAY[
            'branch.staff.assign', 'hr.view', 'hr.manage', 'payment.view', 'payout.view', 'report.view'
        ]::TEXT[])
        ON CONFLICT DO NOTHING;
    END IF;
END $$;

-- Existing Company Admins need the invitation and company HR workspaces. Existing
-- Branch Managers need the branch staff operations workspace. Conflicts preserve
-- current active/default selections.
INSERT INTO public.admin_workspace_assignments (user_id, workspace_key, is_default, is_active)
SELECT ur.user_id, required.workspace_key, FALSE, TRUE
FROM public.user_roles ur
JOIN public.roles r ON r.role_id = ur.role_id
CROSS JOIN (VALUES ('admins'), ('hr')) AS required(workspace_key)
WHERE r.role_name = 'Company Admin'
ON CONFLICT (user_id, workspace_key) DO UPDATE
SET is_active = TRUE;

INSERT INTO public.admin_workspace_assignments (user_id, workspace_key, is_default, is_active)
SELECT ur.user_id, 'hr', FALSE, TRUE
FROM public.user_roles ur
JOIN public.roles r ON r.role_id = ur.role_id
WHERE r.role_name = 'Branch Manager'
ON CONFLICT (user_id, workspace_key) DO UPDATE
SET is_active = TRUE;

COMMIT;
