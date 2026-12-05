-- ==============================================================================
-- MIGRATION 07: BOOKINGS, JOB OTPS, PROJECTS, TEAMS, TASKS & MILESTONES
-- Domain: Service Dispatch, 4-Digit Arrival Handshake, Commercial Teams & Splits
-- ==============================================================================

-- 1. Single-Worker & Requirement Dispatch Bookings
CREATE TABLE IF NOT EXISTS public.service_requests (
    service_request_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID REFERENCES public.requirements(requirement_id) ON DELETE SET NULL,
    client_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    organization_id UUID REFERENCES public.organization_profiles(organization_id) ON DELETE SET NULL,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'Requested',
    payment_status VARCHAR(30) NOT NULL DEFAULT 'Unpaid',
    escrow_status VARCHAR(30) NOT NULL DEFAULT 'None',
    scheduled_at TIMESTAMPTZ,
    agreed_price DECIMAL(10, 2) NOT NULL DEFAULT 0.00 CHECK (agreed_price >= 0),
    service_notes TEXT,
    cancellation_reason TEXT,
    cancelled_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    otp_hash TEXT,
    otp_verified_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Link Worker Bids to spawned Service Requests now that service_requests exists
CREATE TABLE IF NOT EXISTS public.post_bids (
    bid_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID NOT NULL REFERENCES public.requirements(requirement_id) ON DELETE CASCADE,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    proposed_price DECIMAL(10, 2) NOT NULL CHECK (proposed_price > 0),
    estimated_arrival VARCHAR(120) NOT NULL DEFAULT 'Within 2 hours',
    message TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'Submitted' CHECK (
        status IN ('Submitted', 'Accepted', 'Declined', 'Withdrawn')
    ),
    service_request_id UUID REFERENCES public.service_requests(service_request_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (requirement_id, worker_profile_id)
);

-- 2. Private Job OTP Vault (Server / Customer retrieval only; never readable by worker)
CREATE TABLE IF NOT EXISTS public.service_request_otps (
    service_request_id UUID PRIMARY KEY REFERENCES public.service_requests(service_request_id) ON DELETE CASCADE,
    otp_code CHAR(4) NOT NULL,
    otp_hash TEXT NOT NULL,
    failed_attempts INTEGER NOT NULL DEFAULT 0,
    locked_until TIMESTAMPTZ,
    verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Commercial Projects, Multi-Worker Teams, Tasks & Escrow Milestones
CREATE TABLE IF NOT EXISTS public.projects (
    project_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID REFERENCES public.requirements(requirement_id) ON DELETE SET NULL,
    client_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    organization_id UUID REFERENCES public.organization_profiles(organization_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'Requested',
    deadline DATE,
    total_budget DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (total_budget >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.teams (
    team_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES public.projects(project_id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'Forming',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.team_members (
    team_member_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    team_id UUID NOT NULL REFERENCES public.teams(team_id) ON DELETE CASCADE,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    role_in_team VARCHAR(100) NOT NULL DEFAULT 'Specialist',
    is_team_leader BOOLEAN NOT NULL DEFAULT FALSE,
    allocation_type VARCHAR(20) NOT NULL DEFAULT 'PERCENTAGE' CHECK (allocation_type IN ('PERCENTAGE', 'FIXED_AMOUNT')),
    allocation_value DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (allocation_value >= 0),
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.tasks (
    task_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES public.projects(project_id) ON DELETE CASCADE,
    assigned_team_member_id UUID REFERENCES public.team_members(team_member_id) ON DELETE SET NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'Assigned',
    priority VARCHAR(20) NOT NULL DEFAULT 'Medium',
    deadline DATE,
    attachment_url TEXT,
    submission_notes TEXT,
    revision_notes TEXT,
    submitted_at TIMESTAMPTZ,
    submitted_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    escalated_to_admin BOOLEAN NOT NULL DEFAULT FALSE,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.project_milestones (
    milestone_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES public.projects(project_id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    sequence_no INTEGER NOT NULL DEFAULT 1,
    amount_bdt DECIMAL(12, 2) NOT NULL CHECK (amount_bdt > 0),
    commission_percent_snapshot DECIMAL(5, 4) NOT NULL DEFAULT 0.1500 CHECK (commission_percent_snapshot >= 0 AND commission_percent_snapshot <= 0.5000),
    skavia_fee_bdt DECIMAL(12, 2) GENERATED ALWAYS AS (ROUND(amount_bdt * commission_percent_snapshot, 2)) STORED,
    worker_pool_bdt DECIMAL(12, 2) GENERATED ALWAYS AS (ROUND(amount_bdt - ROUND(amount_bdt * commission_percent_snapshot, 2), 2)) STORED,
    status VARCHAR(30) NOT NULL DEFAULT 'Pending' CHECK (
        status IN ('Pending', 'AwaitingPayment', 'EscrowHeld', 'Submitted', 'ClientApproved', 'Released', 'Refunded')
    ),
    submitted_at TIMESTAMPTZ,
    submitted_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    revision_notes TEXT,
    approved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    released_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
