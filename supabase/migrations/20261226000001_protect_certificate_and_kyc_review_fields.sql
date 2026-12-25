-- Workers can insert and edit their own certificates and submit verification
-- documents. Without this, a direct API call could also set the review result
-- (certificates.is_verified, verifications.status), so a worker could mark
-- their own certificate as verified. Only reviewers (service_role) may do that.

CREATE OR REPLACE FUNCTION public.protect_certificates_review_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF TG_OP = 'INSERT' THEN
            NEW.is_verified := FALSE;
        ELSIF NEW.is_verified IS DISTINCT FROM OLD.is_verified AND NEW.is_verified THEN
            RAISE EXCEPTION 'Only a reviewer can verify a certificate.' USING ERRCODE = '42501';
        ELSIF NEW.title IS DISTINCT FROM OLD.title
           OR NEW.issuing_authority IS DISTINCT FROM OLD.issuing_authority
           OR NEW.document_url IS DISTINCT FROM OLD.document_url
           OR NEW.issued_date IS DISTINCT FROM OLD.issued_date THEN
            -- An edited certificate has to be reviewed again.
            NEW.is_verified := FALSE;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_certificates_review_fields() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_certificates_review_fields ON public.certificates;
CREATE TRIGGER trg_protect_certificates_review_fields
    BEFORE INSERT OR UPDATE ON public.certificates
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_certificates_review_fields();

CREATE OR REPLACE FUNCTION public.protect_verifications_review_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        NEW.status := 'Pending';
        NEW.reviewed_by := NULL;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_verifications_review_fields() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_verifications_review_fields ON public.verifications;
CREATE TRIGGER trg_protect_verifications_review_fields
    BEFORE INSERT ON public.verifications
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_verifications_review_fields();
