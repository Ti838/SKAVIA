-- ==============================================================================
-- MIGRATION 13: STRUCTURED SUPABASE STORAGE BUCKETS & ACCESS POLICIES
-- Architecture: Domain-isolated buckets replacing flat uploads:
--   - user-profiles       ({user_id}/avatar/, {user_id}/cover/, {user_id}/verification-documents/)
--   - organization-assets ({organization_id}/logo/, {organization_id}/documents/, {organization_id}/gallery/)
--   - project-files       ({project_id}/attachments/, {project_id}/deliverables/, {user_id}/portfolio/)
--   - message-attachments ({conversation_id}/attachments/)
--   - system-assets       (Public platform assets)
--   - app-releases        (Private admin-gated OTA APK builds)
-- ==============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
    ('user-profiles', 'user-profiles', FALSE, 10485760, ARRAY['image/png', 'image/jpeg', 'image/webp', 'application/pdf']::text[]),
    ('organization-assets', 'organization-assets', FALSE, 10485760, ARRAY['image/png', 'image/jpeg', 'image/webp', 'application/pdf']::text[]),
    ('project-files', 'project-files', FALSE, 20971520, NULL),
    ('message-attachments', 'message-attachments', FALSE, 20971520, ARRAY['image/png', 'image/jpeg', 'image/webp', 'application/pdf']::text[]),
    ('system-assets', 'system-assets', TRUE, 10485760, ARRAY['image/png', 'image/jpeg', 'image/webp', 'image/svg+xml']::text[]),
    ('app-releases', 'app-releases', FALSE, 157286400, ARRAY['application/vnd.android.package-archive', 'application/octet-stream']::text[])
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- 1. user-profiles: Avatars/Covers readable by authenticated users; verification-documents strictly owner/service_role
DROP POLICY IF EXISTS "User Profiles Read Scoped" ON storage.objects;
CREATE POLICY "User Profiles Read Scoped" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'user-profiles'
        AND (
            (storage.foldername(name))[1] = (SELECT public.skavia_uid())
            OR (storage.foldername(name))[2] IN ('avatar', 'cover')
        )
    );

DROP POLICY IF EXISTS "User Profiles Owner Write" ON storage.objects;
CREATE POLICY "User Profiles Owner Write" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id = 'user-profiles'
        AND (storage.foldername(name))[1] = (SELECT public.skavia_uid())
        AND (storage.foldername(name))[2] IN ('avatar', 'cover', 'verification-documents', 'certificates')
    );

DROP POLICY IF EXISTS "User Profiles Owner Update" ON storage.objects;
CREATE POLICY "User Profiles Owner Update" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'user-profiles' AND (storage.foldername(name))[1] = (SELECT public.skavia_uid()));

DROP POLICY IF EXISTS "User Profiles Owner Delete" ON storage.objects;
CREATE POLICY "User Profiles Owner Delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'user-profiles' AND (storage.foldername(name))[1] = (SELECT public.skavia_uid()));

-- 2. organization-assets: Members read logo/gallery; Owners/Admins manage and view private documents
DROP POLICY IF EXISTS "Organization Assets Read Scoped" ON storage.objects;
CREATE POLICY "Organization Assets Read Scoped" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'organization-assets'
        AND EXISTS (
            SELECT 1 FROM public.organization_profiles op
            LEFT JOIN public.organization_members om
              ON om.organization_id = op.organization_id AND om.user_id = (SELECT public.skavia_uid()) AND om.status = 'Active'
            WHERE op.organization_id::text = (storage.foldername(name))[1]
              AND (
                  op.owner_user_id = (SELECT public.skavia_uid())
                  OR om.org_role IN ('Owner', 'Admin', 'Manager')
                  OR (om.user_id IS NOT NULL AND (storage.foldername(name))[2] IN ('logo', 'gallery'))
              )
        )
    );

DROP POLICY IF EXISTS "Organization Assets Admin Write" ON storage.objects;
DROP POLICY IF EXISTS "Organization Assets Admin Insert" ON storage.objects;
CREATE POLICY "Organization Assets Admin Insert" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id = 'organization-assets'
        AND EXISTS (
            SELECT 1 FROM public.organization_profiles op
            LEFT JOIN public.organization_members om
              ON om.organization_id = op.organization_id AND om.user_id = (SELECT public.skavia_uid()) AND om.status = 'Active'
            WHERE op.organization_id::text = (storage.foldername(name))[1]
              AND (op.owner_user_id = (SELECT public.skavia_uid()) OR om.org_role IN ('Owner', 'Admin'))
        )
    );

DROP POLICY IF EXISTS "Organization Assets Admin Update" ON storage.objects;
CREATE POLICY "Organization Assets Admin Update" ON storage.objects
    FOR UPDATE TO authenticated
    USING (
        bucket_id = 'organization-assets'
        AND EXISTS (
            SELECT 1 FROM public.organization_profiles op
            LEFT JOIN public.organization_members om
              ON om.organization_id = op.organization_id AND om.user_id = (SELECT public.skavia_uid()) AND om.status = 'Active'
            WHERE op.organization_id::text = (storage.foldername(name))[1]
              AND (op.owner_user_id = (SELECT public.skavia_uid()) OR om.org_role IN ('Owner', 'Admin'))
        )
    );

DROP POLICY IF EXISTS "Organization Assets Admin Delete" ON storage.objects;
CREATE POLICY "Organization Assets Admin Delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (
        bucket_id = 'organization-assets'
        AND EXISTS (
            SELECT 1 FROM public.organization_profiles op
            LEFT JOIN public.organization_members om
              ON om.organization_id = op.organization_id AND om.user_id = (SELECT public.skavia_uid()) AND om.status = 'Active'
            WHERE op.organization_id::text = (storage.foldername(name))[1]
              AND (op.owner_user_id = (SELECT public.skavia_uid()) OR om.org_role IN ('Owner', 'Admin'))
        )
    );

-- 3. project-files: Project clients/team members + requirement/portfolio owners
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
            OR (storage.foldername(name))[2] = 'portfolio'
        )
    );

DROP POLICY IF EXISTS "Project Files Authorized Write" ON storage.objects;
CREATE POLICY "Project Files Authorized Write" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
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
        )
    );

DROP POLICY IF EXISTS "Project Files Authorized Delete" ON storage.objects;
CREATE POLICY "Project Files Authorized Delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (
        bucket_id = 'project-files'
        AND (
            (storage.foldername(name))[1] = (SELECT public.skavia_uid())
            OR EXISTS (
                SELECT 1 FROM public.projects p
                WHERE p.project_id::text = (storage.foldername(name))[1]
                  AND p.client_id = (SELECT public.skavia_uid())
            )
        )
    );

-- 4. message-attachments: Strictly scoped to active conversation participants
DROP POLICY IF EXISTS "Message Attachments Participant Access" ON storage.objects;
CREATE POLICY "Message Attachments Participant Access" ON storage.objects
    FOR ALL TO authenticated
    USING (
        bucket_id = 'message-attachments'
        AND EXISTS (
            SELECT 1 FROM public.conversations c
            WHERE c.conversation_id::text = (storage.foldername(name))[1]
              AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)
        )
    )
    WITH CHECK (
        bucket_id = 'message-attachments'
        AND EXISTS (
            SELECT 1 FROM public.conversations c
            WHERE c.conversation_id::text = (storage.foldername(name))[1]
              AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)
        )
    );

-- 5. system-assets: Public read, backend service_role write only
DROP POLICY IF EXISTS "System Assets Public Read" ON storage.objects;
CREATE POLICY "System Assets Public Read" ON storage.objects
    FOR SELECT USING (bucket_id = 'system-assets');
