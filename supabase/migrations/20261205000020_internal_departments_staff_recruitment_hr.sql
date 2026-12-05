-- SKAVIA Internal Operations, Corporate Departments, Staff Lifecycle & HR Governance
-- Preserves strict separation between external Marketplace Workers (worker_profiles)
-- and internal company Staff (staff_profiles). Does NOT auto-seed sample departments or staff.

-- 1. Roles & Permissions for Internal Corporate Operations
INSERT INTO public.roles (role_name, description) VALUES
    ('HR Manager', 'Internal Human Resources recruitment, staff onboarding, attendance, leave, and offboarding management'),
    ('Support Agent', 'Dedicated customer and worker helpline support desk agent'),
    ('Finance Officer', 'Scoped financial inspection, receipt/credit-note audit, and payout/refund preparation'),
    ('Operations Coordinator', 'Internal service operations and cross-branch coordination'),
    ('Staff', 'Authenticated internal SKAVIA corporate employee portal access')
ON CONFLICT (role_name) DO NOTHING;

INSERT INTO public.permissions (permission_key, domain, risk_tier, requires_step_up, requires_maker_checker, description) VALUES
    ('hr.view', 'governance', 'Medium', FALSE, FALSE, 'View internal departments, recruitment pipeline, staff directory, leave, and attendance'),
    ('hr.manage', 'governance', 'High', FALSE, FALSE, 'Create departments, publish job postings, hire applicants, invite staff, approve leave, and offboard staff'),
    ('staff.self', 'operations', 'Low', FALSE, FALSE, 'Access internal employee portal, attendance check-in, leave requests, schedules, and assigned tasks')
ON CONFLICT (permission_key) DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN ('hr.view', 'hr.manage', 'staff.self', 'complaint.view', 'complaint.manage')
WHERE r.role_name = 'Super Admin'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN ('hr.view', 'hr.manage', 'staff.self')
WHERE r.role_name = 'HR Manager'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN ('complaint.view', 'complaint.manage', 'staff.self')
WHERE r.role_name = 'Support Agent'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN ('payment.view', 'payout.view', 'report.view', 'staff.self')
WHERE r.role_name = 'Finance Officer'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN ('booking.view', 'worker.view', 'customer.view', 'complaint.view', 'staff.self')
WHERE r.role_name = 'Operations Coordinator'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN ('staff.self')
WHERE r.role_name = 'Staff'
ON CONFLICT DO NOTHING;

-- 2. Corporate Departments (structural schema only; zero fake auto-seeded departments)
CREATE TABLE IF NOT EXISTS public.departments (
    department_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(24) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL UNIQUE,
    description TEXT,
    head_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;

-- 3. Staff Sequence & Internal Employee Profiles
CREATE SEQUENCE IF NOT EXISTS public.skavia_staff_seq START 1;

CREATE TABLE IF NOT EXISTS public.staff_profiles (
    staff_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL UNIQUE REFERENCES public.users(user_id) ON DELETE RESTRICT,
    employee_code VARCHAR(32) NOT NULL UNIQUE DEFAULT ('SKV-STF-' || LPAD(nextval('public.skavia_staff_seq')::text, 5, '0')),
    department_id UUID REFERENCES public.departments(department_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    designation VARCHAR(120) NOT NULL,
    staff_role VARCHAR(40) NOT NULL DEFAULT 'Staff' CHECK (
        staff_role IN ('Staff', 'HR Manager', 'Support Agent', 'Finance Officer', 'Operations Coordinator', 'Team Leader')
    ),
    employment_type VARCHAR(30) NOT NULL DEFAULT 'FullTime' CHECK (
        employment_type IN ('FullTime', 'PartTime', 'Contract', 'Intern')
    ),
    employment_status VARCHAR(30) NOT NULL DEFAULT 'Active' CHECK (
        employment_status IN ('Active', 'OnLeave', 'Suspended', 'Terminated')
    ),
    manager_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    terminated_at TIMESTAMPTZ,
    termination_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.staff_profiles ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_staff_profiles_department ON public.staff_profiles(department_id, employment_status);

DROP POLICY IF EXISTS "Staff Profiles Self Read" ON public.staff_profiles;
CREATE POLICY "Staff Profiles Self Read" ON public.staff_profiles
    FOR SELECT TO authenticated
    USING (user_id = (SELECT public.skavia_uid()) OR public.is_skavia_admin());

-- 4. Job Postings & Candidate Applications
CREATE TABLE IF NOT EXISTS public.job_postings (
    posting_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    department_id UUID REFERENCES public.departments(department_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    title VARCHAR(150) NOT NULL,
    employment_type VARCHAR(30) NOT NULL DEFAULT 'FullTime' CHECK (
        employment_type IN ('FullTime', 'PartTime', 'Contract', 'Intern')
    ),
    location VARCHAR(150) NOT NULL DEFAULT 'Dhaka, Bangladesh',
    description TEXT NOT NULL,
    requirements TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft', 'Published', 'Closed')),
    created_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.job_postings ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_job_postings_status ON public.job_postings(status, created_at DESC);

DROP POLICY IF EXISTS "Job Postings Public Published Read" ON public.job_postings;
CREATE POLICY "Job Postings Public Published Read" ON public.job_postings
    FOR SELECT TO anon, authenticated
    USING (status = 'Published' OR public.is_skavia_admin());

CREATE TABLE IF NOT EXISTS public.job_applications (
    application_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    posting_id UUID NOT NULL REFERENCES public.job_postings(posting_id) ON DELETE CASCADE,
    applicant_name VARCHAR(150) NOT NULL,
    applicant_email VARCHAR(180) NOT NULL,
    applicant_phone VARCHAR(40),
    resume_url TEXT,
    cover_note TEXT,
    stage VARCHAR(30) NOT NULL DEFAULT 'Applied' CHECK (
        stage IN ('Applied', 'Shortlisted', 'Interview', 'Offered', 'Hired', 'Rejected')
    ),
    review_notes TEXT,
    reviewed_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.job_applications ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_job_applications_posting ON public.job_applications(posting_id, stage, created_at DESC);

-- Applications go through verified server API (/api/public/careers) with rate-limiting & sanitization

-- 5. Staff Onboarding Invitations (Zero anonymous/client direct access)
CREATE TABLE IF NOT EXISTS public.staff_invitations (
    invitation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id UUID REFERENCES public.job_applications(application_id) ON DELETE SET NULL,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(180) NOT NULL,
    department_id UUID REFERENCES public.departments(department_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    designation VARCHAR(120) NOT NULL,
    staff_role VARCHAR(40) NOT NULL DEFAULT 'Staff' CHECK (
        staff_role IN ('Staff', 'HR Manager', 'Support Agent', 'Finance Officer', 'Operations Coordinator', 'Team Leader')
    ),
    employment_type VARCHAR(30) NOT NULL DEFAULT 'FullTime',
    token_hash VARCHAR(128) NOT NULL UNIQUE,
    status VARCHAR(30) NOT NULL DEFAULT 'Invited' CHECK (
        status IN ('Draft', 'Invited', 'Delivered', 'Opened', 'Activated', 'Revoked', 'Expired')
    ),
    delivery_status VARCHAR(30) NOT NULL DEFAULT 'Pending',
    delivery_error TEXT,
    expires_at TIMESTAMPTZ NOT NULL,
    invited_by TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    activated_user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    sent_at TIMESTAMPTZ,
    opened_at TIMESTAMPTZ,
    activated_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.staff_invitations ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_staff_invitations_email ON public.staff_invitations(lower(email), status);

-- 6. Staff Attendance, Leave Requests, Schedules, Internal Tasks & Announcements
CREATE TABLE IF NOT EXISTS public.staff_attendance (
    attendance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    staff_id UUID NOT NULL REFERENCES public.staff_profiles(staff_id) ON DELETE CASCADE,
    work_date DATE NOT NULL DEFAULT CURRENT_DATE,
    check_in_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    check_out_at TIMESTAMPTZ,
    status VARCHAR(30) NOT NULL DEFAULT 'Present' CHECK (
        status IN ('Present', 'Remote', 'HalfDay', 'Absent')
    ),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (staff_id, work_date)
);

ALTER TABLE public.staff_attendance ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff Attendance Self Read" ON public.staff_attendance;
CREATE POLICY "Staff Attendance Self Read" ON public.staff_attendance
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.staff_profiles sp
            WHERE sp.staff_id = staff_attendance.staff_id
              AND sp.user_id = (SELECT public.skavia_uid())
        )
        OR public.is_skavia_admin()
    );

CREATE TABLE IF NOT EXISTS public.staff_leave_requests (
    leave_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    staff_id UUID NOT NULL REFERENCES public.staff_profiles(staff_id) ON DELETE CASCADE,
    leave_type VARCHAR(30) NOT NULL CHECK (leave_type IN ('Annual', 'Sick', 'Casual', 'Unpaid')),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    reason TEXT NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'Approved', 'Rejected', 'Cancelled')),
    decided_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    decision_notes TEXT,
    decided_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (end_date >= start_date)
);

ALTER TABLE public.staff_leave_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff Leave Self Read" ON public.staff_leave_requests;
CREATE POLICY "Staff Leave Self Read" ON public.staff_leave_requests
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.staff_profiles sp
            WHERE sp.staff_id = staff_leave_requests.staff_id
              AND sp.user_id = (SELECT public.skavia_uid())
        )
        OR public.is_skavia_admin()
    );

CREATE TABLE IF NOT EXISTS public.staff_schedules (
    schedule_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    staff_id UUID NOT NULL REFERENCES public.staff_profiles(staff_id) ON DELETE CASCADE,
    shift_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    location VARCHAR(150) NOT NULL DEFAULT 'Head Office',
    notes TEXT,
    created_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.staff_schedules ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff Schedules Self Read" ON public.staff_schedules;
CREATE POLICY "Staff Schedules Self Read" ON public.staff_schedules
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.staff_profiles sp
            WHERE sp.staff_id = staff_schedules.staff_id
              AND sp.user_id = (SELECT public.skavia_uid())
        )
        OR public.is_skavia_admin()
    );

CREATE TABLE IF NOT EXISTS public.staff_tasks (
    staff_task_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    staff_id UUID NOT NULL REFERENCES public.staff_profiles(staff_id) ON DELETE CASCADE,
    assigned_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    department_id UUID REFERENCES public.departments(department_id) ON DELETE SET NULL,
    title VARCHAR(180) NOT NULL,
    description TEXT,
    priority VARCHAR(20) NOT NULL DEFAULT 'Medium' CHECK (priority IN ('Low', 'Medium', 'High')),
    status VARCHAR(20) NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'InProgress', 'Completed')),
    due_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.staff_tasks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff Tasks Self Read" ON public.staff_tasks;
CREATE POLICY "Staff Tasks Self Read" ON public.staff_tasks
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.staff_profiles sp
            WHERE sp.staff_id = staff_tasks.staff_id
              AND sp.user_id = (SELECT public.skavia_uid())
        )
        OR public.is_skavia_admin()
    );

CREATE TABLE IF NOT EXISTS public.internal_announcements (
    announcement_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title VARCHAR(180) NOT NULL,
    body TEXT NOT NULL,
    department_id UUID REFERENCES public.departments(department_id) ON DELETE SET NULL,
    priority VARCHAR(20) NOT NULL DEFAULT 'Normal' CHECK (priority IN ('Normal', 'Important', 'Urgent')),
    published_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.internal_announcements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Internal Announcements Staff Read" ON public.internal_announcements;
CREATE POLICY "Internal Announcements Staff Read" ON public.internal_announcements
    FOR SELECT TO authenticated
    USING (
        is_active = TRUE
        AND (
            EXISTS (
                SELECT 1 FROM public.staff_profiles sp
                WHERE sp.user_id = (SELECT public.skavia_uid())
                  AND sp.employment_status IN ('Active', 'OnLeave')
            )
            OR public.is_skavia_admin()
        )
    );
