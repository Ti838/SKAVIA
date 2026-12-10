-- =============================================================================
-- MIGRATION 25: VERSIONED LEGAL DOCUMENTS & AUDITABLE CONSENT EVENTS
-- No policy text is seeded or marked approved by this migration.
-- Publish only after owner and qualified counsel approval.
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.legal_policy_documents (
    policy_document_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    policy_code VARCHAR(80) NOT NULL,
    version VARCHAR(40) NOT NULL,
    language_code VARCHAR(12) NOT NULL,
    audience VARCHAR(24) NOT NULL DEFAULT 'all'
        CHECK (audience IN ('all', 'customer', 'worker', 'business', 'team_leader', 'admin', 'staff')),
    jurisdiction VARCHAR(80) NOT NULL DEFAULT 'unspecified',
    title VARCHAR(240) NOT NULL,
    summary TEXT NOT NULL DEFAULT '',
    body_markdown TEXT NOT NULL,
    content_sha256 VARCHAR(64) NOT NULL,
    is_mandatory BOOLEAN NOT NULL DEFAULT TRUE,
    requires_reacceptance BOOLEAN NOT NULL DEFAULT TRUE,
    status VARCHAR(20) NOT NULL DEFAULT 'Draft'
        CHECK (status IN ('Draft', 'LegalReview', 'Approved', 'Published', 'Retired')),
    effective_at TIMESTAMPTZ,
    expires_at TIMESTAMPTZ,
    created_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    approved_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    legal_review_reference TEXT,
    published_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    published_at TIMESTAMPTZ,
    retired_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (policy_code, version, language_code, audience, jurisdiction),
    CHECK (content_sha256 ~ '^[0-9a-f]{64}$'),
    CHECK (expires_at IS NULL OR effective_at IS NULL OR expires_at > effective_at),
    CHECK (status <> 'Approved' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
    CHECK (status NOT IN ('Approved', 'Published', 'Retired') OR NULLIF(trim(legal_review_reference), '') IS NOT NULL),
    CHECK (status <> 'Published' OR (
        approved_by IS NOT NULL AND approved_at IS NOT NULL
        AND published_by IS NOT NULL AND published_at IS NOT NULL
        AND effective_at IS NOT NULL
    )),
    CHECK (status <> 'Retired' OR retired_at IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_legal_policy_published_scope
    ON public.legal_policy_documents (audience, jurisdiction, language_code, effective_at DESC)
    WHERE status = 'Published';

CREATE TABLE IF NOT EXISTS public.policy_consent_events (
    consent_event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE RESTRICT,
    policy_document_id UUID NOT NULL REFERENCES public.legal_policy_documents(policy_document_id) ON DELETE RESTRICT,
    event_type VARCHAR(12) NOT NULL CHECK (event_type IN ('Accepted', 'Withdrawn')),
    consent_source VARCHAR(12) NOT NULL CHECK (consent_source IN ('web', 'mobile', 'admin')),
    app_version VARCHAR(40),
    session_id TEXT,
    content_sha256 VARCHAR(64) NOT NULL CHECK (content_sha256 ~ '^[0-9a-f]{64}$'),
    idempotency_key VARCHAR(160) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_policy_consent_user_latest
    ON public.policy_consent_events (user_id, policy_document_id, created_at DESC);

ALTER TABLE public.legal_policy_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.policy_consent_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read current published legal policies" ON public.legal_policy_documents;
CREATE POLICY "Anyone can read current published legal policies"
    ON public.legal_policy_documents FOR SELECT TO anon, authenticated
    USING (
        status = 'Published'
        AND effective_at <= NOW()
        AND (expires_at IS NULL OR expires_at > NOW())
    );

DROP POLICY IF EXISTS "Users read own policy consent events" ON public.policy_consent_events;
CREATE POLICY "Users read own policy consent events"
    ON public.policy_consent_events FOR SELECT TO authenticated
    USING (user_id = (SELECT public.skavia_uid()));

GRANT SELECT ON public.legal_policy_documents TO anon, authenticated;
GRANT SELECT ON public.policy_consent_events TO authenticated;
GRANT ALL ON public.legal_policy_documents TO service_role;
GRANT ALL ON public.policy_consent_events TO service_role;

CREATE OR REPLACE FUNCTION public.guard_legal_policy_document_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_expected_hash TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.status <> 'Draft' THEN
            RAISE EXCEPTION 'Legal policy versions that entered review cannot be deleted; retire them instead.';
        END IF;
        RETURN OLD;
    END IF;

    v_expected_hash := encode(extensions.digest(convert_to(NEW.body_markdown, 'UTF8'), 'sha256'), 'hex');
    IF NEW.content_sha256 IS DISTINCT FROM v_expected_hash THEN
        RAISE EXCEPTION 'Policy content hash does not match the supplied document body.';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status IN ('Approved', 'Published', 'Retired') AND (
            NEW.policy_code IS DISTINCT FROM OLD.policy_code OR
            NEW.version IS DISTINCT FROM OLD.version OR
            NEW.language_code IS DISTINCT FROM OLD.language_code OR
            NEW.audience IS DISTINCT FROM OLD.audience OR
            NEW.jurisdiction IS DISTINCT FROM OLD.jurisdiction OR
            NEW.title IS DISTINCT FROM OLD.title OR
            NEW.summary IS DISTINCT FROM OLD.summary OR
            NEW.body_markdown IS DISTINCT FROM OLD.body_markdown OR
            NEW.content_sha256 IS DISTINCT FROM OLD.content_sha256 OR
            NEW.is_mandatory IS DISTINCT FROM OLD.is_mandatory OR
            NEW.requires_reacceptance IS DISTINCT FROM OLD.requires_reacceptance OR
            NEW.expires_at IS DISTINCT FROM OLD.expires_at
        ) THEN
            RAISE EXCEPTION 'Approved legal policy content is immutable; create a new version.';
        END IF;

        IF OLD.status = 'Approved' AND NEW.effective_at IS DISTINCT FROM OLD.effective_at
           AND NEW.status <> 'Published' THEN
            RAISE EXCEPTION 'Set a policy effective date only as part of publication.';
        END IF;

        IF OLD.status = 'Retired' THEN
            RAISE EXCEPTION 'Retired legal policy versions are immutable.';
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status AND NOT (
            (OLD.status = 'Draft' AND NEW.status = 'LegalReview') OR
            (OLD.status = 'LegalReview' AND NEW.status IN ('Draft', 'Approved')) OR
            (OLD.status = 'Approved' AND NEW.status = 'Published') OR
            (OLD.status = 'Published' AND NEW.status = 'Retired')
        ) THEN
            RAISE EXCEPTION 'Invalid legal policy lifecycle transition: % -> %.', OLD.status, NEW.status;
        END IF;
    END IF;

    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.guard_legal_policy_document_mutation() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_guard_legal_policy_document_mutation ON public.legal_policy_documents;
CREATE TRIGGER trg_guard_legal_policy_document_mutation
    BEFORE INSERT OR UPDATE OR DELETE ON public.legal_policy_documents
    FOR EACH ROW EXECUTE FUNCTION public.guard_legal_policy_document_mutation();

CREATE OR REPLACE FUNCTION public.reject_policy_consent_event_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION 'Policy consent history is append-only; record a new event instead.';
END;
$$;

REVOKE ALL ON FUNCTION public.reject_policy_consent_event_mutation() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_policy_consent_events_immutable ON public.policy_consent_events;
CREATE TRIGGER trg_policy_consent_events_immutable
    BEFORE UPDATE OR DELETE ON public.policy_consent_events
    FOR EACH ROW EXECUTE FUNCTION public.reject_policy_consent_event_mutation();

CREATE OR REPLACE FUNCTION public.record_policy_consent(
    p_policy_document_id UUID,
    p_event_type TEXT,
    p_consent_source TEXT,
    p_app_version TEXT,
    p_idempotency_key TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_user_id TEXT := public.skavia_uid();
    v_policy public.legal_policy_documents%ROWTYPE;
    v_event public.policy_consent_events%ROWTYPE;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF p_event_type IS NULL OR p_event_type NOT IN ('Accepted', 'Withdrawn')
       OR p_consent_source IS NULL OR p_consent_source NOT IN ('web', 'mobile')
       OR COALESCE(length(trim(p_idempotency_key)), 0) NOT BETWEEN 8 AND 160 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invalid consent event.');
    END IF;

    SELECT * INTO v_policy
    FROM public.legal_policy_documents
    WHERE policy_document_id = p_policy_document_id
      AND status = 'Published'
      AND effective_at <= NOW()
      AND (expires_at IS NULL OR expires_at > NOW());
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'This policy version is not currently effective.');
    END IF;

    IF p_event_type = 'Withdrawn' AND v_policy.is_mandatory THEN
        RETURN jsonb_build_object('success', false, 'error', 'Mandatory agreements cannot be withdrawn through optional-consent controls.');
    END IF;

    INSERT INTO public.policy_consent_events (
        user_id, policy_document_id, event_type, consent_source, app_version,
        session_id, content_sha256, idempotency_key
    ) VALUES (
        v_user_id, p_policy_document_id, p_event_type, p_consent_source,
        NULLIF(trim(p_app_version), ''), auth.jwt() ->> 'session_id',
        v_policy.content_sha256, trim(p_idempotency_key)
    )
    ON CONFLICT (idempotency_key) DO NOTHING
    RETURNING * INTO v_event;

    IF NOT FOUND THEN
        SELECT * INTO v_event
        FROM public.policy_consent_events
        WHERE idempotency_key = trim(p_idempotency_key);
        IF v_event.user_id <> v_user_id
           OR v_event.policy_document_id <> p_policy_document_id
           OR v_event.event_type <> p_event_type THEN
            RETURN jsonb_build_object('success', false, 'error', 'Idempotency key was already used for a different consent event.');
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'event_id', v_event.consent_event_id,
        'policy_document_id', v_event.policy_document_id,
        'event_type', v_event.event_type,
        'content_sha256', v_event.content_sha256,
        'created_at', v_event.created_at
    );
END;
$$;

REVOKE ALL ON FUNCTION public.record_policy_consent(UUID, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_policy_consent(UUID, TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- Users can export a human-readable history of their own consent events without
-- exposing another user's identity/session metadata or weakening policy RLS.
CREATE OR REPLACE FUNCTION public.get_my_policy_consent_history()
RETURNS TABLE (
    consent_event_id UUID,
    policy_code TEXT,
    policy_title TEXT,
    policy_version TEXT,
    language_code TEXT,
    event_type TEXT,
    content_sha256 TEXT,
    consent_source TEXT,
    app_version TEXT,
    session_id TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_user_id TEXT := public.skavia_uid();
BEGIN
    IF v_user_id IS NULL THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT e.consent_event_id,
           d.policy_code::TEXT,
           d.title::TEXT,
           d.version::TEXT,
           d.language_code::TEXT,
           e.event_type::TEXT,
           e.content_sha256::TEXT,
           e.consent_source::TEXT,
           e.app_version::TEXT,
           e.session_id::TEXT,
           e.created_at
    FROM public.policy_consent_events e
    JOIN public.legal_policy_documents d
      ON d.policy_document_id = e.policy_document_id
    WHERE e.user_id = v_user_id
    ORDER BY e.created_at DESC, e.consent_event_id DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_policy_consent_history() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_policy_consent_history() TO authenticated;
