import { NextResponse } from 'next/server';
import { z } from 'zod';
import { recordAdminAudit } from '@/server/audit/logger';
import {
  generateSecureToken,
  hashToken,
} from '@/server/auth/crypto-tokens';
import { AuthorizationError } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';
import { resolveActivationOrigin } from '@/server/http/origin';
import { sendAdminInvitationEmail } from '@/server/services/email';

const InvitationMutationSchema = z.object({
  action: z.enum(['resend', 'revoke', 'approve', 'archive', 'restore']),
  expiresInHours: z.number().int().min(1).max(168).default(24),
});

export async function POST(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(
    req,
    { permission: 'admin.invite', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const inv = await repo.getInvitationById(id);
      if (!inv) {
        throw new AuthorizationError('NOT_FOUND', 'Invitation record not found.', 404);
      }

      if (!session.isPrimarySuperAdmin && inv.invited_by !== session.userId) {
        throw new AuthorizationError('INVITATION_SCOPE_DENIED', 'You can manage invitations created by your account only.', 403);
      }

      const input = InvitationMutationSchema.parse(await req.json());
      if (inv.archived_at && input.action !== 'restore') {
        throw new AuthorizationError(
          'INVITATION_ARCHIVED',
          'Restore this invitation before changing its lifecycle.',
          409
        );
      }

      if (input.action === 'archive' || input.action === 'restore') {
        const archived = input.action === 'archive';
        if (archived) {
          const eligible =
            inv.status === 'Revoked' ||
            inv.status === 'Expired' ||
            inv.status === 'Suspended' ||
            (inv.status === 'Active' && Boolean(inv.activated_user_id));
          if (!eligible || inv.archived_at) {
            throw new AuthorizationError(
              'INVITATION_NOT_ARCHIVABLE',
              'Only revoked, expired, suspended, or activated invitations can be archived.',
              409
            );
          }
        } else if (!inv.archived_at) {
          throw new AuthorizationError(
            'INVITATION_NOT_ARCHIVED',
            'Invitation is not archived.',
            409
          );
        }

        const updated = await repo.archiveAdminInvitation({
          invitationId: inv.invitation_id,
          actorUserId: session.userId,
          archived,
          expectedStatus: inv.status,
        });
        if (!updated) {
          throw new AuthorizationError(
            'INVITATION_CHANGED',
            'Invitation changed before the archive action completed. Refresh and try again.',
            409
          );
        }
        await recordAdminAudit(repo, {
          userId: session.userId,
          action: archived ? 'admin.invitation.archived' : 'admin.invitation.restored',
          entityType: 'admin_invitation',
          entityId: inv.invitation_id,
          details: { invited_email: inv.email, status: inv.status },
          ipAddress,
          correlationId,
        });
        return NextResponse.json({
          invitation: { ...updated, token_hash: undefined },
        });
      }

      if (input.action === 'revoke') {
        if (inv.status === 'Active') {
          throw new AuthorizationError(
            'ALREADY_ACTIVE',
            'Invitation is already activated; suspend or edit the admin account directly.',
            400
          );
        }
        const revoked = await repo.updateInvitationState(inv.invitation_id, {
          status: 'Revoked',
          revoked_at: new Date().toISOString(),
        });
        await recordAdminAudit(repo, {
          userId: session.userId,
          action: 'admin.invitation.revoked',
          entityType: 'admin_invitation',
          entityId: inv.invitation_id,
          details: { invited_email: inv.email },
          ipAddress,
          correlationId,
        });
        return NextResponse.json({
          invitation: { ...revoked, token_hash: undefined },
        });
      }

      if (input.action === 'approve') {
        if (!session.isPrimarySuperAdmin) {
          throw new AuthorizationError('PRIMARY_SUPERADMIN_ONLY', 'Only Super Admin may approve an administrative invitation.', 403);
        }
        if (inv.status !== 'PendingApproval' || !inv.activated_user_id) {
          throw new AuthorizationError(
            'INVALID_APPROVAL_STATE',
            'Only invitations in PendingApproval status with an onboarded Firebase account can be approved.',
            400
          );
        }
        await repo.updateAdminPermissions(
          inv.activated_user_id,
          { reactivate: true },
          session.userId
        );
        const now = new Date().toISOString();
        const approved = await repo.updateInvitationState(inv.invitation_id, {
          status: 'Active',
          approved_by: session.userId,
          approved_at: now,
          activated_at: inv.activated_at ?? now,
        });
        await recordAdminAudit(repo, {
          userId: session.userId,
          action: 'admin.invitation.approved',
          entityType: 'admin_invitation',
          entityId: inv.invitation_id,
          details: {
            invited_email: inv.email,
            activated_user_id: inv.activated_user_id,
          },
          ipAddress,
          correlationId,
        });
        return NextResponse.json({
          invitation: { ...approved, token_hash: undefined },
        });
      }

      // action === 'resend': invalidate old token via fresh hash + extend expiry
      if (
        inv.status === 'Active' ||
        inv.status === 'Revoked' ||
        inv.status === 'PendingApproval' ||
        inv.status === 'SetupInProgress'
      ) {
        throw new AuthorizationError(
          'INVALID_RESEND_STATE',
          `Cannot resend an invitation in ${inv.status} state.`,
          400
        );
      }

      const rawToken = generateSecureToken();
      const tokenHash = hashToken(rawToken);
      const expiresAt = new Date(
        Date.now() + input.expiresInHours * 60 * 60 * 1000
      ).toISOString();
      const activationUrl = `${resolveActivationOrigin(req)}/activate?token=${encodeURIComponent(
        rawToken
      )}`;

      await repo.updateInvitationState(inv.invitation_id, {
        token_hash: tokenHash,
        expires_at: expiresAt,
        status: 'Invited',
        delivery_status: 'Pending',
      });

      const emailResult = await sendAdminInvitationEmail({
        to: inv.email,
        fullName: inv.full_name,
        roleName: inv.role_name,
        branchNames: inv.assigned_branch_names,
        activationUrl,
        expiresAt,
        invitedByName: session.fullName,
        idempotencyKey: `admin-invite-resend:${inv.invitation_id}:${tokenHash.slice(0, 12)}`,
      });

      const resent = await repo.updateInvitationState(inv.invitation_id, {
        status:
          emailResult.status === 'Sent'
            ? 'Delivered'
            : 'Failed',
        delivery_status: emailResult.status,
        delivery_error: emailResult.error ?? null,
        sent_at: emailResult.status === 'Sent' ? new Date().toISOString() : inv.sent_at,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'admin.invitation.resent',
        entityType: 'admin_invitation',
        entityId: inv.invitation_id,
        details: {
          invited_email: inv.email,
          delivery_status: emailResult.status,
          expires_at: expiresAt,
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({
        invitation: { ...resent, token_hash: undefined },
        emailDelivery: {
          status: emailResult.status,
          provider: emailResult.provider,
          error: emailResult.error ?? null,
        },
        manualActivationUrl:
          emailResult.status !== 'Sent' ? activationUrl : undefined,
      }, { status: emailResult.status === 'Sent' ? 200 : 202 });
    }
  );
}

