import { NextResponse } from 'next/server';
import { z } from 'zod';
import { recordAdminAudit } from '@/server/audit/logger';
import { assertCompanyDeskRole } from '@/server/auth/company-desk';
import { AuthorizationError } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

const ReplySchema = z.object({ text: z.string().trim().min(1).max(4000) });
const ConversationId = z.string().uuid();

type Context = { params: Promise<{ id: string }> };

// One answer for a missing chat and a private one, so ids reveal nothing.
const notFound = () => new AuthorizationError('NOT_FOUND', 'Conversation not found.', 404);

export async function GET(req: Request, context: Context) {
  const { id } = await context.params;
  return withAdminRoute(req, { permission: 'complaint.view' }, async ({ session, repo }) => {
    assertCompanyDeskRole(session);
    const thread = await repo.getDeskThread(ConversationId.parse(id));
    if (!thread) throw notFound();
    return NextResponse.json({ conversation: thread.conversation, messages: thread.messages });
  });
}

/** Marks what the other person wrote as read, as opening the chat in the app does. */
export async function PATCH(req: Request, context: Context) {
  const { id } = await context.params;
  return withAdminRoute(req, { permission: 'complaint.view' }, async ({ session, repo }) => {
    assertCompanyDeskRole(session);
    if (!(await repo.markDeskThreadRead(ConversationId.parse(id)))) throw notFound();
    return NextResponse.json({ ok: true });
  });
}

export async function POST(req: Request, context: Context) {
  const { id } = await context.params;
  return withAdminRoute(
    req,
    { permission: 'complaint.manage' },
    async ({ session, repo, correlationId, ipAddress }) => {
      assertCompanyDeskRole(session);
      const conversationId = ConversationId.parse(id);
      const { text } = ReplySchema.parse(await req.json());
      const thread = await repo.getDeskThread(conversationId);
      if (!thread) throw notFound();

      // Written first: the message carries the desk account, so this entry is the
      // only record of who wrote it. If it cannot be saved, nothing is sent.
      const messageId = crypto.randomUUID();
      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'company_desk.reply',
        entityType: 'conversation',
        entityId: conversationId,
        details: { message_id: messageId, sent_as: thread.deskUserId },
        ipAddress,
        correlationId,
      });

      const result = await repo.sendDeskReply({ conversationId, messageId, text });
      if (result.status === 'not_found') throw notFound();
      if (result.status === 'blocked') {
        throw new AuthorizationError(
          'CONVERSATION_BLOCKED',
          'One side has blocked the other, so no message can be sent.',
          409
        );
      }
      return NextResponse.json({ message: result.message, notified: result.notified });
    }
  );
}
