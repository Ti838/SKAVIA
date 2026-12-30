-- ==============================================================================
-- MIGRATION: TEAM LEADER, PROJECT COMPLETION, TASK PAYOUT & PUBLIC TEAM LISTING
-- Safe to re-run. No row-level security policy is changed.
-- ==============================================================================
BEGIN;

-- 1. The payout entered when a task is assigned.
ALTER TABLE public.tasks
    ADD COLUMN IF NOT EXISTS budget_weight DECIMAL(12, 2) NOT NULL DEFAULT 0 CHECK (budget_weight >= 0);

-- 2. Only the project client picks the Team Leader; a project has one.
CREATE OR REPLACE FUNCTION public.set_project_team_leader(
    p_project_id UUID,
    p_team_member_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.project_id = p_project_id AND p.client_id = v_uid
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the project owner can choose the Team Leader.');
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM public.team_members tm
        JOIN public.teams t ON t.team_id = tm.team_id
        WHERE tm.team_member_id = p_team_member_id AND t.project_id = p_project_id
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'This specialist is not on the project team.');
    END IF;

    UPDATE public.team_members tm
    SET is_team_leader = (tm.team_member_id = p_team_member_id)
    FROM public.teams t
    WHERE t.team_id = tm.team_id AND t.project_id = p_project_id;

    RETURN jsonb_build_object('success', true, 'team_member_id', p_team_member_id);
END;
$$;

REVOKE ALL ON FUNCTION public.set_project_team_leader(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_project_team_leader(UUID, UUID) TO authenticated;

-- 3. The client closes a project once work was paid out and nothing is held.
-- Reviews are only accepted for Completed projects.
CREATE OR REPLACE FUNCTION public.complete_project(p_project_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_project public.projects%ROWTYPE;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT * INTO v_project FROM public.projects WHERE project_id = p_project_id FOR UPDATE;
    IF NOT FOUND OR v_project.client_id IS DISTINCT FROM v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the project owner can complete this project.');
    END IF;
    IF v_project.status = 'Completed' THEN
        RETURN jsonb_build_object('success', true);
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM public.project_milestones
        WHERE project_id = p_project_id AND status = 'Released'
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Release at least one milestone before completing the project.');
    END IF;
    IF EXISTS (
        SELECT 1 FROM public.project_milestones
        WHERE project_id = p_project_id AND status IN ('EscrowHeld', 'Submitted', 'ClientApproved')
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Release the held milestones before completing the project.');
    END IF;

    UPDATE public.projects SET status = 'Completed', updated_at = NOW() WHERE project_id = p_project_id;
    RETURN jsonb_build_object('success', true);
END;
$$;

REVOKE ALL ON FUNCTION public.complete_project(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_project(UUID) TO authenticated;

-- 4. "Find a team" for signed-in people. Returns only what the public
-- marketplace profile already shows. The project id, client and budget stay
-- private, and a team named after its project is returned without a name.
CREATE OR REPLACE FUNCTION public.list_public_teams(p_limit INTEGER DEFAULT 50)
RETURNS TABLE (
    team_id UUID,
    project_id UUID,
    name TEXT,
    member_count INTEGER,
    completed_jobs INTEGER,
    rating_average NUMERIC,
    total_reviews INTEGER,
    skills TEXT[],
    location TEXT,
    is_available BOOLEAN
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT
        t.team_id,
        CASE WHEN public.is_team_participant(t.team_id, public.skavia_uid()) THEN t.project_id END,
        CASE
            WHEN public.is_team_participant(t.team_id, public.skavia_uid()) THEN t.name::TEXT
            WHEN t.name <> p.title || ' Team' THEN t.name::TEXT
        END,
        COUNT(*)::INTEGER,
        COALESCE(SUM(mp.completed_jobs), 0)::INTEGER,
        COALESCE(ROUND(
            SUM(mp.rating_average * mp.total_reviews) / NULLIF(SUM(mp.total_reviews), 0), 2
        ), 0)::NUMERIC,
        COALESCE(SUM(mp.total_reviews), 0)::INTEGER,
        COALESCE(
            array_agg(DISTINCT trim(mp.title)::TEXT) FILTER (WHERE trim(mp.title) <> ''),
            ARRAY[]::TEXT[]
        ),
        MIN(NULLIF(trim(mp.working_area), ''))::TEXT,
        COALESCE(bool_or(mp.is_available), FALSE)
    FROM public.teams t
    JOIN public.projects p ON p.project_id = t.project_id
    JOIN public.team_members tm ON tm.team_id = t.team_id
    JOIN public.marketplace_public_profiles mp ON mp.worker_profile_id = tm.worker_profile_id
    WHERE public.skavia_uid() IS NOT NULL
    GROUP BY t.team_id, p.title
    ORDER BY 5 DESC, t.created_at DESC
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 100);
$$;

REVOKE ALL ON FUNCTION public.list_public_teams(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_public_teams(INTEGER) TO authenticated;

COMMIT;
