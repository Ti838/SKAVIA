-- Anonymous marketplace discovery must use the active-profile projection.
-- Authenticated app clients retain the table access needed by existing
-- booking, worker-profile, and relationship queries.

REVOKE SELECT ON TABLE public.worker_profiles FROM anon;
