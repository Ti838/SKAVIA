-- ==============================================================================
-- MIGRATION 15: FIX SERVICE_REQUEST PRIVILEGED FIELD TRIGGER EXECUTION CONTEXT
-- Ensures current_user reflects the calling role ('anon' / 'authenticated') when
-- guarding status, payment_status, escrow_status, agreed_price, and OTP fields.
-- SECURITY DEFINER RPCs still run as postgres and bypass cleanly.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.fn_protect_service_request_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
BEGIN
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

REVOKE ALL ON FUNCTION public.fn_protect_service_request_privileged_fields() FROM PUBLIC, anon, authenticated;
