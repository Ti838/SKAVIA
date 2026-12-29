-- ==============================================================================
-- MIGRATION: ALLOW 'organization' IN users.active_mode CHECK CONSTRAINT
-- Preserves all existing values including 'staff' from migration 20261205000021.
-- ==============================================================================

ALTER TABLE public.users
    DROP CONSTRAINT IF EXISTS users_active_mode_check;

ALTER TABLE public.users
    ADD CONSTRAINT users_active_mode_check
    CHECK (active_mode IN ('customer', 'worker', 'business', 'organization', 'admin', 'staff'));
