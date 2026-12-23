-- ==============================================================================
-- MIGRATION 41: REAL-TIME MULTI-DEVICE USER PRESENCE & PRIVACY CONTROLS
-- Separates online/offline presence from worker job availability.
-- Aggregates per-device sessions so one device going offline never hides
-- another active online session for the same user.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.user_presence (
  user_id TEXT PRIMARY KEY REFERENCES public.users(user_id) ON DELETE CASCADE,
  status VARCHAR(24) NOT NULL DEFAULT 'offline'
    CHECK (status IN ('online', 'away', 'busy', 'do_not_disturb', 'offline')),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  show_online_status BOOLEAN NOT NULL DEFAULT TRUE,
  show_last_seen BOOLEAN NOT NULL DEFAULT TRUE,
  active_device_count INTEGER NOT NULL DEFAULT 0 CHECK (active_device_count >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.user_presence_sessions (
  user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
  device_id VARCHAR(128) NOT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'online'
    CHECK (status IN ('online', 'away', 'busy', 'do_not_disturb', 'offline')),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, device_id)
);

CREATE INDEX IF NOT EXISTS idx_user_presence_status_last_seen
  ON public.user_presence (status, last_seen_at DESC);

CREATE INDEX IF NOT EXISTS idx_user_presence_sessions_active
  ON public.user_presence_sessions (user_id, last_seen_at DESC);

ALTER TABLE public.user_presence ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_presence_sessions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "User Presence Read Own" ON public.user_presence;
CREATE POLICY "User Presence Read Own"
  ON public.user_presence
  FOR SELECT
  USING (public.skavia_uid() = user_id OR public.is_skavia_admin());

DROP POLICY IF EXISTS "User Presence No Direct Write" ON public.user_presence;
CREATE POLICY "User Presence No Direct Write"
  ON public.user_presence
  FOR ALL
  USING (false)
  WITH CHECK (false);

DROP POLICY IF EXISTS "User Presence Sessions Read Own" ON public.user_presence_sessions;
CREATE POLICY "User Presence Sessions Read Own"
  ON public.user_presence_sessions
  FOR SELECT
  USING (public.skavia_uid() = user_id OR public.is_skavia_admin());

DROP POLICY IF EXISTS "User Presence Sessions No Direct Write" ON public.user_presence_sessions;
CREATE POLICY "User Presence Sessions No Direct Write"
  ON public.user_presence_sessions
  FOR ALL
  USING (false)
  WITH CHECK (false);

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.user_presence;
    EXCEPTION WHEN duplicate_object THEN
      NULL;
    END;
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.upsert_user_presence(
  p_status VARCHAR DEFAULT 'online',
  p_show_online_status BOOLEAN DEFAULT NULL,
  p_show_last_seen BOOLEAN DEFAULT NULL,
  p_device_id VARCHAR DEFAULT 'default'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid TEXT := public.skavia_uid();
  v_status VARCHAR(24);
  v_device VARCHAR(128) := COALESCE(NULLIF(TRIM(p_device_id), ''), 'default');
  v_agg_status VARCHAR(24);
  v_active_count INTEGER;
  v_last_seen TIMESTAMPTZ;
BEGIN
  IF v_uid IS NULL OR v_uid = '' THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext('presence:' || v_uid));

  v_status := CASE
    WHEN p_status IN ('online', 'away', 'busy', 'do_not_disturb', 'offline') THEN p_status
    ELSE 'online'
  END;

  INSERT INTO public.user_presence_sessions (
    user_id,
    device_id,
    status,
    last_seen_at,
    updated_at
  )
  VALUES (v_uid, v_device, v_status, NOW(), NOW())
  ON CONFLICT (user_id, device_id) DO UPDATE SET
    status = EXCLUDED.status,
    last_seen_at = NOW(),
    updated_at = NOW();

  -- Aggregate across all non-stale active devices for this user
  SELECT
    COUNT(*) FILTER (
      WHERE s.status <> 'offline' AND s.last_seen_at >= NOW() - INTERVAL '90 seconds'
    ),
    COALESCE(
      (
        SELECT s2.status
        FROM public.user_presence_sessions s2
        WHERE s2.user_id = v_uid
          AND s2.status <> 'offline'
          AND s2.last_seen_at >= NOW() - INTERVAL '90 seconds'
        ORDER BY CASE s2.status
          WHEN 'online' THEN 1
          WHEN 'away' THEN 2
          WHEN 'busy' THEN 3
          WHEN 'do_not_disturb' THEN 4
          ELSE 5
        END, s2.last_seen_at DESC
        LIMIT 1
      ),
      'offline'
    ),
    COALESCE(MAX(s.last_seen_at), NOW())
  INTO v_active_count, v_agg_status, v_last_seen
  FROM public.user_presence_sessions s
  WHERE s.user_id = v_uid;

  INSERT INTO public.user_presence (
    user_id,
    status,
    last_seen_at,
    show_online_status,
    show_last_seen,
    active_device_count,
    updated_at
  )
  VALUES (
    v_uid,
    v_agg_status,
    v_last_seen,
    COALESCE(p_show_online_status, TRUE),
    COALESCE(p_show_last_seen, TRUE),
    v_active_count,
    NOW()
  )
  ON CONFLICT (user_id) DO UPDATE SET
    status = EXCLUDED.status,
    last_seen_at = EXCLUDED.last_seen_at,
    show_online_status = COALESCE(p_show_online_status, user_presence.show_online_status),
    show_last_seen = COALESCE(p_show_last_seen, user_presence.show_last_seen),
    active_device_count = EXCLUDED.active_device_count,
    updated_at = NOW();

  RETURN jsonb_build_object(
    'user_id', v_uid,
    'device_id', v_device,
    'status', v_agg_status,
    'active_device_count', v_active_count,
    'last_seen_at', v_last_seen
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_user_presence(p_user_ids TEXT[])
RETURNS TABLE (
  user_id TEXT,
  effective_status VARCHAR,
  last_seen_at TIMESTAMPTZ,
  show_online_status BOOLEAN,
  show_last_seen BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF public.skavia_uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  RETURN QUERY
  SELECT
    up.user_id,
    CASE
      WHEN up.show_online_status = FALSE THEN 'hidden'::VARCHAR
      WHEN up.status = 'offline' THEN 'offline'::VARCHAR
      WHEN up.last_seen_at < NOW() - INTERVAL '90 seconds' THEN 'offline'::VARCHAR
      ELSE up.status
    END AS effective_status,
    CASE
      WHEN up.show_last_seen = TRUE THEN up.last_seen_at
      ELSE NULL
    END AS last_seen_at,
    up.show_online_status,
    up.show_last_seen
  FROM public.user_presence up
  WHERE up.user_id = ANY(p_user_ids);
END;
$$;

REVOKE ALL ON FUNCTION public.upsert_user_presence(VARCHAR, BOOLEAN, BOOLEAN, VARCHAR) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.upsert_user_presence(VARCHAR, BOOLEAN, BOOLEAN, VARCHAR) TO authenticated;

REVOKE ALL ON FUNCTION public.get_user_presence(TEXT[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_user_presence(TEXT[]) TO authenticated;