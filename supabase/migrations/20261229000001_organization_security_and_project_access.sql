-- ==============================================================================
-- MIGRATION: ORGANIZATION SECURITY HARDENING, PROJECT ACCESS & SAFE MEMBER VIEW
-- Phase 2C: Enforce active organization/membership checks, protect final Owner,
-- connect organization_id to project/team RLS, and provide minimal member RPC.
-- ==============================================================================

-- 1. Harden is_organization_participant to require op.is_active = TRUE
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
    SELECT (
        p_user_id = public.skavia_uid()
        OR COALESCE(auth.role(), '') = 'service_role'
        OR public.is_skavia_admin()
    ) AND EXISTS (
        SELECT 1
        FROM public.organization_profiles AS op
        WHERE op.organization_id = p_organization_id
          AND op.is_active = TRUE
          AND (
              op.owner_user_id = p_user_id
              OR (
                  NOT p_owner_only
                  AND EXISTS (
                      SELECT 1
                      FROM public.organization_members AS om
                      WHERE om.organization_id = op.organization_id
                        AND om.user_id = p_user_id
                        AND om.status = 'Active'
                  )
              )
          )
    );
$$;

REVOKE ALL ON FUNCTION public.is_organization_participant(UUID, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_organization_participant(UUID, TEXT, BOOLEAN) TO authenticated, service_role;

-- 2. Protect final Owner from removal/demotion and prevent non-Owner escalation
CREATE OR REPLACE FUNCTION public.protect_organization_owner_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_org_exists BOOLEAN;
    v_other_active_owners INTEGER;
    v_is_org_owner BOOLEAN;
BEGIN
    IF COALESCE(auth.role(), '') = 'service_role' OR public.is_skavia_admin() THEN
        RETURN COALESCE(NEW, OLD);
    END IF;

    IF TG_OP IN ('INSERT', 'UPDATE') AND NEW.org_role = 'Owner' THEN
        SELECT EXISTS (
            SELECT 1 FROM public.organization_profiles op
            WHERE op.organization_id = NEW.organization_id
              AND op.owner_user_id = v_uid
              AND op.is_active = TRUE
        ) INTO v_is_org_owner;
        IF NOT v_is_org_owner THEN
            RAISE EXCEPTION 'Only the active organization owner can assign the Owner role.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    IF TG_OP IN ('UPDATE', 'DELETE') AND OLD.org_role = 'Owner' AND OLD.status = 'Active' THEN
        -- Allow cascade delete when the parent organization_profiles row is being removed
        SELECT EXISTS (
            SELECT 1 FROM public.organization_profiles op
            WHERE op.organization_id = OLD.organization_id
        ) INTO v_org_exists;

        IF v_org_exists AND (
            TG_OP = 'DELETE'
            OR NEW.org_role <> 'Owner'
            OR NEW.status <> 'Active'
        ) THEN
            SELECT COUNT(*) INTO v_other_active_owners
            FROM public.organization_members om
            WHERE om.organization_id = OLD.organization_id
              AND om.member_id <> OLD.member_id
              AND om.org_role = 'Owner'
              AND om.status = 'Active';

            IF v_other_active_owners = 0 THEN
                RAISE EXCEPTION 'Cannot remove or demote the final active organization owner.'
                    USING ERRCODE = '23514';
            END IF;
        END IF;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;

REVOKE ALL ON FUNCTION public.protect_organization_owner_integrity() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_organization_owner_integrity ON public.organization_members;
CREATE TRIGGER trg_protect_organization_owner_integrity
    BEFORE INSERT OR UPDATE OR DELETE ON public.organization_members
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_organization_owner_integrity();

-- 3. Connect organization_id to is_project_participant & is_team_participant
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
    SELECT (
        p_user_id = public.skavia_uid()
        OR COALESCE(auth.role(), '') = 'service_role'
        OR public.is_skavia_admin()
    ) AND (
        EXISTS (
            SELECT 1 FROM public.projects AS p
            WHERE p.project_id = p_project_id AND p.client_id = p_user_id
        )
        OR EXISTS (
            SELECT 1
            FROM public.projects AS p
            JOIN public.organization_profiles AS op ON op.organization_id = p.organization_id
            WHERE p.project_id = p_project_id
              AND p.organization_id IS NOT NULL
              AND op.is_active = TRUE
              AND (
                  op.owner_user_id = p_user_id
                  OR EXISTS (
                      SELECT 1
                      FROM public.organization_members AS om
                      WHERE om.organization_id = op.organization_id
                        AND om.user_id = p_user_id
                        AND om.status = 'Active'
                        AND (
                            NOT p_leader_or_owner_only
                            OR om.org_role IN ('Owner', 'Admin', 'Manager')
                        )
                  )
              )
        )
        OR EXISTS (
            SELECT 1
            FROM public.teams AS t
            JOIN public.team_members AS tm ON tm.team_id = t.team_id
            JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
            WHERE t.project_id = p_project_id
              AND wp.user_id = p_user_id
              AND (NOT p_leader_or_owner_only OR tm.is_team_leader = TRUE)
        )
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
    SELECT (
        p_user_id = public.skavia_uid()
        OR COALESCE(auth.role(), '') = 'service_role'
        OR public.is_skavia_admin()
    ) AND (
        EXISTS (
            SELECT 1
            FROM public.teams AS t
            JOIN public.projects AS p ON p.project_id = t.project_id
            WHERE t.team_id = p_team_id AND p.client_id = p_user_id
        )
        OR EXISTS (
            SELECT 1
            FROM public.teams AS t
            JOIN public.projects AS p ON p.project_id = t.project_id
            JOIN public.organization_profiles AS op ON op.organization_id = p.organization_id
            WHERE t.team_id = p_team_id
              AND p.organization_id IS NOT NULL
              AND op.is_active = TRUE
              AND (
                  op.owner_user_id = p_user_id
                  OR EXISTS (
                      SELECT 1
                      FROM public.organization_members AS om
                      WHERE om.organization_id = op.organization_id
                        AND om.user_id = p_user_id
                        AND om.status = 'Active'
                  )
              )
        )
        OR EXISTS (
            SELECT 1
            FROM public.team_members AS tm
            JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
            WHERE tm.team_id = p_team_id AND wp.user_id = p_user_id
        )
    );
$$;

-- 4. Safe co-member identity RPC (minimal fields, no unrelated PII exposure)
CREATE OR REPLACE FUNCTION public.get_organization_members_for_app(
    p_organization_id UUID
)
RETURNS TABLE (
    member_id UUID,
    user_id TEXT,
    org_role VARCHAR(30),
    status VARCHAR(20),
    joined_at TIMESTAMPTZ,
    full_name TEXT,
    email TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_caller_can_view_all BOOLEAN;
BEGIN
    IF v_uid IS NULL OR NOT public.is_organization_participant(p_organization_id, v_uid, FALSE) THEN
        RETURN;
    END IF;

    SELECT (
        EXISTS (
            SELECT 1 FROM public.organization_profiles op
            WHERE op.organization_id = p_organization_id
              AND op.owner_user_id = v_uid
              AND op.is_active = TRUE
        )
        OR EXISTS (
            SELECT 1 FROM public.organization_members om
            WHERE om.organization_id = p_organization_id
              AND om.user_id = v_uid
              AND om.status = 'Active'
              AND om.org_role IN ('Owner', 'Admin')
        )
    ) INTO v_caller_can_view_all;

    RETURN QUERY
    SELECT
        om.member_id,
        om.user_id,
        om.org_role,
        om.status,
        om.joined_at,
        COALESCE(NULLIF(trim(u.full_name), ''), 'SKAVIA Member')::TEXT AS full_name,
        CASE
            WHEN v_caller_can_view_all OR om.user_id = v_uid THEN u.email::TEXT
            ELSE NULL::TEXT
        END AS email
    FROM public.organization_members om
    LEFT JOIN public.users u ON u.user_id = om.user_id
    WHERE om.organization_id = p_organization_id
      AND (v_caller_can_view_all OR om.user_id = v_uid)
    ORDER BY om.joined_at ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_organization_members_for_app(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_organization_members_for_app(UUID) TO authenticated, service_role;
