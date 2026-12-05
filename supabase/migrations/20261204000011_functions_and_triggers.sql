-- ==============================================================================
-- MIGRATION 11: DATABASE TRIGGERS & SERVER-VERIFIED RPC FUNCTIONS
-- Security: All SECURITY DEFINER functions pin `SET search_path = pg_catalog, public`
-- Financial Integrity: 15% SKAVIA Commission | 85% Worker Pool | 0% Customer Surcharge
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. IMMUTABILITY & LIFECYCLE PROTECTION TRIGGERS
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.prevent_audit_log_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION 'Security Violation: public.audit_logs is strictly append-only; UPDATE and DELETE are prohibited.';
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_logs_immutable ON public.audit_logs;
CREATE TRIGGER trg_audit_logs_immutable
    BEFORE UPDATE OR DELETE ON public.audit_logs
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_audit_log_mutation();

CREATE OR REPLACE FUNCTION public.prevent_commission_ledger_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION 'Security Violation: public.worker_commission_ledger is strictly append-only; UPDATE and DELETE are prohibited.';
END;
$$;

DROP TRIGGER IF EXISTS trg_worker_commission_ledger_immutable ON public.worker_commission_ledger;
CREATE TRIGGER trg_worker_commission_ledger_immutable
    BEFORE UPDATE OR DELETE ON public.worker_commission_ledger
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_commission_ledger_mutation();

CREATE OR REPLACE FUNCTION public.protect_users_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF NEW.status IS DISTINCT FROM OLD.status
           OR NEW.account_status IS DISTINCT FROM OLD.account_status THEN
            RAISE EXCEPTION 'Direct client modification of account status is prohibited.' USING ERRCODE = '42501';
        END IF;
        IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
           AND COALESCE(NEW.verification_status, '') NOT IN ('unverified', 'pending') THEN
            RAISE EXCEPTION 'Direct client modification of verification_status to "%" is prohibited.', NEW.verification_status USING ERRCODE = '42501';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_users_privileged_fields ON public.users;
CREATE TRIGGER trg_protect_users_privileged_fields
    BEFORE UPDATE ON public.users
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_users_privileged_fields();

CREATE OR REPLACE FUNCTION public.protect_worker_profiles_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF NEW.rating_average IS DISTINCT FROM OLD.rating_average
           OR NEW.total_reviews IS DISTINCT FROM OLD.total_reviews
           OR NEW.completed_jobs IS DISTINCT FROM OLD.completed_jobs THEN
            RAISE EXCEPTION 'Direct client modification of reputation/job counters is prohibited.' USING ERRCODE = '42501';
        END IF;
        IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
           AND COALESCE(NEW.verification_status, '') NOT IN ('Unverified', 'Pending') THEN
            RAISE EXCEPTION 'Direct client modification of worker verification_status to "%" is prohibited.', NEW.verification_status USING ERRCODE = '42501';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_worker_profiles_privileged_fields ON public.worker_profiles;
CREATE TRIGGER trg_protect_worker_profiles_privileged_fields
    BEFORE UPDATE ON public.worker_profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_worker_profiles_privileged_fields();

CREATE OR REPLACE FUNCTION public.fn_protect_service_request_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    -- Block direct client REST tampering while permitting SECURITY DEFINER RPCs & service_role
    IF current_user IN ('anon', 'authenticated') THEN
        IF (
            OLD.client_id IS DISTINCT FROM NEW.client_id
            OR OLD.worker_profile_id IS DISTINCT FROM NEW.worker_profile_id
            OR OLD.status IS DISTINCT FROM NEW.status
            OR OLD.payment_status IS DISTINCT FROM NEW.payment_status
            OR OLD.escrow_status IS DISTINCT FROM NEW.escrow_status
            OR OLD.agreed_price IS DISTINCT FROM NEW.agreed_price
            OR OLD.otp_hash IS DISTINCT FROM NEW.otp_hash
            OR OLD.otp_verified_at IS DISTINCT FROM NEW.otp_verified_at
            OR OLD.completed_at IS DISTINCT FROM NEW.completed_at
        ) THEN
            RAISE EXCEPTION 'Privileged service_request lifecycle or financial fields cannot be modified directly by client.'
                USING ERRCODE = '42501';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_service_request_privileged_fields ON public.service_requests;
CREATE TRIGGER trg_protect_service_request_privileged_fields
    BEFORE UPDATE ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_protect_service_request_privileged_fields();

CREATE OR REPLACE FUNCTION public.fn_touch_tasks_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_touch_tasks_updated_at ON public.tasks;
CREATE TRIGGER trg_touch_tasks_updated_at
    BEFORE UPDATE ON public.tasks
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_touch_tasks_updated_at();

CREATE OR REPLACE FUNCTION public.fn_assign_service_request_otp()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_otp TEXT;
    v_hash TEXT;
    v_worker_user_id TEXT;
BEGIN
    v_otp := LPAD((FLOOR(RANDOM() * 9000) + 1000)::INT::TEXT, 4, '0');
    v_hash := encode(sha256(convert_to(v_otp || ':' || NEW.service_request_id::text, 'UTF8')), 'hex');

    INSERT INTO public.service_request_otps (service_request_id, otp_code, otp_hash)
    VALUES (NEW.service_request_id, v_otp, v_hash)
    ON CONFLICT (service_request_id) DO NOTHING;

    UPDATE public.service_requests
    SET otp_hash = v_hash
    WHERE service_request_id = NEW.service_request_id
      AND otp_hash IS NULL;

    IF NEW.status = 'Requested' AND NEW.worker_profile_id IS NOT NULL THEN
        SELECT user_id INTO v_worker_user_id
        FROM public.worker_profiles
        WHERE worker_profile_id = NEW.worker_profile_id;

        IF v_worker_user_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, title, body, type, reference_id)
            VALUES (
                v_worker_user_id,
                'New Service Booking Request',
                format('You received a service request worth ৳%s.', ROUND(COALESCE(NEW.agreed_price, 0), 0)),
                'booking_requested',
                NEW.service_request_id
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_assign_service_request_otp ON public.service_requests;
CREATE TRIGGER trg_assign_service_request_otp
    AFTER INSERT ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.fn_assign_service_request_otp();

-- ------------------------------------------------------------------------------
-- 2. IDENTITY, ONBOARDING & ACCOUNT LIFECYCLE RPCS
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.complete_user_onboarding(
    p_role_mode VARCHAR,
    p_full_name TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_location TEXT DEFAULT NULL,
    p_company_name TEXT DEFAULT NULL,
    p_trade_license TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_mode VARCHAR := lower(trim(COALESCE(p_role_mode, 'customer')));
    v_role_name VARCHAR;
    v_role_id UUID;
    v_org_id UUID;
    v_clean_company TEXT := NULLIF(trim(COALESCE(p_company_name, '')), '');
    v_clean_license TEXT := NULLIF(trim(COALESCE(p_trade_license, '')), '');
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    IF v_mode = 'client' THEN
        v_mode := 'customer';
    ELSIF v_mode IN ('enterprise', 'organization') THEN
        v_mode := 'business';
    END IF;

    IF v_mode NOT IN ('customer', 'business', 'worker') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invalid onboarding role mode.');
    END IF;

    v_role_name := CASE v_mode
        WHEN 'worker' THEN 'Worker'
        WHEN 'business' THEN 'Business Client'
        ELSE 'Individual Customer'
    END;

    INSERT INTO public.users (user_id, full_name, phone, location, active_mode, updated_at)
    VALUES (
        v_uid,
        COALESCE(NULLIF(trim(COALESCE(p_full_name, '')), ''), 'SKAVIA User'),
        NULLIF(trim(COALESCE(p_phone, '')), ''),
        COALESCE(NULLIF(trim(COALESCE(p_location, '')), ''), 'Dhaka, Bangladesh'),
        v_mode,
        NOW()
    )
    ON CONFLICT (user_id) DO UPDATE
    SET active_mode = v_mode,
        full_name = COALESCE(NULLIF(trim(COALESCE(p_full_name, '')), ''), public.users.full_name),
        phone = COALESCE(NULLIF(trim(COALESCE(p_phone, '')), ''), public.users.phone),
        location = COALESCE(NULLIF(trim(COALESCE(p_location, '')), ''), public.users.location),
        updated_at = NOW();

    SELECT role_id INTO v_role_id
    FROM public.roles
    WHERE role_name = v_role_name
    LIMIT 1;

    IF v_role_id IS NOT NULL THEN
        INSERT INTO public.user_roles (user_id, role_id)
        VALUES (v_uid, v_role_id)
        ON CONFLICT (user_id, role_id) DO NOTHING;
    END IF;

    IF v_mode IN ('customer', 'business') THEN
        IF v_mode = 'business' AND v_clean_company IS NOT NULL THEN
            SELECT organization_id INTO v_org_id
            FROM public.organization_profiles
            WHERE owner_user_id = v_uid
            LIMIT 1;

            IF v_org_id IS NULL THEN
                INSERT INTO public.organization_profiles (
                    owner_user_id, name, trade_license, headquarters_address
                )
                VALUES (
                    v_uid,
                    v_clean_company,
                    v_clean_license,
                    COALESCE(NULLIF(trim(COALESCE(p_location, '')), ''), 'Dhaka, Bangladesh')
                )
                RETURNING organization_id INTO v_org_id;

                INSERT INTO public.organization_members (organization_id, user_id, org_role, status)
                VALUES (v_org_id, v_uid, 'Owner', 'Active')
                ON CONFLICT (organization_id, user_id) DO NOTHING;
            END IF;
        END IF;

        INSERT INTO public.customer_profiles (user_id, organization_id, customer_type, company_name, trade_license)
        VALUES (
            v_uid,
            v_org_id,
            CASE WHEN v_mode = 'business' THEN 'Business Client' ELSE 'Individual' END,
            v_clean_company,
            v_clean_license
        )
        ON CONFLICT (user_id) DO UPDATE
        SET organization_id = COALESCE(v_org_id, public.customer_profiles.organization_id),
            customer_type = CASE WHEN v_mode = 'business' THEN 'Business Client' ELSE public.customer_profiles.customer_type END,
            company_name = COALESCE(v_clean_company, public.customer_profiles.company_name),
            trade_license = COALESCE(v_clean_license, public.customer_profiles.trade_license);
    ELSE
        INSERT INTO public.worker_profiles (user_id, title, location, verification_status, is_available)
        VALUES (
            v_uid,
            'Skilled Specialist',
            COALESCE(NULLIF(trim(COALESCE(p_location, '')), ''), 'Dhaka'),
            'Pending',
            TRUE
        )
        ON CONFLICT (user_id) DO NOTHING;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'user_id', v_uid,
        'active_mode', v_mode,
        'role_name', v_role_name,
        'organization_id', v_org_id
    );
END;
$$;

REVOKE ALL ON FUNCTION public.complete_user_onboarding(VARCHAR, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_user_onboarding(VARCHAR, TEXT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.record_self_account_lifecycle_event(
    p_action VARCHAR,
    p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_clean_action VARCHAR := lower(trim(COALESCE(p_action, '')));
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    IF v_clean_action NOT IN ('deactivate', 'request_deletion') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Unsupported lifecycle action.');
    END IF;

    UPDATE public.users
    SET account_status = CASE WHEN v_clean_action = 'deactivate' THEN 'deactivated' ELSE 'deleted' END,
        status = CASE WHEN v_clean_action = 'deactivate' THEN 'Inactive' ELSE 'Deleted' END,
        updated_at = NOW()
    WHERE user_id = v_uid;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        v_uid,
        CASE WHEN v_clean_action = 'deactivate' THEN 'account.self.deactivated' ELSE 'account.self.deletion_requested' END,
        'user',
        v_uid,
        jsonb_build_object('reason', NULLIF(trim(COALESCE(p_reason, '')), ''))
    );

    RETURN jsonb_build_object('success', true, 'action', v_clean_action);
END;
$$;

REVOKE ALL ON FUNCTION public.record_self_account_lifecycle_event(VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_self_account_lifecycle_event(VARCHAR, TEXT) TO authenticated;

DROP FUNCTION IF EXISTS public.calculate_profile_completion(TEXT);
CREATE OR REPLACE FUNCTION public.calculate_profile_completion(p_user_id TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_address_count INTEGER := 0;
    v_total_points INTEGER := 0;
    v_missing_fields TEXT[] := ARRAY[]::TEXT[];
    v_full_name TEXT := NULL;
    v_email TEXT := NULL;
    v_phone TEXT := NULL;
    v_avatar_url TEXT := NULL;
    v_dob DATE := NULL;
    v_emergency_phone TEXT := NULL;
BEGIN
    SELECT full_name, email, phone, avatar_url, date_of_birth, emergency_contact_phone
    INTO v_full_name, v_email, v_phone, v_avatar_url, v_dob, v_emergency_phone
    FROM public.users
    WHERE user_id = p_user_id;

    IF v_full_name IS NOT NULL AND length(trim(v_full_name)) > 2 THEN
        v_total_points := v_total_points + 15;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Full Name');
    END IF;

    IF v_email IS NOT NULL AND length(trim(v_email)) > 4 THEN
        v_total_points := v_total_points + 15;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Email Address');
    END IF;

    IF v_phone IS NOT NULL AND length(trim(v_phone)) > 6 THEN
        v_total_points := v_total_points + 10;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Phone Number');
    END IF;

    IF v_avatar_url IS NOT NULL THEN
        v_total_points := v_total_points + 10;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Profile Photo');
    END IF;

    SELECT count(*) INTO v_address_count FROM public.user_addresses WHERE user_id = p_user_id;
    IF v_address_count > 0 THEN
        v_total_points := v_total_points + 20;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Saved Delivery Address');
    END IF;

    IF v_dob IS NOT NULL THEN
        v_total_points := v_total_points + 15;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Date of Birth');
    END IF;

    IF v_emergency_phone IS NOT NULL AND length(trim(v_emergency_phone)) > 6 THEN
        v_total_points := v_total_points + 15;
    ELSE
        v_missing_fields := array_append(v_missing_fields, 'Emergency Contact');
    END IF;

    v_total_points := LEAST(100, v_total_points);

    UPDATE public.users
    SET profile_completion_percentage = v_total_points,
        updated_at = NOW()
    WHERE user_id = p_user_id;

    RETURN jsonb_build_object(
        'user_id', p_user_id,
        'completion_percentage', v_total_points,
        'missing_fields', to_jsonb(v_missing_fields),
        'is_profile_complete', (v_total_points >= 80)
    );
END;
$$;

REVOKE ALL ON FUNCTION public.calculate_profile_completion(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.calculate_profile_completion(TEXT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.check_feature_eligibility(
    p_user_id TEXT,
    p_feature_name TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_address_count INTEGER := 0;
    v_is_eligible BOOLEAN := false;
    v_reasons TEXT[] := ARRAY[]::TEXT[];
    v_account_status TEXT := 'active';
    v_phone TEXT := NULL;
BEGIN
    SELECT account_status, phone
    INTO v_account_status, v_phone
    FROM public.users
    WHERE user_id = p_user_id;

    IF v_account_status IN ('suspended', 'deactivated', 'deleted') THEN
        RETURN jsonb_build_object('eligible', false, 'reason', 'Account is suspended or deactivated');
    END IF;

    IF p_feature_name = 'book_service' THEN
        SELECT count(*) INTO v_address_count FROM public.user_addresses WHERE user_id = p_user_id;
        IF v_address_count = 0 THEN
            v_reasons := array_append(v_reasons, 'A saved service address is required before booking.');
        END IF;
        IF v_phone IS NULL OR length(trim(v_phone)) < 6 THEN
            v_reasons := array_append(v_reasons, 'A contact phone number is required for booking dispatch.');
        END IF;
        IF array_length(v_reasons, 1) IS NULL THEN
            v_is_eligible := true;
        END IF;
    ELSE
        v_is_eligible := true;
    END IF;

    RETURN jsonb_build_object(
        'eligible', v_is_eligible,
        'feature', p_feature_name,
        'reasons', to_jsonb(v_reasons)
    );
END;
$$;

REVOKE ALL ON FUNCTION public.check_feature_eligibility(TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_feature_eligibility(TEXT, TEXT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_review_verification(
    p_verification_id UUID,
    p_admin_user_id TEXT,
    p_decision VARCHAR,
    p_review_notes TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_wp_id UUID;
    v_worker_user_id TEXT;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF p_decision NOT IN ('Approved', 'Rejected') THEN
        RAISE EXCEPTION 'Invalid verification decision: %', p_decision;
    END IF;

    UPDATE public.verifications
    SET status = p_decision,
        reviewed_by = p_admin_user_id,
        review_notes = COALESCE(NULLIF(trim(p_review_notes), ''), review_notes),
        reviewed_at = v_now
    WHERE verification_id = p_verification_id
    RETURNING worker_profile_id INTO v_wp_id;

    IF v_wp_id IS NULL THEN
        RAISE EXCEPTION 'Verification record % not found', p_verification_id;
    END IF;

    UPDATE public.worker_profiles
    SET verification_status = CASE WHEN p_decision = 'Approved' THEN 'Verified' ELSE 'Rejected' END,
        updated_at = v_now
    WHERE worker_profile_id = v_wp_id
    RETURNING user_id INTO v_worker_user_id;

    IF v_worker_user_id IS NOT NULL THEN
        UPDATE public.users
        SET verification_status = CASE WHEN p_decision = 'Approved' THEN 'verified' ELSE 'rejected' END,
            updated_at = v_now
        WHERE user_id = v_worker_user_id;
    END IF;

    RETURN jsonb_build_object(
        'verification_id', p_verification_id,
        'worker_profile_id', v_wp_id,
        'worker_user_id', v_worker_user_id,
        'status', p_decision,
        'reviewed_at', v_now
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_review_verification(UUID, TEXT, VARCHAR, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_review_verification(UUID, TEXT, VARCHAR, TEXT) TO service_role;

-- ------------------------------------------------------------------------------
-- 3. MATCHING, BIDDING & BOOKING WORKFLOW RPCS
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.save_requirement_matches(
    p_requirement_id UUID,
    p_matches JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_owner TEXT;
    v_item JSONB;
    v_inserted INTEGER := 0;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT submitted_by INTO v_owner
    FROM public.requirements
    WHERE requirement_id = p_requirement_id;

    IF NOT FOUND OR v_owner <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the requirement owner may persist match scores.');
    END IF;

    DELETE FROM public.match_results WHERE requirement_id = p_requirement_id;

    IF p_matches IS NOT NULL AND jsonb_typeof(p_matches) = 'array' THEN
        FOR v_item IN SELECT * FROM jsonb_array_elements(p_matches)
        LOOP
            INSERT INTO public.match_results (
                requirement_id, worker_profile_id, match_score, rank_position,
                skill_score, distance_score, rating_score, rate_score, experience_score
            )
            VALUES (
                p_requirement_id,
                (v_item ->> 'worker_profile_id')::UUID,
                COALESCE((v_item ->> 'match_score')::DECIMAL, 0),
                COALESCE((v_item ->> 'rank_position')::INTEGER, 1),
                (v_item ->> 'skill_score')::DECIMAL,
                (v_item ->> 'distance_score')::DECIMAL,
                (v_item ->> 'rating_score')::DECIMAL,
                (v_item ->> 'rate_score')::DECIMAL,
                COALESCE((v_item ->> 'experience_score')::DECIMAL, 0)
            );
            v_inserted := v_inserted + 1;
        END LOOP;
    END IF;

    RETURN jsonb_build_object('success', true, 'inserted', v_inserted);
END;
$$;

REVOKE ALL ON FUNCTION public.save_requirement_matches(UUID, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_requirement_matches(UUID, JSONB) TO authenticated;

CREATE OR REPLACE FUNCTION public.accept_requirement_bid(p_bid_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_bid RECORD;
    v_sr_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT b.*, r.submitted_by, r.title, r.location, r.category_id, r.branch_id
    INTO v_bid
    FROM public.post_bids b
    JOIN public.requirements r ON r.requirement_id = b.requirement_id
    WHERE b.bid_id = p_bid_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Bid proposal not found.');
    END IF;

    IF v_bid.submitted_by <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the requirement owner may accept a proposal.');
    END IF;

    IF v_bid.status = 'Accepted' AND v_bid.service_request_id IS NOT NULL THEN
        RETURN jsonb_build_object('success', true, 'already_accepted', true, 'service_request_id', v_bid.service_request_id);
    END IF;

    INSERT INTO public.service_requests (
        requirement_id, client_id, worker_profile_id, branch_id,
        status, scheduled_at, agreed_price, service_notes
    )
    VALUES (
        v_bid.requirement_id, v_uid, v_bid.worker_profile_id, v_bid.branch_id,
        'Requested', NOW() + INTERVAL '2 hours', v_bid.proposed_price,
        format('Accepted Bid for %s (%s)', v_bid.title, v_bid.estimated_arrival)
    )
    RETURNING service_request_id INTO v_sr_id;

    UPDATE public.post_bids
    SET status = 'Accepted', service_request_id = v_sr_id, updated_at = NOW()
    WHERE bid_id = p_bid_id;

    UPDATE public.post_bids
    SET status = 'Declined', updated_at = NOW()
    WHERE requirement_id = v_bid.requirement_id AND bid_id <> p_bid_id AND status = 'Submitted';

    UPDATE public.requirements
    SET status = 'Assigned', updated_at = NOW()
    WHERE requirement_id = v_bid.requirement_id;

    RETURN jsonb_build_object('success', true, 'bid_id', p_bid_id, 'service_request_id', v_sr_id);
END;
$$;

REVOKE ALL ON FUNCTION public.accept_requirement_bid(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_requirement_bid(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.confirm_cash_on_completion_booking(p_service_request_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_req RECORD;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT * INTO v_req
    FROM public.service_requests
    WHERE service_request_id = p_service_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Service booking not found.');
    END IF;

    IF v_req.client_id <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the booking customer can select Cash on Completion.');
    END IF;

    IF v_req.payment_status IN ('EscrowHeld', 'Released', 'Paid') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking already has settled payment status.');
    END IF;

    UPDATE public.service_requests
    SET status = CASE WHEN status = 'AwaitingPayment' THEN 'Requested' ELSE status END,
        payment_status = 'CashPending',
        escrow_status = 'None',
        updated_at = NOW()
    WHERE service_request_id = p_service_request_id;

    RETURN jsonb_build_object('success', true, 'service_request_id', p_service_request_id, 'payment_status', 'CashPending');
END;
$$;

REVOKE ALL ON FUNCTION public.confirm_cash_on_completion_booking(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_cash_on_completion_booking(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.transition_service_request_status(
    p_service_request_id UUID,
    p_new_status VARCHAR,
    p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_req public.service_requests%ROWTYPE;
    v_worker_uid TEXT;
    v_is_client BOOLEAN := FALSE;
    v_is_worker BOOLEAN := FALSE;
    v_clean_status VARCHAR;
    v_payment RECORD;
    v_refund_id UUID;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'UNAUTHENTICATED', 'error', 'Authentication required.');
    END IF;

    IF p_service_request_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_REQUEST', 'error', 'Service request ID is required.');
    END IF;

    v_clean_status := trim(COALESCE(p_new_status, ''));
    IF v_clean_status NOT IN ('Accepted', 'Rejected', 'In Progress', 'Cancelled') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_TARGET_STATUS', 'error', format('Transition to status "%s" is not permitted.', v_clean_status));
    END IF;

    SELECT * INTO v_req
    FROM public.service_requests
    WHERE service_request_id = p_service_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'NOT_FOUND', 'error', 'Booking request not found.');
    END IF;

    SELECT wp.user_id INTO v_worker_uid
    FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = v_req.worker_profile_id;

    v_is_client := (v_req.client_id = v_uid);
    v_is_worker := (v_worker_uid = v_uid);

    IF NOT v_is_client AND NOT v_is_worker THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'FORBIDDEN', 'error', 'You are not authorized to transition this booking.');
    END IF;

    IF v_req.status = v_clean_status THEN
        RETURN jsonb_build_object('success', true, 'idempotent', true, 'service_request_id', p_service_request_id, 'status', v_req.status);
    END IF;

    IF v_req.status IN ('Completed', 'Cancelled', 'Rejected') THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'TERMINAL_STATE', 'error', format('Booking is already in terminal state "%s".', v_req.status));
    END IF;

    IF v_clean_status IN ('Accepted', 'Rejected') THEN
        IF NOT v_is_worker OR v_req.status <> 'Requested' THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ILLEGAL_TRANSITION', 'error', format('Only the assigned specialist may move Requested -> %s.', v_clean_status));
        END IF;
    ELSIF v_clean_status = 'In Progress' THEN
        IF NOT v_is_worker OR v_req.status NOT IN ('Accepted', 'In Progress') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ILLEGAL_TRANSITION', 'error', 'Only the assigned specialist may mark an Accepted booking In Progress.');
        END IF;
    ELSIF v_clean_status = 'Cancelled' THEN
        IF v_req.status NOT IN ('Requested', 'Accepted') THEN
            RETURN jsonb_build_object('success', false, 'error_code', 'ILLEGAL_TRANSITION', 'error', 'Bookings already In Progress require Admin Dispute Resolution rather than self-cancellation.');
        END IF;
    END IF;

    UPDATE public.service_requests
    SET status = v_clean_status,
        cancellation_reason = CASE WHEN v_clean_status IN ('Cancelled', 'Rejected') THEN NULLIF(trim(COALESCE(p_reason, '')), '') ELSE cancellation_reason END,
        cancelled_by = CASE WHEN v_clean_status IN ('Cancelled', 'Rejected') THEN v_uid ELSE cancelled_by END,
        updated_at = v_now
    WHERE service_request_id = p_service_request_id;

    IF v_clean_status IN ('Cancelled', 'Rejected') THEN
        SELECT p.* INTO v_payment
        FROM public.payments p
        WHERE p.service_request_id = p_service_request_id
          AND p.status IN ('EscrowHeld', 'Completed')
          AND COALESCE(p.gateway_name, '') <> 'Cash on Completion'
        ORDER BY p.created_at DESC
        LIMIT 1;

        IF FOUND THEN
            INSERT INTO public.refund_requests (payment_id, refund_amount, reason, status, idempotency_key, requested_by)
            VALUES (
                v_payment.payment_id,
                v_payment.total_amount,
                COALESCE(NULLIF(trim(COALESCE(p_reason, '')), ''), 'Booking cancelled prior to service start'),
                'Requested',
                'cancel-sr-' || p_service_request_id::text,
                v_uid
            )
            ON CONFLICT (idempotency_key) DO NOTHING
            RETURNING refund_id INTO v_refund_id;

            IF v_refund_id IS NULL THEN
                SELECT refund_id INTO v_refund_id
                FROM public.refund_requests
                WHERE idempotency_key = 'cancel-sr-' || p_service_request_id::text;
            END IF;
        END IF;
    END IF;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        CASE WHEN v_is_client THEN v_worker_uid ELSE v_req.client_id END,
        CASE v_clean_status
            WHEN 'Accepted' THEN 'Booking Accepted'
            WHEN 'Rejected' THEN 'Booking Declined'
            WHEN 'In Progress' THEN 'Specialist Started Work'
            ELSE 'Booking Cancelled'
        END,
        CASE v_clean_status
            WHEN 'Accepted' THEN 'Your specialist accepted the booking and is preparing.'
            WHEN 'Rejected' THEN 'The specialist could not accept this booking.'
            WHEN 'In Progress' THEN 'Your specialist is en route or has begun work on site.'
            ELSE COALESCE(NULLIF(trim(COALESCE(p_reason, '')), ''), 'This booking has been cancelled.')
        END,
        'booking_update',
        p_service_request_id
    );

    RETURN jsonb_build_object('success', true, 'service_request_id', p_service_request_id, 'status', v_clean_status, 'refund_id', v_refund_id);
END;
$$;

REVOKE ALL ON FUNCTION public.transition_service_request_status(UUID, VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.transition_service_request_status(UUID, VARCHAR, TEXT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.get_client_job_otp(p_service_request_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_client_id TEXT;
    v_caller TEXT := public.skavia_uid();
    v_otp TEXT;
    v_verified_at TIMESTAMPTZ;
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT sr.client_id, o.otp_code, o.verified_at
    INTO v_client_id, v_otp, v_verified_at
    FROM public.service_requests sr
    JOIN public.service_request_otps o ON o.service_request_id = sr.service_request_id
    WHERE sr.service_request_id = p_service_request_id;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking OTP not found.');
    END IF;

    IF v_client_id <> v_caller THEN
        RETURN jsonb_build_object('success', false, 'error', 'Forbidden: Only the booking client can view this Job OTP.');
    END IF;

    RETURN jsonb_build_object('success', true, 'otp', v_otp, 'verified_at', v_verified_at);
END;
$$;

REVOKE ALL ON FUNCTION public.get_client_job_otp(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_client_job_otp(UUID) TO authenticated;

-- ------------------------------------------------------------------------------
-- 4. FINANCIAL SETTLEMENT, JOB OTP RELEASE, WALLETS, REFUNDS & PAYOUT RPCS
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.complete_payment_transaction(
    p_payment_id UUID,
    p_gateway_name VARCHAR,
    p_gateway_tx_id VARCHAR,
    p_val_id VARCHAR,
    p_verified_amount DECIMAL,
    p_bank_tran_id VARCHAR DEFAULT NULL,
    p_raw_payload JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_payment RECORD;
    v_client_name VARCHAR := 'SKAVIA Customer';
    v_worker_profile_id UUID := NULL;
    v_worker_amount DECIMAL(10, 2);
    v_skavia_fee DECIMAL(10, 2);
    v_invoice_number VARCHAR;
    v_invoice_id UUID;
    v_tx_id UUID;
    v_earning_id UUID;
    v_member RECORD;
    v_allocated_sum DECIMAL(12, 2) := 0;
    v_member_share DECIMAL(12, 2) := 0;
    v_first_earning_id UUID := NULL;
    v_pct_total DECIMAL(12, 2) := 0;
    v_fixed_total DECIMAL(12, 2) := 0;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    SELECT * INTO v_payment
    FROM public.payments
    WHERE payment_id = p_payment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'PAYMENT_NOT_FOUND', 'message', 'Payment record was not found.');
    END IF;

    IF v_payment.status = 'Completed' THEN
        SELECT invoice_id, invoice_number INTO v_invoice_id, v_invoice_number FROM public.invoices WHERE payment_id = p_payment_id LIMIT 1;
        SELECT transaction_id INTO v_tx_id FROM public.transactions WHERE payment_id = p_payment_id ORDER BY created_at DESC LIMIT 1;
        SELECT earning_id INTO v_earning_id FROM public.worker_earnings WHERE payment_id = p_payment_id ORDER BY created_at ASC LIMIT 1;

        RETURN jsonb_build_object(
            'success', true,
            'already_settled', true,
            'payment_id', p_payment_id,
            'invoice_id', v_invoice_id,
            'invoice_number', v_invoice_number,
            'transaction_id', v_tx_id,
            'earning_id', v_earning_id,
            'status', 'Completed',
            'paid_at', v_payment.paid_at
        );
    END IF;

    IF ABS(COALESCE(p_verified_amount, 0) - v_payment.total_amount) > 0.01 THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'AMOUNT_MISMATCH',
            'message', format('Verified amount %s does not match expected %s', p_verified_amount, v_payment.total_amount)
        );
    END IF;

    SELECT COALESCE(NULLIF(trim(full_name), ''), 'SKAVIA Customer')
    INTO v_client_name
    FROM public.users
    WHERE user_id = v_payment.client_id;

    v_skavia_fee := ROUND(v_payment.skavia_fee, 2);
    v_worker_amount := COALESCE(v_payment.worker_amount, ROUND(v_payment.total_amount - v_skavia_fee, 2));

    UPDATE public.payments
    SET status = 'Completed',
        paid_at = v_now,
        gateway_name = COALESCE(p_gateway_name, gateway_name),
        val_id = COALESCE(p_val_id, val_id),
        bank_tran_id = COALESCE(p_bank_tran_id, p_gateway_tx_id, bank_tran_id),
        worker_amount = v_worker_amount
    WHERE payment_id = p_payment_id;

    IF v_payment.service_request_id IS NOT NULL THEN
        SELECT worker_profile_id INTO v_worker_profile_id
        FROM public.service_requests
        WHERE service_request_id = v_payment.service_request_id;

        UPDATE public.service_requests
        SET payment_status = 'EscrowHeld',
            escrow_status = 'Held',
            status = CASE WHEN status = 'AwaitingPayment' THEN 'Requested' ELSE status END,
            updated_at = v_now
        WHERE service_request_id = v_payment.service_request_id;
    END IF;

    IF v_payment.project_milestone_id IS NOT NULL THEN
        UPDATE public.project_milestones
        SET status = 'EscrowHeld', updated_at = v_now
        WHERE milestone_id = v_payment.project_milestone_id
          AND status IN ('Pending', 'AwaitingPayment');
    END IF;

    INSERT INTO public.transactions (
        payment_id, gateway_name, gateway_tx_id, val_id, bank_tran_id,
        amount, status, raw_gateway_payload, created_at
    )
    VALUES (
        p_payment_id, p_gateway_name, p_gateway_tx_id, p_val_id, COALESCE(p_bank_tran_id, p_gateway_tx_id),
        v_payment.total_amount, 'Completed', p_raw_payload, v_now
    )
    RETURNING transaction_id INTO v_tx_id;

    v_invoice_number := 'INV-' || TO_CHAR(v_now, 'YYYYMM') || '-' || UPPER(SUBSTRING(REPLACE(p_payment_id::text, '-', ''), 1, 8));

    INSERT INTO public.invoices (payment_id, invoice_number, client_name, worker_amount, skavia_fee, total_amount, issued_at)
    VALUES (p_payment_id, v_invoice_number, v_client_name, v_worker_amount, v_skavia_fee, v_payment.total_amount, v_now)
    ON CONFLICT (payment_id) DO UPDATE SET client_name = EXCLUDED.client_name
    RETURNING invoice_id, invoice_number INTO v_invoice_id, v_invoice_number;

    IF v_worker_profile_id IS NOT NULL THEN
        INSERT INTO public.worker_earnings (worker_profile_id, payment_id, amount, status, allocation_percent, created_at)
        VALUES (v_worker_profile_id, p_payment_id, v_worker_amount, 'Pending', 100.00, v_now)
        ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
        RETURNING earning_id INTO v_earning_id;
    ELSIF v_payment.project_id IS NOT NULL THEN
        SELECT
            COALESCE(SUM(CASE WHEN tm.allocation_type = 'PERCENTAGE' THEN tm.allocation_value ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN tm.allocation_type = 'FIXED_AMOUNT' THEN tm.allocation_value ELSE 0 END), 0)
        INTO v_pct_total, v_fixed_total
        FROM public.teams t
        JOIN public.team_members tm ON tm.team_id = t.team_id
        WHERE t.project_id = v_payment.project_id;

        IF v_pct_total > 0 OR v_fixed_total > 0 THEN
            FOR v_member IN
                SELECT tm.worker_profile_id, tm.allocation_type, tm.allocation_value, tm.is_team_leader
                FROM public.teams t
                JOIN public.team_members tm ON tm.team_id = t.team_id
                WHERE t.project_id = v_payment.project_id
                ORDER BY tm.is_team_leader DESC, tm.joined_at ASC
            LOOP
                IF v_member.allocation_type = 'FIXED_AMOUNT' AND v_fixed_total > 0 THEN
                    v_member_share := ROUND(v_worker_amount * (v_member.allocation_value / v_fixed_total), 2);
                ELSIF v_pct_total > 0 THEN
                    v_member_share := ROUND(v_worker_amount * (v_member.allocation_value / v_pct_total), 2);
                ELSE
                    v_member_share := 0;
                END IF;

                IF v_member_share > 0 THEN
                    INSERT INTO public.worker_earnings (
                        worker_profile_id, payment_id, project_milestone_id,
                        amount, status, allocation_percent, created_at
                    )
                    VALUES (
                        v_member.worker_profile_id,
                        p_payment_id,
                        v_payment.project_milestone_id,
                        v_member_share,
                        'Pending',
                        ROUND((v_member_share / NULLIF(v_worker_amount, 0)) * 100, 2),
                        v_now
                    )
                    ON CONFLICT (payment_id, worker_profile_id) WHERE payment_id IS NOT NULL DO NOTHING
                    RETURNING earning_id INTO v_earning_id;

                    IF v_first_earning_id IS NULL THEN
                        v_first_earning_id := v_earning_id;
                    END IF;
                    v_allocated_sum := v_allocated_sum + v_member_share;
                END IF;
            END LOOP;

            IF v_first_earning_id IS NOT NULL AND ABS(v_worker_amount - v_allocated_sum) > 0 THEN
                UPDATE public.worker_earnings
                SET amount = amount + (v_worker_amount - v_allocated_sum)
                WHERE earning_id = v_first_earning_id;
            END IF;
            v_earning_id := v_first_earning_id;
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'already_settled', false,
        'payment_id', p_payment_id,
        'invoice_id', v_invoice_id,
        'invoice_number', v_invoice_number,
        'transaction_id', v_tx_id,
        'earning_id', v_earning_id,
        'escrow_status', 'Pending',
        'status', 'Completed',
        'paid_at', v_now
    );
END;
$$;

REVOKE ALL ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_payment_transaction(UUID, VARCHAR, VARCHAR, VARCHAR, DECIMAL, VARCHAR, JSONB) TO service_role;

CREATE OR REPLACE FUNCTION public.verify_job_otp_and_release_escrow(
    p_service_request_id UUID,
    p_otp TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_req RECORD;
    v_worker_user_id TEXT;
    v_otp_rec RECORD;
    v_candidate_hash TEXT;
    v_attempts INTEGER;
    v_released_amount DECIMAL(10, 2) := 0;
    v_fee_percent DECIMAL(5, 4) := 0.1500;
    v_cash_commission DECIMAL(12, 2) := 0;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    IF p_otp IS NULL OR trim(p_otp) !~ '^[0-9]{4}$' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Enter a valid 4-digit numeric OTP.');
    END IF;

    SELECT sr.*, wp.user_id AS worker_user_id
    INTO v_req
    FROM public.service_requests sr
    JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    WHERE sr.service_request_id = p_service_request_id
    FOR UPDATE OF sr;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking not found.');
    END IF;

    v_worker_user_id := v_req.worker_user_id;
    IF v_worker_user_id <> v_caller THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the assigned specialist may verify this Job OTP.');
    END IF;

    IF v_req.status IN ('Cancelled', 'Rejected') THEN
        RETURN jsonb_build_object('success', false, 'error', format('Booking in status "%s" cannot be completed.', v_req.status));
    END IF;

    SELECT * INTO v_otp_rec
    FROM public.service_request_otps
    WHERE service_request_id = p_service_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Job OTP has not been initialized for this booking.');
    END IF;

    IF v_otp_rec.verified_at IS NOT NULL THEN
        RETURN jsonb_build_object('success', true, 'already_verified', true, 'escrow_released', true);
    END IF;

    IF v_otp_rec.locked_until IS NOT NULL AND v_otp_rec.locked_until > v_now THEN
        RETURN jsonb_build_object('success', false, 'error', 'Too many incorrect OTP attempts. Please wait 15 minutes before retrying.');
    END IF;

    v_candidate_hash := encode(sha256(convert_to(trim(p_otp) || ':' || p_service_request_id::text, 'UTF8')), 'hex');
    IF v_candidate_hash <> v_otp_rec.otp_hash THEN
        v_attempts := v_otp_rec.failed_attempts + 1;
        UPDATE public.service_request_otps
        SET failed_attempts = v_attempts,
            locked_until = CASE WHEN v_attempts >= 5 THEN v_now + INTERVAL '15 minutes' ELSE NULL END
        WHERE service_request_id = p_service_request_id;

        RETURN jsonb_build_object(
            'success', false,
            'error', format('Invalid OTP (%s/5 attempts used). Ask the customer for the 4-digit code.', LEAST(v_attempts, 5)),
            'remaining_attempts', GREATEST(0, 5 - v_attempts)
        );
    END IF;

    UPDATE public.service_request_otps
    SET verified_at = v_now, failed_attempts = 0, locked_until = NULL
    WHERE service_request_id = p_service_request_id;

    UPDATE public.service_requests
    SET status = 'Completed',
        completed_at = COALESCE(completed_at, v_now),
        otp_verified_at = v_now,
        escrow_status = CASE WHEN payment_status = 'EscrowHeld' THEN 'Released' ELSE escrow_status END,
        payment_status = CASE
            WHEN payment_status = 'EscrowHeld' THEN 'Released'
            WHEN payment_status = 'CashPending' THEN 'Paid'
            ELSE payment_status
        END,
        updated_at = v_now
    WHERE service_request_id = p_service_request_id;

    UPDATE public.worker_earnings we
    SET status = 'Available'
    FROM public.payments p
    WHERE we.payment_id = p.payment_id
      AND p.service_request_id = p_service_request_id
      AND p.status = 'Completed'
      AND we.status = 'Pending';

    SELECT COALESCE(SUM(we.amount), 0) INTO v_released_amount
    FROM public.worker_earnings we
    JOIN public.payments p ON p.payment_id = we.payment_id
    WHERE p.service_request_id = p_service_request_id
      AND p.status = 'Completed'
      AND we.status IN ('Available', 'Withdrawn');

    IF v_req.payment_status = 'CashPending' AND COALESCE(v_req.agreed_price, 0) > 0 THEN
        SELECT COALESCE(
            (SELECT fee_percent FROM public.commission_rules
             WHERE is_active = TRUE
               AND (branch_id IS NOT DISTINCT FROM v_req.branch_id)
               AND category_id IS NULL
             ORDER BY effective_from DESC LIMIT 1),
            (SELECT fee_percent FROM public.commission_rules
             WHERE is_active = TRUE AND branch_id IS NULL AND category_id IS NULL
             ORDER BY effective_from DESC LIMIT 1),
            0.1500
        ) INTO v_fee_percent;

        v_cash_commission := ROUND(v_req.agreed_price * v_fee_percent, 2);
        IF v_cash_commission > 0 THEN
            INSERT INTO public.worker_commission_ledger (
                worker_profile_id, service_request_id, entry_type, amount_bdt,
                commission_percent_snapshot, notes, created_by, created_at
            )
            VALUES (
                v_req.worker_profile_id,
                p_service_request_id,
                'CASH_COMMISSION_DUE',
                v_cash_commission,
                v_fee_percent,
                format('15%% SKAVIA commission on completed Cash job (৳%s total)', ROUND(v_req.agreed_price, 2)),
                v_caller,
                v_now
            )
            ON CONFLICT (service_request_id) WHERE entry_type = 'CASH_COMMISSION_DUE' AND service_request_id IS NOT NULL DO NOTHING;
        END IF;
    END IF;

    UPDATE public.worker_profiles
    SET completed_jobs = COALESCE(completed_jobs, 0) + 1
    WHERE worker_profile_id = v_req.worker_profile_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES
        (v_req.client_id, 'Job Completed & OTP Verified', 'Your technician verified the Job OTP and closed the service.', 'job_completed', p_service_request_id),
        (
            v_worker_user_id,
            CASE WHEN v_cash_commission > 0 THEN 'Cash Job Completed & Commission Logged' ELSE 'Escrow Earnings Released' END,
            CASE WHEN v_cash_commission > 0
                THEN format('Cash job completed. ৳%s (15%% platform commission) recorded for automatic offset on future online payouts.', ROUND(v_cash_commission, 0))
                ELSE format('৳%s is now available for payout.', ROUND(v_released_amount, 0))
            END,
            CASE WHEN v_cash_commission > 0 THEN 'cash_commission_logged' ELSE 'escrow_released' END,
            p_service_request_id
        );

    RETURN jsonb_build_object(
        'success', true,
        'already_verified', false,
        'escrow_released', (v_req.payment_status = 'EscrowHeld'),
        'released_amount', v_released_amount,
        'cash_commission_due', v_cash_commission
    );
END;
$$;

REVOKE ALL ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_job_otp_and_release_escrow(UUID, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_worker_wallet_summary()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_wp_id UUID;
    v_available_gross DECIMAL(12, 2) := 0;
    v_open_reserves DECIMAL(12, 2) := 0;
    v_pending_escrow DECIMAL(12, 2) := 0;
    v_total_earned DECIMAL(12, 2) := 0;
    v_commission_due DECIMAL(12, 2) := 0;
    v_commission_offset DECIMAL(12, 2) := 0;
    v_outstanding_due DECIMAL(12, 2) := 0;
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT worker_profile_id INTO v_wp_id
    FROM public.worker_profiles
    WHERE user_id = v_caller
    LIMIT 1;

    IF v_wp_id IS NULL THEN
        RETURN jsonb_build_object(
            'success', true, 'worker_profile_id', NULL,
            'available_balance', 0, 'pending_escrow', 0,
            'total_earned', 0, 'reserved_for_payout', 0,
            'commission_due_balance', 0, 'commission_offset_total', 0
        );
    END IF;

    SELECT
        COALESCE(SUM(CASE WHEN status = 'Available' THEN amount ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN status = 'Pending' THEN amount ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN status IN ('Available', 'Withdrawn') THEN amount ELSE 0 END), 0)
    INTO v_available_gross, v_pending_escrow, v_total_earned
    FROM public.worker_earnings
    WHERE worker_profile_id = v_wp_id;

    SELECT COALESCE(SUM(amount), 0) INTO v_open_reserves
    FROM public.payout_requests
    WHERE worker_profile_id = v_wp_id
      AND status IN ('Requested', 'PendingApproval', 'Approved');

    SELECT
        COALESCE(SUM(CASE WHEN entry_type = 'CASH_COMMISSION_DUE' THEN amount_bdt ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN entry_type = 'EARNINGS_OFFSET_APPLIED' THEN amount_bdt ELSE 0 END), 0)
    INTO v_commission_due, v_commission_offset
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = v_wp_id;

    v_outstanding_due := GREATEST(0, v_commission_due - v_commission_offset);

    RETURN jsonb_build_object(
        'success', true,
        'worker_profile_id', v_wp_id,
        'available_gross', v_available_gross,
        'available_balance', GREATEST(0, v_available_gross - v_open_reserves - v_outstanding_due),
        'pending_escrow', v_pending_escrow,
        'total_earned', v_total_earned,
        'reserved_for_payout', v_open_reserves,
        'commission_due_balance', v_outstanding_due,
        'commission_offset_total', v_commission_offset
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_worker_wallet_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_worker_wallet_summary() TO authenticated;

CREATE OR REPLACE FUNCTION public.request_worker_payout(
    p_amount DECIMAL,
    p_channel VARCHAR,
    p_destination_account TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_wp RECORD;
    v_available_gross DECIMAL(12, 2) := 0;
    v_open_reserves DECIMAL(12, 2) := 0;
    v_outstanding_due DECIMAL(12, 2) := 0;
    v_available DECIMAL(12, 2) := 0;
    v_payout_id UUID;
    v_clean_dest TEXT := trim(COALESCE(p_destination_account, ''));
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Withdrawal amount must be greater than ৳0.');
    END IF;
    IF p_channel NOT IN ('bKash', 'Nagad', 'Bank') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Unsupported payout channel. Select bKash, Nagad, or Bank.');
    END IF;
    IF length(v_clean_dest) < 5 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Enter a valid destination account or mobile wallet number.');
    END IF;

    SELECT worker_profile_id, user_id INTO v_wp
    FROM public.worker_profiles
    WHERE user_id = v_caller
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Complete your worker profile before requesting a payout.');
    END IF;

    SELECT COALESCE(SUM(amount), 0) INTO v_available_gross
    FROM public.worker_earnings WHERE worker_profile_id = v_wp.worker_profile_id AND status = 'Available';

    SELECT COALESCE(SUM(amount), 0) INTO v_open_reserves
    FROM public.payout_requests WHERE worker_profile_id = v_wp.worker_profile_id AND status IN ('Requested', 'PendingApproval', 'Approved');

    SELECT GREATEST(
        0,
        COALESCE(SUM(CASE WHEN entry_type = 'CASH_COMMISSION_DUE' THEN amount_bdt ELSE 0 END), 0)
        - COALESCE(SUM(CASE WHEN entry_type = 'EARNINGS_OFFSET_APPLIED' THEN amount_bdt ELSE 0 END), 0)
    )
    INTO v_outstanding_due
    FROM public.worker_commission_ledger
    WHERE worker_profile_id = v_wp.worker_profile_id;

    v_available := GREATEST(0, v_available_gross - v_open_reserves - v_outstanding_due);

    IF p_amount > v_available THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', format('Insufficient net available balance (৳%s available after ৳%s commission offset).', ROUND(v_available, 2), ROUND(v_outstanding_due, 2))
        );
    END IF;

    INSERT INTO public.payout_requests (
        worker_profile_id, beneficiary_type, amount, channel,
        destination_masked, destination_account, idempotency_key,
        requested_by, status, created_at
    )
    VALUES (
        v_wp.worker_profile_id,
        'worker',
        ROUND(p_amount, 2),
        p_channel,
        CASE WHEN length(v_clean_dest) >= 7 THEN left(v_clean_dest, 3) || '****' || right(v_clean_dest, 3) ELSE '****' || right(v_clean_dest, 2) END,
        v_clean_dest,
        'payout-' || replace(gen_random_uuid()::text, '-', ''),
        v_caller,
        'Requested',
        NOW()
    )
    RETURNING payout_id INTO v_payout_id;

    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
        v_caller,
        'Payout Request Submitted',
        format('Your ৳%s withdrawal to %s (%s) is queued for Maker-Checker review.', ROUND(p_amount, 0), p_channel, v_clean_dest),
        'payout_requested',
        v_payout_id
    );

    RETURN jsonb_build_object(
        'success', true, 'payout_id', v_payout_id, 'status', 'Requested',
        'available_balance', v_available - ROUND(p_amount, 2),
        'commission_due_balance', v_outstanding_due
    );
END;
$$;

REVOKE ALL ON FUNCTION public.request_worker_payout(DECIMAL, VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_worker_payout(DECIMAL, VARCHAR, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.request_booking_refund(
    p_service_request_id UUID,
    p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_req public.service_requests%ROWTYPE;
    v_payment RECORD;
    v_refund_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT * INTO v_req FROM public.service_requests WHERE service_request_id = p_service_request_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Booking not found.');
    END IF;
    IF v_req.client_id <> v_uid THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the booking customer can request a refund.');
    END IF;
    IF v_req.status NOT IN ('Cancelled', 'Rejected') THEN
        RETURN jsonb_build_object('success', false, 'error', 'Cancel the booking first or open a dispute if work is in progress.');
    END IF;

    SELECT p.* INTO v_payment
    FROM public.payments p
    WHERE p.service_request_id = p_service_request_id
      AND p.status IN ('EscrowHeld', 'Completed')
      AND COALESCE(p.gateway_name, '') <> 'Cash on Completion'
    ORDER BY p.created_at DESC
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'No refundable online payment found for this booking.');
    END IF;

    INSERT INTO public.refund_requests (payment_id, refund_amount, reason, status, idempotency_key, requested_by)
    VALUES (
        v_payment.payment_id,
        v_payment.total_amount,
        COALESCE(NULLIF(trim(COALESCE(p_reason, '')), ''), 'Customer refund request after cancellation'),
        'Requested',
        'cancel-sr-' || p_service_request_id::text,
        v_uid
    )
    ON CONFLICT (idempotency_key) DO NOTHING
    RETURNING refund_id INTO v_refund_id;

    IF v_refund_id IS NULL THEN
        SELECT refund_id INTO v_refund_id FROM public.refund_requests WHERE idempotency_key = 'cancel-sr-' || p_service_request_id::text;
    END IF;

    RETURN jsonb_build_object('success', true, 'refund_id', v_refund_id, 'refund_amount', v_payment.total_amount, 'status', 'Requested');
END;
$$;

REVOKE ALL ON FUNCTION public.request_booking_refund(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_booking_refund(UUID, TEXT) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 5. PROJECTS, TEAMS, TASKS, MILESTONES & REVIEWS RPCS
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.create_project_with_team(
    p_title TEXT,
    p_description TEXT DEFAULT NULL,
    p_branch_id UUID DEFAULT NULL,
    p_budget DECIMAL DEFAULT 0,
    p_deadline DATE DEFAULT NULL,
    p_requirement_id UUID DEFAULT NULL,
    p_organization_id UUID DEFAULT NULL,
    p_team_name TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_project_id UUID;
    v_team_id UUID;
    v_clean_title TEXT := trim(COALESCE(p_title, ''));
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF length(v_clean_title) < 3 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Project title must be at least 3 characters.');
    END IF;

    INSERT INTO public.projects (
        requirement_id, client_id, organization_id, branch_id,
        title, description, status, deadline, total_budget
    )
    VALUES (
        p_requirement_id, v_uid, p_organization_id, p_branch_id,
        v_clean_title, NULLIF(trim(COALESCE(p_description, '')), ''),
        'Requested', p_deadline, GREATEST(0, COALESCE(p_budget, 0))
    )
    RETURNING project_id INTO v_project_id;

    INSERT INTO public.teams (project_id, name, status)
    VALUES (v_project_id, COALESCE(NULLIF(trim(COALESCE(p_team_name, '')), ''), v_clean_title || ' Team'), 'Forming')
    RETURNING team_id INTO v_team_id;

    RETURN jsonb_build_object('success', true, 'project_id', v_project_id, 'team_id', v_team_id);
END;
$$;

REVOKE ALL ON FUNCTION public.create_project_with_team(TEXT, TEXT, UUID, DECIMAL, DATE, UUID, UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_project_with_team(TEXT, TEXT, UUID, DECIMAL, DATE, UUID, UUID, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.add_project_team_member(
    p_project_id UUID,
    p_worker_profile_id UUID,
    p_role_in_team VARCHAR DEFAULT 'Specialist',
    p_is_team_leader BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_allowed BOOLEAN := FALSE;
    v_team_id UUID;
    v_member_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.project_id = p_project_id
          AND (
              p.client_id = v_uid
              OR EXISTS (
                  SELECT 1 FROM public.teams t
                  JOIN public.team_members tm ON tm.team_id = t.team_id
                  JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
                  WHERE t.project_id = p.project_id
                    AND tm.is_team_leader = TRUE
                    AND wp.user_id = v_uid
              )
          )
    ) INTO v_allowed;

    IF NOT v_allowed THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the project owner or Team Leader can add specialists.');
    END IF;

    SELECT team_id INTO v_team_id FROM public.teams WHERE project_id = p_project_id ORDER BY created_at ASC LIMIT 1;
    IF v_team_id IS NULL THEN
        INSERT INTO public.teams (project_id, name, status) VALUES (p_project_id, 'Project Team', 'Active') RETURNING team_id INTO v_team_id;
    END IF;

    SELECT team_member_id INTO v_member_id
    FROM public.team_members
    WHERE team_id = v_team_id AND worker_profile_id = p_worker_profile_id
    LIMIT 1;

    IF v_member_id IS NOT NULL THEN
        RETURN jsonb_build_object('success', true, 'already_member', true, 'team_id', v_team_id, 'team_member_id', v_member_id);
    END IF;

    INSERT INTO public.team_members (team_id, worker_profile_id, role_in_team, is_team_leader)
    VALUES (v_team_id, p_worker_profile_id, COALESCE(NULLIF(trim(p_role_in_team), ''), 'Specialist'), COALESCE(p_is_team_leader, FALSE))
    RETURNING team_member_id INTO v_member_id;

    RETURN jsonb_build_object('success', true, 'team_id', v_team_id, 'team_member_id', v_member_id);
END;
$$;

REVOKE ALL ON FUNCTION public.add_project_team_member(UUID, UUID, VARCHAR, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_project_team_member(UUID, UUID, VARCHAR, BOOLEAN) TO authenticated;

CREATE OR REPLACE FUNCTION public.set_team_member_allocations(
    p_team_id UUID,
    p_allocations JSONB,
    p_actor_user_id TEXT,
    p_expected_pool_bdt DECIMAL DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_item JSONB;
    v_type VARCHAR(20) := NULL;
    v_sum DECIMAL(12, 2) := 0;
    v_count INTEGER := 0;
BEGIN
    IF p_allocations IS NULL OR jsonb_typeof(p_allocations) <> 'array' OR jsonb_array_length(p_allocations) = 0 THEN
        RAISE EXCEPTION 'Allocations must be a non-empty JSON array.';
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_allocations)
    LOOP
        IF v_type IS NULL THEN
            v_type := COALESCE(v_item ->> 'allocation_type', 'PERCENTAGE');
        ELSIF v_type <> COALESCE(v_item ->> 'allocation_type', 'PERCENTAGE') THEN
            RAISE EXCEPTION 'All team members in a project must share the same allocation mode (PERCENTAGE or FIXED_AMOUNT).';
        END IF;
        v_sum := v_sum + COALESCE((v_item ->> 'allocation_value')::DECIMAL, 0);
        v_count := v_count + 1;
    END LOOP;

    IF v_type = 'PERCENTAGE' AND ABS(v_sum - 100.00) > 0.01 THEN
        RAISE EXCEPTION 'Percentage allocations must sum to exactly 100%% of the 85%% worker pool (got %s%%).', v_sum;
    END IF;

    IF v_type = 'FIXED_AMOUNT' AND p_expected_pool_bdt IS NOT NULL AND ABS(v_sum - p_expected_pool_bdt) > 0.01 THEN
        RAISE EXCEPTION 'Fixed allocations (৳%s) must equal 100%% of the 85%% worker pool (৳%s).', v_sum, p_expected_pool_bdt;
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_allocations)
    LOOP
        UPDATE public.team_members
        SET allocation_type = v_type,
            allocation_value = ROUND(COALESCE((v_item ->> 'allocation_value')::DECIMAL, 0), 2)
        WHERE team_id = p_team_id
          AND worker_profile_id = (v_item ->> 'worker_profile_id')::UUID;
    END LOOP;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
        p_actor_user_id,
        'team.allocations.updated',
        'team',
        p_team_id::text,
        jsonb_build_object('allocation_type', v_type, 'member_count', v_count, 'total', v_sum)
    );

    RETURN jsonb_build_object('success', true, 'team_id', p_team_id, 'allocation_type', v_type, 'total', v_sum);
END;
$$;

REVOKE ALL ON FUNCTION public.set_team_member_allocations(UUID, JSONB, TEXT, DECIMAL) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_team_member_allocations(UUID, JSONB, TEXT, DECIMAL) TO service_role;

CREATE OR REPLACE FUNCTION public.submit_task_deliverable(
    p_task_id UUID,
    p_submission_notes TEXT,
    p_attachment_url TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_allowed BOOLEAN := FALSE;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.tasks tk
        JOIN public.teams t ON t.project_id = tk.project_id
        JOIN public.team_members tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE tk.task_id = p_task_id AND wp.user_id = v_uid
    ) INTO v_allowed;

    IF NOT v_allowed THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only an assigned project team member may submit task deliverables.');
    END IF;

    UPDATE public.tasks
    SET status = 'Submitted',
        submission_notes = NULLIF(trim(COALESCE(p_submission_notes, '')), ''),
        attachment_url = COALESCE(NULLIF(trim(COALESCE(p_attachment_url, '')), ''), attachment_url),
        submitted_at = NOW(),
        submitted_by = v_uid
    WHERE task_id = p_task_id;

    RETURN jsonb_build_object('success', true, 'task_id', p_task_id, 'status', 'Submitted');
END;
$$;

REVOKE ALL ON FUNCTION public.submit_task_deliverable(UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_task_deliverable(UUID, TEXT, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.review_project_task(
    p_task_id UUID,
    p_decision VARCHAR,
    p_revision_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_allowed BOOLEAN := FALSE;
    v_status VARCHAR;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    v_status := CASE p_decision
        WHEN 'Verified' THEN 'Verified'
        WHEN 'Completed' THEN 'Completed'
        WHEN 'RevisionRequested' THEN 'RevisionRequested'
        ELSE NULL
    END;
    IF v_status IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invalid task review decision.');
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.tasks tk
        JOIN public.projects p ON p.project_id = tk.project_id
        WHERE tk.task_id = p_task_id
          AND (
              p.client_id = v_uid
              OR EXISTS (
                  SELECT 1 FROM public.teams t
                  JOIN public.team_members tm ON tm.team_id = t.team_id
                  JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
                  WHERE t.project_id = tk.project_id
                    AND tm.is_team_leader = TRUE
                    AND wp.user_id = v_uid
              )
          )
    ) INTO v_allowed;

    IF NOT v_allowed THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the Team Leader or project client may verify or request revisions.');
    END IF;

    UPDATE public.tasks
    SET status = v_status,
        revision_notes = CASE WHEN v_status = 'RevisionRequested' THEN NULLIF(trim(COALESCE(p_revision_notes, '')), '') ELSE revision_notes END,
        completed_at = CASE WHEN v_status IN ('Verified', 'Completed') THEN NOW() ELSE completed_at END
    WHERE task_id = p_task_id;

    RETURN jsonb_build_object('success', true, 'task_id', p_task_id, 'status', v_status);
END;
$$;

REVOKE ALL ON FUNCTION public.review_project_task(UUID, VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.review_project_task(UUID, VARCHAR, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.submit_project_milestone(
    p_milestone_id UUID,
    p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_uid TEXT := public.skavia_uid();
    v_allowed BOOLEAN := FALSE;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.project_milestones pm
        JOIN public.teams t ON t.project_id = pm.project_id
        JOIN public.team_members tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE pm.milestone_id = p_milestone_id
          AND tm.is_team_leader = TRUE
          AND wp.user_id = v_uid
          AND pm.status IN ('EscrowHeld', 'Submitted')
    ) INTO v_allowed;

    IF NOT v_allowed THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the assigned Team Leader can submit an EscrowHeld milestone.');
    END IF;

    UPDATE public.project_milestones
    SET status = 'Submitted',
        submitted_at = NOW(),
        submitted_by = v_uid,
        revision_notes = COALESCE(NULLIF(trim(COALESCE(p_notes, '')), ''), revision_notes),
        updated_at = NOW()
    WHERE milestone_id = p_milestone_id;

    RETURN jsonb_build_object('success', true, 'milestone_id', p_milestone_id, 'status', 'Submitted');
END;
$$;

REVOKE ALL ON FUNCTION public.submit_project_milestone(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_project_milestone(UUID, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.approve_and_release_project_milestone(p_milestone_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_caller TEXT := public.skavia_uid();
    v_milestone RECORD;
    v_released_count INTEGER := 0;
    v_released_total DECIMAL(12, 2) := 0;
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_caller IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT pm.*, p.client_id INTO v_milestone
    FROM public.project_milestones pm
    JOIN public.projects p ON p.project_id = pm.project_id
    WHERE pm.milestone_id = p_milestone_id
    FOR UPDATE OF pm;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Project milestone not found.');
    END IF;
    IF v_milestone.client_id <> v_caller THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the project client can approve milestone release.');
    END IF;
    IF v_milestone.status = 'Released' THEN
        RETURN jsonb_build_object('success', true, 'already_released', true, 'milestone_id', p_milestone_id);
    END IF;
    IF v_milestone.status NOT IN ('EscrowHeld', 'Submitted', 'ClientApproved') THEN
        RETURN jsonb_build_object('success', false, 'error', format('Milestone status %s cannot be released yet.', v_milestone.status));
    END IF;

    UPDATE public.project_milestones
    SET status = 'Released',
        approved_by = v_caller,
        approved_at = COALESCE(approved_at, v_now),
        released_at = v_now,
        updated_at = v_now
    WHERE milestone_id = p_milestone_id;

    WITH updated_rows AS (
        UPDATE public.worker_earnings
        SET status = 'Available'
        WHERE project_milestone_id = p_milestone_id AND status = 'Pending'
        RETURNING amount
    )
    SELECT COUNT(*), COALESCE(SUM(amount), 0)
    INTO v_released_count, v_released_total
    FROM updated_rows;

    RETURN jsonb_build_object(
        'success', true,
        'milestone_id', p_milestone_id,
        'status', 'Released',
        'released_earnings_count', v_released_count,
        'released_pool_amount', v_released_total
    );
END;
$$;

REVOKE ALL ON FUNCTION public.approve_and_release_project_milestone(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.approve_and_release_project_milestone(UUID) TO authenticated;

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
    v_badge VARCHAR(50);
    v_review_id UUID;
BEGIN
    IF v_uid IS NULL OR v_uid = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;
    IF p_rating < 1 OR p_rating > 5 THEN
        RETURN jsonb_build_object('success', false, 'error', 'Rating must be between 1 and 5.');
    END IF;

    INSERT INTO public.reviews (worker_profile_id, service_request_id, project_id, client_id, rating, comment)
    VALUES (p_worker_profile_id, p_service_request_id, p_project_id, v_uid, p_rating, NULLIF(trim(COALESCE(p_comment, '')), ''))
    RETURNING review_id INTO v_review_id;

    SELECT COALESCE(ROUND(AVG(rating)::numeric, 2), 0.00), COUNT(*)::INTEGER
    INTO v_avg, v_count
    FROM public.reviews WHERE worker_profile_id = p_worker_profile_id;

    UPDATE public.worker_profiles
    SET rating_average = v_avg, total_reviews = v_count, updated_at = NOW()
    WHERE worker_profile_id = p_worker_profile_id;

    v_badge := CASE
        WHEN v_avg >= 4.8 AND v_count >= 5 THEN 'Top Rated Elite'
        WHEN v_avg >= 4.5 AND v_count >= 3 THEN 'Top Rated Specialist'
        WHEN v_count > 0 THEN 'Verified Specialist'
        ELSE 'New Specialist'
    END;

    INSERT INTO public.reputations (worker_profile_id, overall_score, total_ratings, badge_level, updated_at)
    VALUES (p_worker_profile_id, v_avg, v_count, v_badge, NOW())
    ON CONFLICT (worker_profile_id) DO UPDATE
    SET overall_score = EXCLUDED.overall_score,
        total_ratings = EXCLUDED.total_ratings,
        badge_level = EXCLUDED.badge_level,
        updated_at = NOW();

    RETURN jsonb_build_object('success', true, 'review_id', v_review_id, 'rating_average', v_avg, 'total_reviews', v_count);
END;
$$;

REVOKE ALL ON FUNCTION public.submit_worker_review(UUID, INTEGER, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_worker_review(UUID, INTEGER, TEXT, UUID, UUID) TO authenticated;

-- ------------------------------------------------------------------------------
-- 6. SCHEDULED MAINTENANCE & EPHEMERAL CHALLENGE CLEANUP RPC (service_role only)
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.purge_expired_ephemeral_challenges(p_batch_limit INTEGER DEFAULT 500)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_deleted_otp INTEGER := 0;
    v_deleted_webauthn INTEGER := 0;
    v_limit INTEGER := GREATEST(1, LEAST(5000, COALESCE(p_batch_limit, 500)));
BEGIN
    WITH expired_otps AS (
        SELECT id FROM public.user_sessions
        WHERE app_scope IN ('phone_otp', 'email_otp')
          AND expires_at IS NOT NULL
          AND expires_at < NOW() - INTERVAL '1 hour'
        LIMIT v_limit
    )
    DELETE FROM public.user_sessions s USING expired_otps e WHERE s.id = e.id;
    GET DIAGNOSTICS v_deleted_otp = ROW_COUNT;

    WITH expired_challenges AS (
        SELECT challenge_id FROM public.webauthn_challenges
        WHERE expires_at < NOW() - INTERVAL '1 hour'
        LIMIT v_limit
    )
    DELETE FROM public.webauthn_challenges w USING expired_challenges e WHERE w.challenge_id = e.challenge_id;
    GET DIAGNOSTICS v_deleted_webauthn = ROW_COUNT;

    RETURN jsonb_build_object(
        'success', true,
        'deleted_otp_sessions', v_deleted_otp,
        'deleted_webauthn_challenges', v_deleted_webauthn
    );
END;
$$;

REVOKE ALL ON FUNCTION public.purge_expired_ephemeral_challenges(INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.purge_expired_ephemeral_challenges(INTEGER) TO service_role;
