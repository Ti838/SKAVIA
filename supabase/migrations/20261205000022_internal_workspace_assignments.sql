-- Internal admin workspace registry and Super-Admin-managed access assignments.
-- This is additive: it does not alter user identity, roles, or branch assignments.

CREATE TABLE IF NOT EXISTS public.admin_workspaces (
    workspace_key VARCHAR(40) PRIMARY KEY,
    display_name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT NOT NULL DEFAULT '',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.admin_workspaces (workspace_key, display_name, description) VALUES
    ('dashboard', 'Dashboard', 'Global administrative overview'),
    ('companies', 'Companies', 'Organization management and verification'),
    ('branches', 'Branches', 'Branch configuration and operations'),
    ('admins', 'Admin & Staff', 'Internal account and access governance'),
    ('hr', 'HR & Recruitment', 'Recruitment and employee operations'),
    ('finance', 'Finance', 'Financial oversight and reconciliation'),
    ('payments', 'Payments & Payouts', 'Payment and payout operations'),
    ('support', 'Customer Support', 'Support tickets and disputes'),
    ('verifications', 'Verifications', 'Worker and business verification'),
    ('services', 'Services', 'Service and category management'),
    ('projects', 'Projects & Orders', 'Operational project monitoring'),
    ('emails', 'Email & Notifications', 'Email and notification operations'),
    ('security', 'Security', 'Security monitoring and audit logs'),
    ('reports', 'Reports & Analytics', 'Platform reporting and analytics'),
    ('settings', 'System Settings', 'Global system configuration')
ON CONFLICT (workspace_key) DO UPDATE
SET display_name = EXCLUDED.display_name,
    description = EXCLUDED.description,
    updated_at = NOW();

CREATE TABLE IF NOT EXISTS public.admin_workspace_assignments (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    workspace_key VARCHAR(40) NOT NULL REFERENCES public.admin_workspaces(workspace_key) ON DELETE RESTRICT,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    assigned_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, workspace_key)
);

-- Preserve access for existing admin identities using the current role boundaries.
-- Subsequent changes are made through the Super Admin account management flow.
INSERT INTO public.admin_workspace_assignments (user_id, workspace_key, is_default)
SELECT ur.user_id, w.workspace_key, w.workspace_key = 'dashboard'
FROM public.user_roles ur
JOIN public.roles r ON r.role_id = ur.role_id
CROSS JOIN public.admin_workspaces w
WHERE r.role_name = 'Super Admin'
ON CONFLICT (user_id, workspace_key) DO NOTHING;

INSERT INTO public.admin_workspace_assignments (user_id, workspace_key, is_default)
SELECT ur.user_id, w.workspace_key, w.workspace_key = 'dashboard'
FROM public.user_roles ur
JOIN public.roles r ON r.role_id = ur.role_id
JOIN public.role_permissions rp ON rp.role_id = r.role_id
JOIN public.admin_workspaces w ON w.workspace_key = CASE
    WHEN rp.permission_key LIKE 'analytics.%' OR rp.permission_key LIKE 'branch.analytics.%' THEN 'dashboard'
    WHEN rp.permission_key LIKE 'branch.%' THEN 'branches'
    WHEN rp.permission_key LIKE 'customer.%' OR rp.permission_key LIKE 'worker.%' THEN 'companies'
    WHEN rp.permission_key LIKE 'service.%' OR rp.permission_key LIKE 'pricing.%' THEN 'services'
    WHEN rp.permission_key LIKE 'booking.%' OR rp.permission_key LIKE 'project.%' THEN 'projects'
    WHEN rp.permission_key LIKE 'complaint.%' OR rp.permission_key LIKE 'dispute.%' THEN 'support'
    WHEN rp.permission_key LIKE 'payment.%' OR rp.permission_key LIKE 'payout.%' OR rp.permission_key LIKE 'commission.%' THEN 'finance'
    WHEN rp.permission_key LIKE 'report.%' THEN 'reports'
    ELSE NULL
END
WHERE r.role_name IN ('Company Admin', 'Branch Manager')
ON CONFLICT (user_id, workspace_key) DO NOTHING;

ALTER TABLE public.admin_invitations
    ADD COLUMN IF NOT EXISTS assigned_workspace_keys TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE public.admin_invitations
    ADD COLUMN IF NOT EXISTS default_workspace_key VARCHAR(40);

UPDATE public.admin_invitations
SET assigned_workspace_keys = CASE
    WHEN role_name = 'Company Admin' THEN ARRAY['dashboard','companies','branches','finance','payments','support','verifications','services','projects','reports']::TEXT[]
    ELSE ARRAY['dashboard','branches','support','verifications','services','projects']::TEXT[]
END
WHERE cardinality(assigned_workspace_keys) = 0;

UPDATE public.admin_invitations
SET default_workspace_key = 'dashboard'
WHERE default_workspace_key IS NULL;
ALTER TABLE public.admin_invitations
    ALTER COLUMN default_workspace_key SET NOT NULL;

ALTER TABLE public.admin_invitations
    DROP CONSTRAINT IF EXISTS admin_invitations_workspace_keys_check;
ALTER TABLE public.admin_invitations
    ADD CONSTRAINT admin_invitations_workspace_keys_check
    CHECK (cardinality(assigned_workspace_keys) > 0 AND assigned_workspace_keys <@ ARRAY[
        'dashboard','companies','branches','admins','hr','finance','payments','support',
        'verifications','services','projects','emails','security','reports','settings'
    ]::TEXT[]);
ALTER TABLE public.admin_invitations
    DROP CONSTRAINT IF EXISTS admin_invitations_default_workspace_check;
ALTER TABLE public.admin_invitations
    ADD CONSTRAINT admin_invitations_default_workspace_check
    CHECK (default_workspace_key = ANY(assigned_workspace_keys));

CREATE INDEX IF NOT EXISTS idx_admin_workspace_assignments_user_active
    ON public.admin_workspace_assignments (user_id, workspace_key)
    WHERE is_active = TRUE;

CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_workspace_assignments_single_default
    ON public.admin_workspace_assignments (user_id)
    WHERE is_active = TRUE AND is_default = TRUE;

ALTER TABLE public.admin_workspaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_workspace_assignments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admin workspaces server only" ON public.admin_workspaces;
CREATE POLICY "Admin workspaces server only" ON public.admin_workspaces
    FOR ALL TO anon, authenticated USING (FALSE) WITH CHECK (FALSE);

DROP POLICY IF EXISTS "Admin workspace assignments server only" ON public.admin_workspace_assignments;
CREATE POLICY "Admin workspace assignments server only" ON public.admin_workspace_assignments
    FOR ALL TO anon, authenticated USING (FALSE) WITH CHECK (FALSE);

REVOKE ALL ON public.admin_workspaces FROM anon, authenticated;
REVOKE ALL ON public.admin_workspace_assignments FROM anon, authenticated;
