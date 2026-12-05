-- ==============================================================================
-- MIGRATION 10: OTA APP RELEASES, WEBHOOK AUDIT & BACKGROUND JOB QUEUE
-- Domain: Signed Binary Release Registry, Idempotent Webhooks & Retry Queue
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.app_releases (
    release_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    platform VARCHAR(20) NOT NULL DEFAULT 'android' CHECK (platform IN ('android', 'ios')),
    channel VARCHAR(20) NOT NULL DEFAULT 'stable' CHECK (channel IN ('stable', 'beta', 'internal')),
    package_name VARCHAR(150) NOT NULL,
    version_name VARCHAR(60) NOT NULL,
    build_number INTEGER NOT NULL CHECK (build_number > 0),
    min_supported_build INTEGER NOT NULL CHECK (min_supported_build > 0 AND min_supported_build <= build_number),
    min_sdk_version INTEGER,
    target_sdk_version INTEGER,
    release_notes TEXT NOT NULL,
    is_mandatory BOOLEAN NOT NULL DEFAULT FALSE,
    status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (
        status IN ('draft', 'validated', 'published', 'suspended', 'archived')
    ),
    is_current BOOLEAN NOT NULL DEFAULT FALSE,
    storage_bucket VARCHAR(80) NOT NULL DEFAULT 'app-releases',
    storage_path TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_size_bytes BIGINT NOT NULL CHECK (file_size_bytes > 0),
    sha256_checksum VARCHAR(64) NOT NULL,
    signing_cert_sha256 VARCHAR(64),
    signing_schemes TEXT[] NOT NULL DEFAULT '{}',
    notify_users BOOLEAN NOT NULL DEFAULT TRUE,
    notifications_dispatched_at TIMESTAMPTZ,
    rolled_back_from_release_id UUID REFERENCES public.app_releases(release_id) ON DELETE SET NULL,
    suspension_reason TEXT,
    created_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    validated_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    published_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    validated_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    suspended_at TIMESTAMPTZ,
    archived_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_app_releases_platform_channel_build UNIQUE (platform, channel, build_number)
);

CREATE TABLE IF NOT EXISTS public.app_release_events (
    event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    release_id UUID REFERENCES public.app_releases(release_id) ON DELETE SET NULL,
    platform VARCHAR(20) NOT NULL DEFAULT 'android',
    channel VARCHAR(20) NOT NULL DEFAULT 'stable',
    installed_build INTEGER,
    installed_version VARCHAR(60),
    target_build INTEGER,
    event_type VARCHAR(40) NOT NULL CHECK (
        event_type IN (
            'update_check',
            'download_started',
            'download_completed',
            'checksum_verified',
            'checksum_failed',
            'installer_launched',
            'install_failed',
            'app_active'
        )
    ),
    device_fingerprint_hash VARCHAR(64),
    android_api_level INTEGER,
    user_id TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Idempotent Payment & External Provider Webhook Audit Log
CREATE TABLE IF NOT EXISTS public.webhook_events (
    webhook_event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider VARCHAR(50) NOT NULL,
    event_key VARCHAR(160) NOT NULL,
    event_type VARCHAR(80) NOT NULL,
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    signature_verified BOOLEAN NOT NULL DEFAULT FALSE,
    processing_status VARCHAR(30) NOT NULL DEFAULT 'Received' CHECK (
        processing_status IN ('Received', 'Processed', 'Ignored', 'Failed')
    ),
    error_message TEXT,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,
    UNIQUE (provider, event_key)
);

-- Reliable Retryable Background Processing & Maintenance Queue
CREATE TABLE IF NOT EXISTS public.background_jobs (
    job_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    job_type VARCHAR(80) NOT NULL,
    dedup_key VARCHAR(160) UNIQUE,
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    status VARCHAR(30) NOT NULL DEFAULT 'Queued' CHECK (
        status IN ('Queued', 'Processing', 'Completed', 'Failed', 'DeadLetter')
    ),
    attempts INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    max_attempts INTEGER NOT NULL DEFAULT 5 CHECK (max_attempts >= 1),
    last_error TEXT,
    scheduled_for TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    locked_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
