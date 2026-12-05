import { NextResponse } from 'next/server';
import { z } from 'zod';
import { recordAdminAudit } from '@/server/audit/logger';
import { assertAuthorized, AuthorizationError } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

const TicketMutationSchema = z.object({
  status: z
    .enum(['OPEN', 'ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_USER', 'RESOLVED', 'CLOSED'])
    .optional(),
  priority: z.enum(['Low', 'Medium', 'High', 'Urgent']).optional(),
  assignedTo: z.string().trim().min(2).max(128).nullable().optional(),
  escalate: z.boolean().optional(),
  replyBody: z.string().trim().min(2).max(4000).optional(),
  isInternalNote: z.boolean().optional(),
});

export async function PATCH(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(
    req,
    { permission: 'complaint.manage' },
    async ({ session, repo, correlationId, ipAddress }) => {
      const existing = (await repo.listSupportTickets({ branchFilter: null })).find(
        (t) => t.ticket_id === id
      );
      if (!existing) {
        throw new AuthorizationError('NOT_FOUND', 'Support ticket not found.', 404);
      }
      assertAuthorized(session, {
        permission: 'complaint.manage',
        targetBranchId: existing.branch_id,
      });

      const input = TicketMutationSchema.parse(await req.json());
      const ticket = await repo.mutateSupportTicket({
        ticketId: id,
        actorUserId: session.userId,
        status: input.status,
        priority: input.priority,
        assignedTo: input.assignedTo,
        escalate: input.escalate,
        replyBody: input.replyBody,
        isInternalNote: input.isInternalNote,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'support.ticket.updated',
        entityType: 'support_ticket',
        entityId: id,
        details: {
          ticket_number: ticket.ticket_number,
          status: ticket.status,
          priority: ticket.priority,
          escalated_to_admin: ticket.escalated_to_admin,
          has_public_reply: Boolean(input.replyBody && !input.isInternalNote),
          has_internal_note: Boolean(input.replyBody && input.isInternalNote),
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ ticket });
    }
  );
}
