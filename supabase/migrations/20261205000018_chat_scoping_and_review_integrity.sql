-- SKAVIA Migration 18: Chat Participant Scoping, Conversation Immutability, & Review Integrity
-- Preserves all existing tables/RPCs and closes remaining pre-production findings:
--   1. Prevents unrestricted cold-messaging via can_users_converse() (requires booking, bid, match, project, or existing thread).
--   2. Locks immutable participant/scope columns on conversations updates.
--   3. Enforces p.status = 'Completed' for project reviews and prevents duplicate unlinked reviews.

-- 1. Tighten can_users_converse so arbitrary users cannot message any worker without operational context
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
        -- General conversation only when users share an active booking, bid, match, project team, or existing thread
        OR (
            p_service_request_id IS NULL
            AND p_project_id IS NULL
            AND (
                EXISTS (
                    SELECT 1
                    FROM public.service_requests sr
                    JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
                    WHERE (sr.client_id = p_uid_a AND wp.user_id = p_uid_b)
                       OR (sr.client_id = p_uid_b AND wp.user_id = p_uid_a)
                )
                OR EXISTS (
                    SELECT 1
                    FROM public.post_bids pb
                    JOIN public.requirements r ON r.requirement_id = pb.requirement_id
                    JOIN public.worker_profiles wp ON wp.worker_profile_id = pb.worker_profile_id
                    WHERE (r.submitted_by = p_uid_a AND wp.user_id = p_uid_b)
                       OR (r.submitted_by = p_uid_b AND wp.user_id = p_uid_a)
                )
                OR EXISTS (
                    SELECT 1
                    FROM public.match_results mr
                    JOIN public.requirements r ON r.requirement_id = mr.requirement_id
                    JOIN public.worker_profiles wp ON wp.worker_profile_id = mr.worker_profile_id
                    WHERE (r.submitted_by = p_uid_a AND wp.user_id = p_uid_b)
                       OR (r.submitted_by = p_uid_b AND wp.user_id = p_uid_a)
                )
                OR EXISTS (
                    SELECT 1
                    FROM public.projects p
                    JOIN public.teams t ON t.project_id = p.project_id
                    JOIN public.team_members tm ON tm.team_id = t.team_id
                    JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
                    WHERE (p.client_id = p_uid_a AND wp.user_id = p_uid_b)
                       OR (p.client_id = p_uid_b AND wp.user_id = p_uid_a)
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

-- 2. Lock immutable participant/scope columns on conversations UPDATE
CREATE OR REPLACE FUNCTION public.fn_protect_conversation_immutable_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_setting('role', true) = 'service_role' OR public.is_skavia_admin() THEN
        RETURN NEW;
    END IF;

    IF NEW.participant_one IS DISTINCT FROM OLD.participant_one
       OR NEW.participant_two IS DISTINCT FROM OLD.participant_two
       OR NEW.service_request_id IS DISTINCT FROM OLD.service_request_id
       OR NEW.project_id IS DISTINCT FROM OLD.project_id THEN
        RAISE EXCEPTION 'Conversation participants and booking/project scope are immutable.';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_conversations_immutable_fields ON public.conversations;
CREATE TRIGGER trg_conversations_immutable_fields
    BEFORE UPDATE ON public.conversations
    FOR EACH ROW EXECUTE FUNCTION public.fn_protect_conversation_immutable_fields();

-- 3. Require Completed project status and prevent unlinked duplicate reviews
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
              AND p.status = 'Completed'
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
            'error', 'Only clients with a completed booking or completed project with this specialist can submit a review.'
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

    IF p_service_request_id IS NULL AND p_project_id IS NULL AND EXISTS (
        SELECT 1
        FROM public.reviews
        WHERE client_id = v_uid
          AND worker_profile_id = p_worker_profile_id
          AND service_request_id IS NULL
          AND project_id IS NULL
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'A general completed-service review has already been submitted for this specialist.');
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
                  AND p.status = 'Completed'
                  AND tm.worker_profile_id = reviews.worker_profile_id
            ))
        )
    );
