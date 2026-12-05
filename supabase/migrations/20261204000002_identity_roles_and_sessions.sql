-- ==============================================================================
-- MIGRATION 02: IDENTITY, CANONICAL ROLES, ADDRESSES & SESSIONS
-- Domain: Firebase Auth UID mapping, multi-role RBAC, saved addresses, and sessions
-- ==============================================================================

-- 1. Core Users (1:1 mapped to Firebase Auth UID string)
CREATE TABLE IF NOT EXISTS public.users (
    user_id TEXT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(150) UNIQUE,
    phone VARCHAR(30) UNIQUE,
    status VARCHAR(30) NOT NULL DEFAULT 'Active' CHECK (status IN ('Active', 'Inactive', 'Suspended', 'Deleted')),
    avatar_url TEXT,
    cover_url TEXT,
    active_mode VARCHAR(20) NOT NULL DEFAULT 'customer' CHECK (active_mode IN ('customer', 'worker', 'business', 'admin')),
    location VARCHAR(150) DEFAULT 'Dhaka, Bangladesh',
    date_of_birth DATE,
    birthday_notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    gender TEXT DEFAULT 'unspecified',
    emergency_contact_name TEXT,
    emergency_contact_phone TEXT,
    preferred_language TEXT NOT NULL DEFAULT 'en',
    timezone TEXT NOT NULL DEFAULT 'Asia/Dhaka',
    account_status TEXT NOT NULL DEFAULT 'active' CHECK (account_status IN ('active', 'pending_approval', 'suspended', 'deactivated', 'deleted')),
    verification_status TEXT NOT NULL DEFAULT 'unverified',
    privacy_settings JSONB NOT NULL DEFAULT '{"profile_visibility": "public", "share_phone_with_assigned_specialist": true, "data_sharing_consent": true}'::jsonb,
    notification_preferences JSONB NOT NULL DEFAULT '{"push_enabled": true, "sms_enabled": true, "email_enabled": true, "urgent_alerts": true, "birthday_reminders": true, "promotional": false}'::jsonb,
    profile_completion_percentage INTEGER NOT NULL DEFAULT 30 CHECK (profile_completion_percentage >= 0 AND profile_completion_percentage <= 100),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.users IS
    'Authoritative user record keyed by Firebase Auth UID (text). Privileged status/verification columns are locked against direct client REST updates via trigger.';

-- 2. Canonical Platform & Admin Roles
CREATE TABLE IF NOT EXISTS public.roles (
    role_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    role_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Many-to-Many User-to-Role Assignments
CREATE TABLE IF NOT EXISTS public.user_roles (
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    role_id UUID NOT NULL REFERENCES public.roles(role_id) ON DELETE CASCADE,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, role_id)
);

-- 4. Multi-Location Customer Delivery & Dispatch Addresses
CREATE TABLE IF NOT EXISTS public.user_addresses (
    id TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    label TEXT NOT NULL DEFAULT 'Home',
    recipient_name TEXT,
    recipient_phone TEXT,
    address_line TEXT NOT NULL,
    zone TEXT NOT NULL DEFAULT 'Dhaka North',
    city TEXT NOT NULL DEFAULT 'Dhaka',
    postal_code TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Device Sessions, Admin Web Step-Up Windows & Pre-Auth OTP Challenge Records
-- NOTE: user_id intentionally omits a foreign key so pre-auth OTP challenges can use
-- synthetic keys ('otp_pending:<phone>' / 'otp_pending:email:<email>') with app_scope IN ('phone_otp', 'email_otp').
CREATE TABLE IF NOT EXISTS public.user_sessions (
    id TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
    session_id TEXT DEFAULT gen_random_uuid()::text,
    user_id TEXT NOT NULL,
    device_id TEXT,
    device_name TEXT,
    device_os TEXT,
    device_info TEXT,
    app_version TEXT,
    app_scope VARCHAR(30) NOT NULL DEFAULT 'mobile_app',
    ip_address TEXT,
    last_active_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ,
    step_up_expires_at TIMESTAMPTZ,
    is_revoked BOOLEAN NOT NULL DEFAULT FALSE,
    revoked_at TIMESTAMPTZ,
    revoked_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL,
    permission_version_snapshot INTEGER NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON COLUMN public.user_sessions.device_os IS
    'Stores client OS for active sessions, or the keyed HMAC-SHA256 OTP digest for pre-auth otp_pending records.';
