-- ==============================================================================
-- MIGRATION 17: PRODUCTION COMPLETENESS, SECURITY HARDENING & SCHEDULING
-- 1. requirement_analyses (AI/Rule intelligence persistence)
-- 2. file_metadata (centralized ownership & MIME/size tracking)
-- 3. worker_profiles payout destination preferences
-- 4. Review ownership/uniqueness + reputations.completed_jobs sync
-- 5. Chat conversation participant relationship & message read-receipt lock
-- 6. pg_cron hourly cleanup of expired OTP/WebAuthn challenges
-- ==============================================================================

-- 1. Requirement Intelligence Persistence Table
CREATE TABLE IF NOT EXISTS public.requirement_analyses (
    analysis_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID REFERENCES public.requirements(requirement_id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    category_name VARCHAR(120),
    candidate_skills JSONB NOT NULL DEFAULT '[]'::jsonb,
    clarifying_questions JSONB NOT NULL DEFAULT '[]'::jsonb,
    requirement_type VARCHAR(20),
    urgency VARCHAR(20),
    extracted_location TEXT,
    estimated_budget DECIMAL(12, 2),
    provider VARCHAR(40) NOT NULL DEFAULT 'local_rule_fallback',
    is_ai_assisted BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_requirement_analyses_req
    ON public.requirement_analyses(requirement_id, created_at DESC);

ALTER TABLE public.requirement_analyses ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Requirement Analyses Owner Read" ON public.requirement_analyses;
CREATE POLICY "Requirement Analyses Owner Read" ON public.requirement_analyses
    FOR SELECT TO authenticated
    USING (user_id = (SELECT public.skavia_uid()));

DROP POLICY IF EXISTS "Requirement Analyses Owner Insert" ON public.requirement_analyses;
CREATE POLICY "Requirement Analyses Owner Insert" ON public.requirement_analyses
    FOR INSERT TO authenticated
    WITH CHECK (user_id = (SELECT public.skavia_uid()));

-- 2. Centralized File Metadata Registry
CREATE TABLE IF NOT EXISTS public.file_metadata (
    file_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    bucket_id VARCHAR(80) NOT NULL,
    object_path TEXT NOT NULL,
    mime_type VARCHAR(120),
    file_size_bytes BIGINT CHECK (file_size_bytes IS NULL OR file_size_bytes >= 0),
    sha256_hash VARCHAR(64),
    entity_type VARCHAR(60),
    entity_id TEXT,
    is_private BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (bucket_id, object_path)
);

CREATE INDEX IF NOT EXISTS idx_file_metadata_owner ON public.file_metadata(owner_user_id, created_at DESC);
ALTER TABLE public.file_metadata ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "File Metadata Owner Access" ON public.file_metadata;
CREATE POLICY "File Metadata Owner Access" ON public.file_metadata
    FOR ALL TO authenticated
    USING (owner_user_id = (SELECT public.skavia_uid()))
    WITH CHECK (owner_user_id = (SELECT public.skavia_uid()));

-- 3. Saved Worker Payout Preferences
ALTER TABLE public.worker_profiles
    ADD COLUMN IF NOT EXISTS preferred_payout_channel VARCHAR(30) CHECK (
        preferred_payout_channel IS NULL OR preferred_payout_channel IN ('bKash', 'Nagad', 'BankTransfer')
    ),
    ADD COLUMN IF NOT EXISTS preferred_payout_account_masked VARCHAR(60);

-- 4. Review Integrity + Reputations Completed Jobs Sync
CREATE UNIQUE INDEX IF NOT EXISTS uq_reviews_client_service_request
    ON public.reviews (client_id, service_request_id)
    WHERE service_request_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_reviews_client_project
    ON public.reviews (client_id, project_id)
    WHERE project_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.sync_worker_reputation_completed_jobs()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    INSERT INTO public.reputations (
        worker_profile_id,
        overall_score,
        completed_jobs,
        total_ratings,
        badge_level,
        updated_at
    )
    VALUES (
        NEW.worker_profile_id,
        COALESCE(NEW.rating_average, 5.00),
        COALESCE(NEW.completed_jobs, 0),
        COALESCE(NEW.total_reviews, 0),
        CASE
            WHEN COALESCE(NEW.rating_average, 0) >= 4.8 AND COALESCE(NEW.total_reviews, 0) >= 5 THEN 'Top Rated Elite'
            WHEN COALESCE(NEW.rating_average, 0) >= 4.5 AND COALESCE(NEW.total_reviews, 0) >= 3 THEN 'Top Rated Specialist'
            WHEN COALESCE(NEW.total_reviews, 0) > 0 THEN 'Verified Specialist'
            ELSE 'New Specialist'
        END,
        NOW()
    )
    ON CONFLICT (worker_profile_id) DO UPDATE
    SET completed_jobs = GREATEST(public.reputations.completed_jobs, EXCLUDED.completed_jobs),
        updated_at = NOW();

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_worker_reputation_completed_jobs() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_sync_worker_reputation_completed_jobs ON public.worker_profiles;
CREATE TRIGGER trg_sync_worker_reputation_completed_jobs
    AFTER INSERT OR UPDATE OF completed_jobs ON public.worker_profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_worker_reputation_completed_jobs();

CREATE OR REPLACE FUNCTION public.submit_worker_review(
    p_worker_profile_id UUID,
    p_rating INTEGER,
    p_comment TEXT DEFAULT NULL,
    p_service_request_id UUID DEFAULT NULL,
    p_project_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_avg DECIMAL(3, 2);
    v_count INTEGER;
    v_completed_jobs INTEGER := 0;
    v_badge VARCHAR(50);
    v_review_id UUID;
    v_eligible BOOLEAN := FALSE;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF p_rating < 1 OR p_rating > 5 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Rating must be between 1 and 5.');
    END IF;

    IF p_service_request_id IS NOT NULL THEN
        SELECT EXISTS (
            SELECT 1 FROM public.service_requests sr
            WHERE sr.service_request_id = p_service_request_id
              AND sr.client_id = v_uid
              AND sr.worker_profile_id = p_worker_profile_id
              AND sr.status = 'Completed'
        ) INTO v_eligible;
    ELSIF p_project_id IS NOT NULL THEN
        SELECT EXISTS (
            SELECT 1
            FROM public.projects p
            JOIN public.teams t ON t.project_id = p.project_id
            JOIN public.team_members tm ON tm.team_id = t.team_id
            WHERE p.project_id = p_project_id
              AND p.client_id = v_uid
              AND tm.worker_profile_id = p_worker_profile_id
        ) INTO v_eligible;
    ELSE
        SELECT EXISTS (
            SELECT 1 FROM public.service_requests sr
            WHERE sr.client_id = v_uid
              AND sr.worker_profile_id = p_worker_profile_id
              AND sr.status = 'Completed'
        ) INTO v_eligible;
    END IF;

    IF NOT v_eligible THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Only clients with a completed booking or active project engagement with this specialist can submit a review.'
        );
    END IF;

    IF p_service_request_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.reviews WHERE client_id = v_uid AND service_request_id = p_service_request_id
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'A review has already been submitted for this booking.');
    END IF;

    IF p_project_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.reviews WHERE client_id = v_uid AND project_id = p_project_id
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'A review has already been submitted for this project.');
    END IF;

    INSERT INTO public.reviews (worker_profile_id, service_request_id, project_id, client_id, rating, comment)
    VALUES (p_worker_profile_id, p_service_request_id, p_project_id, v_uid, p_rating, NULLIF(trim(COALESCE(p_comment, '')), ''))
    RETURNING review_id INTO v_review_id;

    SELECT COALESCE(ROUND(AVG(rating)::numeric, 2), 0.00), COUNT(*)::INTEGER
    INTO v_avg, v_count
    FROM public.reviews WHERE worker_profile_id = p_worker_profile_id;

    UPDATE public.worker_profiles
    SET rating_average = v_avg, total_reviews = v_count, updated_at = NOW()
    WHERE worker_profile_id = p_worker_profile_id
    RETURNING COALESCE(completed_jobs, 0) INTO v_completed_jobs;

    v_badge := CASE
        WHEN v_avg >= 4.8 AND v_count >= 5 THEN 'Top Rated Elite'
        WHEN v_avg >= 4.5 AND v_count >= 3 THEN 'Top Rated Specialist'
        WHEN v_count > 0 THEN 'Verified Specialist'
        ELSE 'New Specialist'
    END;

    INSERT INTO public.reputations (worker_profile_id, overall_score, completed_jobs, total_ratings, badge_level, updated_at)
    VALUES (p_worker_profile_id, v_avg, v_completed_jobs, v_count, v_badge, NOW())
    ON CONFLICT (worker_profile_id) DO UPDATE
    SET overall_score = EXCLUDED.overall_score,
        completed_jobs = GREATEST(public.reputations.completed_jobs, EXCLUDED.completed_jobs),
        total_ratings = EXCLUDED.total_ratings,
        badge_level = EXCLUDED.badge_level,
        updated_at = NOW();

    RETURN jsonb_build_object('success', true, 'review_id', v_review_id, 'rating_average', v_avg, 'total_reviews', v_count);
END;
$$;

REVOKE ALL ON FUNCTION public.submit_worker_review(UUID, INTEGER, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_worker_review(UUID, INTEGER, TEXT, UUID, UUID) TO authenticated;

-- Tighten direct client inserts on reviews to enforce booking/project completion check
DROP POLICY IF EXISTS "Reviews Authenticated Insert" ON public.reviews;
CREATE POLICY "Reviews Authenticated Insert" ON public.reviews
    FOR INSERT TO authenticated
    WITH CHECK (
        client_id = (SELECT public.skavia_uid())
        AND (
            (service_request_id IS NOT NULL AND EXISTS (
                SELECT 1 FROM public.service_requests sr
                WHERE sr.service_request_id = reviews.service_request_id
                  AND sr.client_id = (SELECT public.skavia_uid())
                  AND sr.worker_profile_id = reviews.worker_profile_id
                  AND sr.status = 'Completed'
            ))
            OR (project_id IS NOT NULL AND EXISTS (
                SELECT 1 FROM public.projects p
                JOIN public.teams t ON t.project_id = p.project_id
                JOIN public.team_members tm ON tm.team_id = t.team_id
                WHERE p.project_id = reviews.project_id
                  AND p.client_id = (SELECT public.skavia_uid())
                  AND tm.worker_profile_id = reviews.worker_profile_id
            ))
        )
    );

-- 5. Chat Relationship Scoping & Read-Receipt Field Immutability
CREATE OR REPLACE FUNCTION public.can_users_converse(
    p_uid_a TEXT,
    p_uid_b TEXT,
    p_service_request_id UUID DEFAULT NULL,
    p_project_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT (p_uid_a IS NOT NULL AND p_uid_b IS NOT NULL AND p_uid_a <> '' AND p_uid_b <> '' AND p_uid_a <> p_uid_b)
    AND (
        -- Explicitly authorized booking conversation
        (p_service_request_id IS NOT NULL AND EXISTS (
            SELECT 1
            FROM public.service_requests sr
            JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
            WHERE sr.service_request_id = p_service_request_id
              AND (
                  (sr.client_id = p_uid_a AND wp.user_id = p_uid_b)
                  OR (sr.client_id = p_uid_b AND wp.user_id = p_uid_a)
              )
        ))
        -- Explicitly authorized team project conversation
        OR (p_project_id IS NOT NULL
            AND public.is_project_participant(p_project_id, p_uid_a, FALSE)
            AND public.is_project_participant(p_project_id, p_uid_b, FALSE))
        -- General specialist/client relationship (booking, bid, match, project team, or listed specialist inquiry)
        OR (
            p_service_request_id IS NULL
            AND p_project_id IS NULL
            AND (
                EXISTS (
                    SELECT 1 FROM public.worker_profiles wp
                    WHERE wp.user_id IN (p_uid_a, p_uid_b)
                )
                OR EXISTS (
                    SELECT 1 FROM public.conversations c
                    WHERE (c.participant_one = p_uid_a AND c.participant_two = p_uid_b)
                       OR (c.participant_one = p_uid_b AND c.participant_two = p_uid_a)
                )
            )
        )
    );
$$;

REVOKE ALL ON FUNCTION public.can_users_converse(TEXT, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_users_converse(TEXT, TEXT, UUID, UUID) TO authenticated, service_role;

DROP POLICY IF EXISTS "Conversations Access" ON public.conversations;
DROP POLICY IF EXISTS "Conversations Participant Read" ON public.conversations;
DROP POLICY IF EXISTS "Conversations Participant Insert" ON public.conversations;
DROP POLICY IF EXISTS "Conversations Participant Update" ON public.conversations;

CREATE POLICY "Conversations Participant Read" ON public.conversations
    FOR SELECT TO authenticated
    USING ((SELECT public.skavia_uid()) IN (participant_one, participant_two));

CREATE POLICY "Conversations Participant Insert" ON public.conversations
    FOR INSERT TO authenticated
    WITH CHECK (
        (SELECT public.skavia_uid()) IN (participant_one, participant_two)
        AND public.can_users_converse(participant_one, participant_two, service_request_id, project_id)
    );

CREATE POLICY "Conversations Participant Update" ON public.conversations
    FOR UPDATE TO authenticated
    USING ((SELECT public.skavia_uid()) IN (participant_one, participant_two))
    WITH CHECK ((SELECT public.skavia_uid()) IN (participant_one, participant_two));

-- Restrict message updates by participants strictly to read-receipt changes from the recipient
CREATE OR REPLACE FUNCTION public.fn_protect_message_immutable_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF OLD.conversation_id IS DISTINCT FROM NEW.conversation_id
           OR OLD.sender_id IS DISTINCT FROM NEW.sender_id
           OR OLD.message_text IS DISTINCT FROM NEW.message_text
           OR OLD.attachment_url IS DISTINCT FROM NEW.attachment_url
           OR OLD.created_at IS DISTINCT FROM NEW.created_at THEN
            RAISE EXCEPTION 'Message content, sender, and timestamps are immutable.'
                USING ERRCODE = '42501';
        END IF;
        IF OLD.sender_id = (SELECT public.skavia_uid()) THEN
            RAISE EXCEPTION 'Only the recipient may update message read receipts.'
                USING ERRCODE = '42501';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_protect_message_immutable_fields() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_message_immutable_fields ON public.messages;
CREATE TRIGGER trg_protect_message_immutable_fields
    BEFORE UPDATE ON public.messages
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_protect_message_immutable_fields();

DROP POLICY IF EXISTS "Messages Participant Read Receipt Update" ON public.messages;
CREATE POLICY "Messages Participant Read Receipt Update" ON public.messages
    FOR UPDATE TO authenticated
    USING (
        sender_id <> (SELECT public.skavia_uid())
        AND EXISTS (
            SELECT 1 FROM public.conversations c
            WHERE c.conversation_id = messages.conversation_id
              AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)
        )
    )
    WITH CHECK (
        sender_id <> (SELECT public.skavia_uid())
        AND EXISTS (
            SELECT 1 FROM public.conversations c
            WHERE c.conversation_id = messages.conversation_id
              AND (SELECT public.skavia_uid()) IN (c.participant_one, c.participant_two)
        )
    );

-- 6. Scheduled Maintenance (pg_cron hourly purge of expired OTP/WebAuthn challenges)
DO $$
BEGIN
    CREATE EXTENSION IF NOT EXISTS pg_cron;
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'skavia_purge_expired_challenges_hourly') THEN
            PERFORM cron.schedule(
                'skavia_purge_expired_challenges_hourly',
                '15 * * * *',
                'SELECT public.purge_expired_ephemeral_challenges(500);'
            );
        END IF;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'pg_cron scheduling skipped: %', SQLERRM;
END $$;
