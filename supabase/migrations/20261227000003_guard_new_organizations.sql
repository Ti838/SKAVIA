-- The organization guard only ran on updates, so a new organization could be
-- inserted as already verified. New ones always start as Pending; only a
-- reviewer (service_role) sets the result.
CREATE OR REPLACE FUNCTION public.protect_new_organization_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        NEW.verification_status := 'Pending';
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.protect_new_organization_status() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_new_organization_status ON public.organization_profiles;
CREATE TRIGGER trg_protect_new_organization_status
    BEFORE INSERT ON public.organization_profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_new_organization_status();
