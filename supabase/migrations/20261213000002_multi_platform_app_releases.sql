-- ==============================================================================
-- ADDITIVE MIGRATION: MULTI-PLATFORM APP RELEASES (ANDROID, WINDOWS, LINUX, MACOS, IOS)
-- Extends app_releases & app_release_events beyond mobile-only platforms while preserving RLS.
-- ==============================================================================

ALTER TABLE public.app_releases
    DROP CONSTRAINT IF EXISTS app_releases_platform_check;

ALTER TABLE public.app_releases
    ADD CONSTRAINT app_releases_platform_check
    CHECK (platform IN ('android', 'ios', 'windows', 'linux', 'macos'));

ALTER TABLE public.app_releases
    ADD COLUMN IF NOT EXISTS arch VARCHAR(32) DEFAULT NULL;

ALTER TABLE public.app_releases
    ADD COLUMN IF NOT EXISTS installer_type VARCHAR(32) DEFAULT NULL;

ALTER TABLE public.app_release_events
    DROP CONSTRAINT IF EXISTS app_release_events_platform_check;

ALTER TABLE public.app_release_events
    ADD CONSTRAINT app_release_events_platform_check
    CHECK (platform IN ('android', 'ios', 'windows', 'linux', 'macos'));

UPDATE public.app_releases
SET
    arch = COALESCE(arch, CASE WHEN platform = 'android' THEN 'universal-arm' ELSE 'x64' END),
    installer_type = COALESCE(installer_type, CASE WHEN platform = 'android' THEN 'apk' ELSE 'archive' END)
WHERE arch IS NULL OR installer_type IS NULL;
