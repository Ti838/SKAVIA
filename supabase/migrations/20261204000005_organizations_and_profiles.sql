-- ==============================================================================
-- MIGRATION 05: ORGANIZATIONS, CUSTOMER & WORKER PROFILES, KYC & PUBLIC VIEW
-- Domain: Unified Organization Accounts, Worker Capabilities, Verifications
-- ==============================================================================

-- 1. Organization Profiles (Matches DatabaseTables.organizationProfiles & Phase 10 Org Domain)
CREATE TABLE IF NOT EXISTS public.organization_profiles (
    organization_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    name VARCHAR(200) NOT NULL,
    legal_name VARCHAR(200),
    registration_number VARCHAR(100),
    trade_license VARCHAR(100),
    tax_bin VARCHAR(100),
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    industry VARCHAR(100),
    contact_email VARCHAR(150),
    contact_phone VARCHAR(30),
    headquarters_address TEXT,
    logo_url TEXT,
    verification_status VARCHAR(30) NOT NULL DEFAULT 'Pending' CHECK (
        verification_status IN ('Pending', 'Verified', 'Rejected', 'Suspended')
    ),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Organization Members & Internal Roles
CREATE TABLE IF NOT EXISTS public.organization_members (
    member_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES public.organization_profiles(organization_id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    org_role VARCHAR(30) NOT NULL DEFAULT 'Member' CHECK (org_role IN ('Owner', 'Admin', 'Manager', 'Member')),
    invited_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Active' CHECK (status IN ('Invited', 'Active', 'Suspended')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (organization_id, user_id)
);

-- 3. Customer & Unified Business Client Profiles
CREATE TABLE IF NOT EXISTS public.customer_profiles (
    customer_profile_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL UNIQUE REFERENCES public.users(user_id) ON DELETE CASCADE,
    organization_id UUID REFERENCES public.organization_profiles(organization_id) ON DELETE SET NULL,
    customer_type VARCHAR(30) NOT NULL DEFAULT 'Individual',
    company_name VARCHAR(150),
    trade_license VARCHAR(100),
    billing_address TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Skilled Worker Profiles
CREATE TABLE IF NOT EXISTS public.worker_profiles (
    worker_profile_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL UNIQUE REFERENCES public.users(user_id) ON DELETE CASCADE,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    category_id UUID REFERENCES public.categories(category_id) ON DELETE SET NULL,
    title VARCHAR(150) NOT NULL,
    bio TEXT,
    location VARCHAR(150) NOT NULL DEFAULT 'Dhaka',
    working_area VARCHAR(200) NOT NULL DEFAULT 'All Dhaka City',
    expected_rate DECIMAL(10, 2) NOT NULL DEFAULT 0.00 CHECK (expected_rate >= 0),
    years_experience INTEGER NOT NULL DEFAULT 1 CHECK (years_experience >= 0),
    verification_status VARCHAR(30) NOT NULL DEFAULT 'Pending',
    rating_average DECIMAL(3, 2) NOT NULL DEFAULT 0.00,
    total_reviews INTEGER NOT NULL DEFAULT 0,
    completed_jobs INTEGER NOT NULL DEFAULT 0,
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Worker Skills, Portfolio, Certificates & Availability
CREATE TABLE IF NOT EXISTS public.worker_skills (
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    skill_id UUID NOT NULL REFERENCES public.skills(skill_id) ON DELETE CASCADE,
    proficiency_level VARCHAR(20) DEFAULT 'Expert',
    years_experience INTEGER DEFAULT 1,
    PRIMARY KEY (worker_profile_id, skill_id)
);

CREATE TABLE IF NOT EXISTS public.portfolio_items (
    portfolio_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    title VARCHAR(150) NOT NULL,
    description TEXT,
    image_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.certificates (
    certificate_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    title VARCHAR(150) NOT NULL,
    issuing_authority VARCHAR(150) NOT NULL,
    document_url TEXT NOT NULL,
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    issued_date DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.availability_slots (
    slot_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    day_of_week INTEGER NOT NULL CHECK (day_of_week >= 0 AND day_of_week <= 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    is_booked BOOLEAN NOT NULL DEFAULT FALSE
);

-- 6. KYC Verification Submissions (with verified FK to worker_profiles)
CREATE TABLE IF NOT EXISTS public.verifications (
    verification_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    document_type VARCHAR(50) NOT NULL,
    document_number VARCHAR(100) NOT NULL,
    document_file_url TEXT NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'Approved', 'Rejected')),
    reviewed_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    review_notes TEXT,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. Public Marketplace Profiles View (Security Invoker enforces caller RLS; no PII leaked)
CREATE OR REPLACE VIEW public.marketplace_public_profiles
WITH (security_invoker = true) AS
SELECT
    wp.worker_profile_id,
    wp.user_id,
    u.full_name,
    u.full_name AS display_name,
    u.avatar_url,
    wp.branch_id,
    b.name AS branch_name,
    b.code AS branch_code,
    wp.category_id,
    c.name AS category_name,
    wp.title,
    wp.bio,
    wp.location,
    wp.working_area,
    wp.expected_rate,
    wp.years_experience,
    wp.verification_status,
    wp.rating_average,
    wp.total_reviews,
    wp.completed_jobs,
    wp.is_available,
    wp.created_at,
    wp.updated_at
FROM public.worker_profiles wp
JOIN public.users u ON u.user_id = wp.user_id
LEFT JOIN public.branches b ON b.branch_id = wp.branch_id
LEFT JOIN public.categories c ON c.category_id = wp.category_id
WHERE u.status = 'Active'
  AND u.account_status = 'active';
