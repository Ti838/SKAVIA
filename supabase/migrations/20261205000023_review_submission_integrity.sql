-- =============================================================================
-- MIGRATION 23: ATOMIC, BOOKING-LINKED REVIEW SUBMISSION
-- =============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM public.reviews
        WHERE service_request_id IS NOT NULL
        GROUP BY service_request_id
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Resolve duplicate reviews per service request before applying review integrity indexes.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.reviews
        WHERE project_id IS NOT NULL
        GROUP BY project_id
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Resolve duplicate reviews per project before applying review integrity indexes.';
    END IF;
END;
$$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_reviews_one_per_service_request
    ON public.reviews (service_request_id)
    WHERE service_request_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_reviews_one_per_project
    ON public.reviews (project_id)
    WHERE project_id IS NOT NULL;

-- Reviews must be written through the verified SECURITY DEFINER RPC so the
-- review row and reputation aggregate commit or roll back together.
REVOKE INSERT ON public.reviews FROM anon, authenticated;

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
    v_service_request public.service_requests%ROWTYPE;
    v_project public.projects%ROWTYPE;
    v_avg DECIMAL(3, 2);
    v_count INTEGER;
    v_completed_jobs INTEGER := 0;
    v_badge VARCHAR(50);
    v_review_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Rating must be between 1 and 5.');
    END IF;

    IF p_worker_profile_id IS NULL
       OR ((p_service_request_id IS NULL) = (p_project_id IS NULL)) THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Choose exactly one completed booking or project for this review.'
        );
    END IF;

    IF char_length(COALESCE(p_comment, '')) > 2500 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Review comments must be 2500 characters or fewer.');
    END IF;

    IF p_service_request_id IS NOT NULL THEN
        SELECT sr.*
        INTO v_service_request
        FROM public.service_requests sr
        WHERE sr.service_request_id = p_service_request_id
        FOR UPDATE;

        IF NOT FOUND
           OR v_service_request.client_id IS DISTINCT FROM v_uid
           OR v_service_request.worker_profile_id IS DISTINCT FROM p_worker_profile_id
           OR v_service_request.status IS DISTINCT FROM 'Completed' THEN
            RETURN jsonb_build_object(
                'success', false,
                'error', 'Only the client on a completed booking can review its assigned specialist.'
            );
        END IF;
    ELSE
        SELECT p.*
        INTO v_project
        FROM public.projects p
        WHERE p.project_id = p_project_id
        FOR UPDATE;

        IF NOT FOUND
           OR v_project.client_id IS DISTINCT FROM v_uid
           OR v_project.status IS DISTINCT FROM 'Completed' THEN
            RETURN jsonb_build_object(
                'success', false,
                'error', 'Only the client on a completed project can submit a project review.'
            );
        END IF;

        PERFORM 1
        FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        WHERE t.project_id = p_project_id
          AND tm.worker_profile_id = p_worker_profile_id
        LIMIT 1
        FOR UPDATE OF tm;

        IF NOT FOUND THEN
            RETURN jsonb_build_object(
                'success', false,
                'error', 'The specialist must be a member of the completed project team.'
            );
        END IF;
    END IF;

    -- Serialize reviews for this specialist so concurrent submissions cannot
    -- overwrite each other's rating aggregates.
    PERFORM 1
    FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = p_worker_profile_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Specialist profile was not found.');
    END IF;

    BEGIN
        INSERT INTO public.reviews (
            worker_profile_id,
            service_request_id,
            project_id,
            client_id,
            rating,
            comment
        )
        VALUES (
            p_worker_profile_id,
            p_service_request_id,
            p_project_id,
            v_uid,
            p_rating,
            NULLIF(trim(COALESCE(p_comment, '')), '')
        )
        RETURNING review_id INTO v_review_id;
    EXCEPTION WHEN unique_violation THEN
        RETURN jsonb_build_object('success', false, 'error', 'A review has already been submitted for this booking or project.');
    END;

    SELECT COALESCE(ROUND(AVG(r.rating)::numeric, 2), 0.00), COUNT(*)::INTEGER
    INTO v_avg, v_count
    FROM public.reviews r
    WHERE r.worker_profile_id = p_worker_profile_id;

    UPDATE public.worker_profiles
    SET rating_average = v_avg,
        total_reviews = v_count,
        updated_at = NOW()
    WHERE worker_profile_id = p_worker_profile_id
    RETURNING COALESCE(completed_jobs, 0) INTO v_completed_jobs;

    v_badge := CASE
        WHEN v_avg >= 4.8 AND v_count >= 5 THEN 'Top Rated Elite'
        WHEN v_avg >= 4.5 AND v_count >= 3 THEN 'Top Rated Specialist'
        WHEN v_count > 0 THEN 'Verified Specialist'
        ELSE 'New Specialist'
    END;

    INSERT INTO public.reputations (
        worker_profile_id,
        overall_score,
        completed_jobs,
        total_ratings,
        badge_level,
        updated_at
    )
    VALUES (p_worker_profile_id, v_avg, v_completed_jobs, v_count, v_badge, NOW())
    ON CONFLICT (worker_profile_id) DO UPDATE
    SET overall_score = EXCLUDED.overall_score,
        completed_jobs = GREATEST(public.reputations.completed_jobs, EXCLUDED.completed_jobs),
        total_ratings = EXCLUDED.total_ratings,
        badge_level = EXCLUDED.badge_level,
        updated_at = NOW();

    RETURN jsonb_build_object(
        'success', true,
        'review_id', v_review_id,
        'rating_average', v_avg,
        'total_reviews', v_count
    );
END;
$$;

REVOKE ALL ON FUNCTION public.submit_worker_review(UUID, INTEGER, TEXT, UUID, UUID)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_worker_review(UUID, INTEGER, TEXT, UUID, UUID)
    TO authenticated;
