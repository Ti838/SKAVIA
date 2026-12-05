import { NextResponse } from 'next/server';
import { NotificationBroadcastSchema } from '@/lib/contracts';
import { recordAdminAudit } from '@/server/audit/logger';
import { AuthorizationError } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'system.settings.manage' },
    async ({ repo }) => {
      const url = new URL(req.url);
      const rawLimit = Number(url.searchParams.get('limit') ?? '50');
      const limit = Number.isFinite(rawLimit) && rawLimit > 0 ? Math.min(rawLimit, 200) : 50;
      const notifications = await repo.listNotifications(limit);
      return NextResponse.json({ notifications });
    }
  );
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'system.settings.manage', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = NotificationBroadcastSchema.parse(await req.json());

      if (input.targetMode === 'role' && !input.targetRole) {
        throw new AuthorizationError(
          'INVALID_TARGET_ROLE',
          'targetRole is required when targetMode is "role".',
          400
        );
      }
      if (input.targetMode === 'user' && !input.targetUserId) {
        throw new AuthorizationError(
          'INVALID_TARGET_USER',
          'targetUserId is required when targetMode is "user".',
          400
        );
      }

      const result = await repo.sendBroadcastNotification({
        targetMode: input.targetMode,
        targetRole: input.targetRole,
        targetUserId: input.targetUserId,
        title: input.title,
        body: input.body,
        category: input.category,
        actionRoute: input.actionRoute,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'notification.broadcast.sent',
        entityType: 'notification',
        entityId: input.targetUserId ?? input.targetRole ?? 'all',
        details: {
          target_mode: input.targetMode,
          target_role: input.targetRole ?? null,
          category: input.category,
          sent_count: result.sentCount,
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ ok: true, sentCount: result.sentCount }, { status: 201 });
    }
  );
}
