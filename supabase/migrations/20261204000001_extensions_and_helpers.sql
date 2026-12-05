-- ==============================================================================
-- MIGRATION 01: POSTGRESQL EXTENSIONS & SHARED AUTH IDENTITY HELPER
-- Target Engine: PostgreSQL 17 (Supabase compatible, PG 15+ floor)
-- ==============================================================================

-- Extensions required for UUID generation, cryptographic hashing, and search indexing.
-- Note: Placed cleanly in standard extensions schema or public where supported by Supabase.
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pg_trgm" WITH SCHEMA extensions;

-- Unified Firebase / Supabase JWT UID extractor.
-- CRITICAL: Marked STABLE (never IMMUTABLE) because request.jwt.claim.sub changes per HTTP request.
CREATE OR REPLACE FUNCTION public.skavia_uid()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
    SELECT COALESCE(
        NULLIF(current_setting('request.jwt.claim.sub', true), ''),
        NULLIF(auth.jwt() ->> 'sub', '')
    );
$$;

COMMENT ON FUNCTION public.skavia_uid() IS
    'Resolves the authenticated Firebase UID or Supabase Auth subject claim from the active PostgREST JWT.';
