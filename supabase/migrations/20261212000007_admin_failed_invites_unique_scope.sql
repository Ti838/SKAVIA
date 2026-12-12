-- Failed-delivery invitations remain valid for secure manual handoff and
-- therefore must still block a duplicate active invitation for that email.

BEGIN;

CREATE UNIQUE INDEX idx_admin_invitations_unique_open_email_v2
    ON public.admin_invitations (lower(email))
    WHERE status IN (
        'Draft', 'Invited', 'Delivered', 'Opened', 'SetupInProgress',
        'PendingApproval', 'Failed'
    );

DROP INDEX IF EXISTS public.idx_admin_invitations_unique_open_email;

COMMIT;
