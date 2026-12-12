-- Archive completed operational records without deleting their history.
ALTER TABLE public.admin_invitations
    ADD COLUMN IF NOT EXISTS archived_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS archived_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL;

ALTER TABLE public.support_tickets
    ADD COLUMN IF NOT EXISTS archived_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS archived_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL;

ALTER TABLE public.maker_checker_approvals
    ADD COLUMN IF NOT EXISTS archived_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS archived_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL;

ALTER TABLE public.payout_requests
    ADD COLUMN IF NOT EXISTS archived_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS archived_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL;

ALTER TABLE public.refund_requests
    ADD COLUMN IF NOT EXISTS archived_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS archived_by TEXT REFERENCES public.users(user_id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_admin_invitations_archived
    ON public.admin_invitations (created_at DESC)
    WHERE archived_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_support_tickets_archived
    ON public.support_tickets (created_at DESC)
    WHERE archived_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_maker_checker_approvals_archived
    ON public.maker_checker_approvals (created_at DESC)
    WHERE archived_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_payout_requests_archived
    ON public.payout_requests (created_at DESC)
    WHERE archived_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_refund_requests_archived
    ON public.refund_requests (created_at DESC)
    WHERE archived_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.fn_protect_support_ticket_requester_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF current_setting('role', true) = 'service_role' OR public.is_skavia_admin() THEN
        RETURN NEW;
    END IF;

    IF OLD.archived_at IS NOT NULL THEN
        RAISE EXCEPTION 'Archived support tickets must be restored by an administrator before reopening.';
    END IF;

    IF OLD.status NOT IN ('RESOLVED', 'CLOSED') OR NEW.status <> 'OPEN' THEN
        RAISE EXCEPTION 'Requesters may only reopen resolved or closed tickets.';
    END IF;

    IF NEW.assigned_to IS DISTINCT FROM OLD.assigned_to
       OR NEW.priority IS DISTINCT FROM OLD.priority
       OR NEW.escalated_to_admin IS DISTINCT FROM OLD.escalated_to_admin
       OR NEW.requester_id IS DISTINCT FROM OLD.requester_id
       OR NEW.ticket_number IS DISTINCT FROM OLD.ticket_number
       OR NEW.archived_at IS DISTINCT FROM OLD.archived_at
       OR NEW.archived_by IS DISTINCT FROM OLD.archived_by THEN
        RAISE EXCEPTION 'Protected support ticket fields cannot be altered directly.';
    END IF;

    NEW.reopened_count := OLD.reopened_count + 1;
    NEW.resolved_at := NULL;
    NEW.closed_at := NULL;
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;
