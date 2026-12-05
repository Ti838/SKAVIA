-- ==============================================================================
-- MIGRATION 06: MARKETPLACE REQUIREMENTS, FEED INTERACTIONS & MATCHING
-- Domain: Customer Requirements, Skills Demand, Rule-Based Matching & Community Bids
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.requirements (
    requirement_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    submitted_by TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    organization_id UUID REFERENCES public.organization_profiles(organization_id) ON DELETE SET NULL,
    branch_id UUID REFERENCES public.branches(branch_id) ON DELETE SET NULL,
    category_id UUID REFERENCES public.categories(category_id) ON DELETE SET NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    requirement_type VARCHAR(30) NOT NULL DEFAULT 'Simple' CHECK (requirement_type IN ('Simple', 'Complex')),
    urgency VARCHAR(20) NOT NULL DEFAULT 'Medium' CHECK (urgency IN ('Low', 'Medium', 'High', 'Emergency')),
    location VARCHAR(150) NOT NULL,
    required_date DATE,
    budget DECIMAL(10, 2) NOT NULL DEFAULT 0.00 CHECK (budget >= 0),
    attachment_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    status VARCHAR(30) NOT NULL DEFAULT 'Open',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.requirement_skills (
    requirement_id UUID NOT NULL REFERENCES public.requirements(requirement_id) ON DELETE CASCADE,
    skill_id UUID NOT NULL REFERENCES public.skills(skill_id) ON DELETE CASCADE,
    importance_weight DECIMAL(3, 2) NOT NULL DEFAULT 1.00,
    PRIMARY KEY (requirement_id, skill_id)
);

CREATE TABLE IF NOT EXISTS public.match_results (
    match_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID NOT NULL REFERENCES public.requirements(requirement_id) ON DELETE CASCADE,
    worker_profile_id UUID NOT NULL REFERENCES public.worker_profiles(worker_profile_id) ON DELETE CASCADE,
    match_score DECIMAL(5, 2) NOT NULL,
    rank_position INTEGER NOT NULL,
    skill_score DECIMAL(5, 2),
    distance_score DECIMAL(5, 2),
    rating_score DECIMAL(5, 2),
    rate_score DECIMAL(5, 2),
    experience_score DECIMAL(5, 2) DEFAULT 0.00,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.post_comments (
    comment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID NOT NULL REFERENCES public.requirements(requirement_id) ON DELETE CASCADE,
    author_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    body TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.post_likes (
    requirement_id UUID NOT NULL REFERENCES public.requirements(requirement_id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (requirement_id, user_id)
);
