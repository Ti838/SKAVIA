-- ==============================================================================
-- MIGRATION 16: BREAK MUTUAL RLS RECURSION ON PROJECTS/TEAMS AND ORGANIZATIONS
-- Introduces STABLE SECURITY DEFINER membership predicates so RLS policies on
-- projects, teams, team_members, tasks, project_milestones, organization_profiles,
-- and organization_members never trigger SQLSTATE 42P17 mutual recursion.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.is_project_participant(
    p_project_id UUID,
    p_user_id TEXT,
    p_leader_or_owner_only BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.project_id = p_project_id
          AND p.client_id = p_user_id
    )
    OR EXISTS (
        SELECT 1
        FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE t.project_id = p_project_id
          AND wp.user_id = p_user_id
          AND (NOT p_leader_or_owner_only OR tm.is_team_leader = TRUE)
    );
$$;

CREATE OR REPLACE FUNCTION public.is_team_participant(
    p_team_id UUID,
    p_user_id TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.teams t
        JOIN public.projects p ON p.project_id = t.project_id
        WHERE t.team_id = p_team_id
          AND p.client_id = p_user_id
    )
    OR EXISTS (
        SELECT 1
        FROM public.team_members tm
        JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE tm.team_id = p_team_id
          AND wp.user_id = p_user_id
    );
$$;

CREATE OR REPLACE FUNCTION public.is_organization_participant(
    p_organization_id UUID,
    p_user_id TEXT,
    p_owner_only BOOLEAN DEFAULT FALSE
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
          AND op.owner_user_id = p_user_id
    )
    OR (
        NOT p_owner_only
        AND EXISTS (
            SELECT 1 FROM public.organization_members om
            WHERE om.organization_id = p_organization_id
              AND om.user_id = p_user_id
              AND om.status = 'Active'
        )
    );
$$;

REVOKE ALL ON FUNCTION public.is_project_participant(UUID, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_project_participant(UUID, TEXT, BOOLEAN) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_team_participant(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_team_participant(UUID, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_organization_participant(UUID, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_organization_participant(UUID, TEXT, BOOLEAN) TO authenticated, service_role;

-- Replace organization policies cleanly
DROP POLICY IF EXISTS "Organizations Member Read" ON public.organization_profiles;
CREATE POLICY "Organizations Member Read" ON public.organization_profiles
    FOR SELECT TO authenticated
    USING (public.is_organization_participant(organization_id, (SELECT public.skavia_uid()), FALSE));

DROP POLICY IF EXISTS "Org Members Participant Read" ON public.organization_members;
CREATE POLICY "Org Members Participant Read" ON public.organization_members
    FOR SELECT TO authenticated
    USING (
        user_id = (SELECT public.skavia_uid())
        OR public.is_organization_participant(organization_id, (SELECT public.skavia_uid()), TRUE)
    );

DROP POLICY IF EXISTS "Org Members Owner Insert" ON public.organization_members;
CREATE POLICY "Org Members Owner Insert" ON public.organization_members
    FOR INSERT TO authenticated
    WITH CHECK (public.is_organization_participant(organization_id, (SELECT public.skavia_uid()), TRUE));

DROP POLICY IF EXISTS "Org Members Owner Update" ON public.organization_members;
CREATE POLICY "Org Members Owner Update" ON public.organization_members
    FOR UPDATE TO authenticated
    USING (public.is_organization_participant(organization_id, (SELECT public.skavia_uid()), TRUE));

DROP POLICY IF EXISTS "Org Members Owner Delete" ON public.organization_members;
CREATE POLICY "Org Members Owner Delete" ON public.organization_members
    FOR DELETE TO authenticated
    USING (public.is_organization_participant(organization_id, (SELECT public.skavia_uid()), TRUE));

-- Replace projects, teams, team_members, tasks, project_milestones policies cleanly
DROP POLICY IF EXISTS "Projects Participant Read" ON public.projects;
CREATE POLICY "Projects Participant Read" ON public.projects
    FOR SELECT TO authenticated
    USING (public.is_project_participant(project_id, (SELECT public.skavia_uid()), FALSE));

DROP POLICY IF EXISTS "Teams Read" ON public.teams;
CREATE POLICY "Teams Read" ON public.teams
    FOR SELECT TO authenticated
    USING (public.is_team_participant(team_id, (SELECT public.skavia_uid())));

DROP POLICY IF EXISTS "Team Members Read" ON public.team_members;
CREATE POLICY "Team Members Read" ON public.team_members
    FOR SELECT TO authenticated
    USING (public.is_team_participant(team_id, (SELECT public.skavia_uid())));

DROP POLICY IF EXISTS "Tasks Read" ON public.tasks;
CREATE POLICY "Tasks Read" ON public.tasks
    FOR SELECT TO authenticated
    USING (public.is_project_participant(project_id, (SELECT public.skavia_uid()), FALSE));

DROP POLICY IF EXISTS "Tasks Client Or Leader Insert" ON public.tasks;
CREATE POLICY "Tasks Client Or Leader Insert" ON public.tasks
    FOR INSERT TO authenticated
    WITH CHECK (public.is_project_participant(project_id, (SELECT public.skavia_uid()), TRUE));

DROP POLICY IF EXISTS "Tasks Client Or Leader Update" ON public.tasks;
CREATE POLICY "Tasks Client Or Leader Update" ON public.tasks
    FOR UPDATE TO authenticated
    USING (public.is_project_participant(project_id, (SELECT public.skavia_uid()), TRUE))
    WITH CHECK (public.is_project_participant(project_id, (SELECT public.skavia_uid()), TRUE));

DROP POLICY IF EXISTS "Project Milestones Participant Read" ON public.project_milestones;
CREATE POLICY "Project Milestones Participant Read" ON public.project_milestones
    FOR SELECT TO authenticated
    USING (public.is_project_participant(project_id, (SELECT public.skavia_uid()), FALSE));

DROP POLICY IF EXISTS "Project Milestones Client Insert" ON public.project_milestones;
CREATE POLICY "Project Milestones Client Insert" ON public.project_milestones
    FOR INSERT TO authenticated
    WITH CHECK (EXISTS (SELECT 1 FROM public.projects p WHERE p.project_id = project_milestones.project_id AND p.client_id = (SELECT public.skavia_uid())));
