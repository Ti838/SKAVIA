-- ==============================================================================
-- MIGRATION 14: STORAGE FEED MEDIA POLICY, LEGACY BUCKET PRIVACY & TRIGGER EXEC
-- ==============================================================================

-- 1. Lock legacy unused buckets to private so private assets cannot bypass RLS
UPDATE storage.buckets
SET public = FALSE
WHERE id IN ('certificates', 'attachments', 'portfolios');

-- 2. Allow authenticated marketplace/feed viewers to resolve requirement & feed images
--    stored in project-files/{uid}/requirements/... or {uid}/posts/...
DROP POLICY IF EXISTS "Project Files Participant Read" ON storage.objects;
CREATE POLICY "Project Files Participant Read" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'project-files'
        AND (
            (storage.foldername(name))[1] = (SELECT public.skavia_uid())
            OR EXISTS (
                SELECT 1 FROM public.projects p
                LEFT JOIN public.teams t ON t.project_id = p.project_id
                LEFT JOIN public.team_members tm ON tm.team_id = t.team_id
                LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
                WHERE p.project_id::text = (storage.foldername(name))[1]
                  AND (p.client_id = (SELECT public.skavia_uid()) OR wp.user_id = (SELECT public.skavia_uid()))
            )
            OR (storage.foldername(name))[2] IN ('portfolio', 'requirements', 'posts')
        )
    );

-- 3. Restrict internal trigger functions from direct REST/RPC execution
REVOKE ALL ON FUNCTION public.prevent_audit_log_mutation() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prevent_commission_ledger_mutation() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.protect_users_privileged_fields() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.protect_worker_profiles_privileged_fields() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.fn_protect_service_request_privileged_fields() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.fn_touch_tasks_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.fn_assign_service_request_otp() FROM PUBLIC, anon, authenticated;
