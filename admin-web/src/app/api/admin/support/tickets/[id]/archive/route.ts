import { NextResponse } from 'next/server';
import { z } from 'zod';
import { recordAdminAudit } from '@/server/audit/logger';
import { assertAuthorized, AuthorizationError } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

const ArchiveSchema = z.object({
  action: z.enum(['archive', 'restore']),
});

export async function POST(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(
    req,
    { permission: 'complaint.manage', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = ArchiveSchema.parse(await req.json());
      const [activeTickets, archivedTickets] = await Promise.all([
        repo.listSupportTickets({ branchFilter: null }),
        repo.listSupportTickets({ branchFilter: null, archivedOnly: true }),
      ]);
      const ticket = [...activeTickets, ...archivedTickets].find(
        (item) => item.ticket_id === id
      );
      if (!ticket) {
        throw new AuthorizationError('NOT_FOUND', 'Support ticket not found.', 404);
      }

      assertAuthorized(session, {
        permission: 'complaint.manage',
        requireStepUp: true,
        targetBranchId: ticket.branch_id,
      });

      const archiving = input.action === 'archive';
      if (archiving && (ticket.archived_at || !['RESOLVED', 'CLOSED'].includes(ticket.status))) {
        throw new AuthorizationError(
          'TICKET_NOT_ARCHIVABLE',
          'Only resolved or closed, unarchived support tickets can be archived.',
          409
        );
      }
      if (!archiving && !ticket.archived_at) {
        throw new AuthorizationError('TICKET_NOT_ARCHIVED', 'Support ticket is not archived.', 409);
      }

      const updated = await repo.mutateSupportTicket({
        ticketId: id,
        actorUserId: session.userId,
        archive: archiving,
      });
      await recordAdminAudit(repo, {
        userId: session.userId,
        action: archiving ? 'support.ticket.archived' : 'support.ticket.restored',
        entityType: 'support_ticket',
        entityId: id,
        details: { ticket_number: updated.ticket_number, status: updated.status },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ ticket: updated });
    }
  );
}
