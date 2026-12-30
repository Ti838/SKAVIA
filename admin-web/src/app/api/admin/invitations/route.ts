import { NextResponse } from 'next/server';
import { AdminInviteCreateSchema, INVITABLE_ROLE_WORKSPACE_CEILINGS } from '@/lib/contracts';
import { recordAdminAudit } from '@/server/audit/logger';
import {
  generateSecureToken,
  hashToken,
} from '@/server/auth/crypto-tokens';
import { AuthorizationError, DEFAULT_ROLE_PERMISSION_TEMPLATES } from '@/server/auth/rbac';
import { getServerEnvConfig } from '@/server/config/env';
import { assertMayChangeAccount } from '@/server/auth/protected-accounts';
import { withAdminRoute } from '@/server/http/guard';
import { resolveActivationOrigin } from '@/server/http/origin';
import { sendAdminInvitationEmail } from '@/server/services/email';

export async function GET(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'admin.view' },
    async ({ session, repo }) => {
      if (!session.isPrimarySuperAdmin && session.primaryRole !== 'Company Admin') {
        throw new AuthorizationError('INVITATION_ACCESS_DENIED', 'Only Super Admin and Company Admin can view administrative invitations.', 403);
      }
      const invitations = await repo.listAdminInvitations(
        session.isPrimarySuperAdmin ? undefined : session.userId,
        new URL(req.url).searchParams.get('archived') === 'true'
      );
      return NextResponse.json({
        invitations: invitations.map((inv) => ({
          ...inv,
          token_hash: undefined,
        })),
      });
    }
  );
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'admin.invite', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const body = (await req.json()) as Record<string, unknown>;
      const input = AdminInviteCreateSchema.parse(body);
      const canInviteRole =
        (session.isPrimarySuperAdmin && input.roleName === 'Company Admin') ||
        (session.primaryRole === 'Company Admin' && input.roleName === 'Branch Manager');
      if (!canInviteRole) {
        throw new AuthorizationError(
          'INVITATION_HIERARCHY_VIOLATION',
          session.isPrimarySuperAdmin
            ? 'Super Admin invitations are for Company Admins. Company Admins invite Branch Managers.'
            : 'Company Admins may invite Branch Managers only.',
          403
        );
      }
      const allowedRoleWorkspaces = INVITABLE_ROLE_WORKSPACE_CEILINGS[input.roleName];
      if (input.workspaceKeys.some((key) => !allowedRoleWorkspaces.includes(key))) {
        throw new AuthorizationError(
          'INVITATION_WORKSPACE_ESCALATION',
          'The invited role cannot be assigned Super Admin-only workspaces.',
          403
        );
      }
      const rolePermissionCeiling = new Set(
        DEFAULT_ROLE_PERMISSION_TEMPLATES[input.roleName].permissions
      );
      if (input.permissionProfile.some(
        (item) =>
          item.effect === 'ALLOW' &&
          (!rolePermissionCeiling.has(item.permissionKey) ||
            !session.effectivePermissions.includes(item.permissionKey))
      )) {
        throw new AuthorizationError(
          'INVITATION_PERMISSION_ESCALATION',
          'Invitations may grant only permissions available to both the target role and inviter.',
          403
        );
      }
      await assertMayChangeAccount(repo, session.isPrimarySuperAdmin, { email: input.email }, { includeCompanyAdmins: true });
      const ttlHours =
        typeof body.expiresInHours === 'number'
          ? input.expiresInHours
          : getServerEnvConfig().inviteTtlHours;
      const rawToken = generateSecureToken();
      const tokenHash = hashToken(rawToken);
      const expiresAt = new Date(Date.now() + ttlHours * 60 * 60 * 1000).toISOString();

      let created: Awaited<ReturnType<typeof repo.createAdminInvitation>>;
      try {
        created = await repo.createAdminInvitation({
          fullName: input.fullName,
          email: input.email,
          roleName: input.roleName,
          branchIds: input.branchIds,
          workspaceKeys: input.workspaceKeys,
          defaultWorkspace: input.defaultWorkspace,
          permissionProfile: input.permissionProfile,
          note: input.note,
          tokenHash,
          requireApproval: session.isPrimarySuperAdmin ? input.requireApproval : true,
          expiresAt,
          invitedBy: session.userId,
        });
      } catch (err) {
        const msg = err instanceof Error ? err.message : 'Unable to create invitation';
        if (/already exists|pending approval|active invitation/i.test(msg)) {
          throw new AuthorizationError('DUPLICATE_ADMIN_INVITE', msg, 409);
        }
        if (/branch|missing|does not exist/i.test(msg)) {
          throw new AuthorizationError('INVALID_BRANCH_SCOPE', msg, 400);
        }
        throw err;
      }

      const activationUrl = `${resolveActivationOrigin(req)}/activate?token=${encodeURIComponent(
        rawToken
      )}`;

      const emailResult = await sendAdminInvitationEmail({
        to: created.email,
        fullName: created.full_name,
        roleName: created.role_name,
        branchNames: created.assigned_branch_names,
        workspaceNames: created.assigned_workspace_keys,
        defaultWorkspace: created.default_workspace_key,
        activationUrl,
        expiresAt: created.expires_at,
        invitedByName: session.fullName,
        idempotencyKey: `admin-invite:${created.invitation_id}`,
      });

      const updated = await repo.updateInvitationState(created.invitation_id, {
        status:
          emailResult.status === 'Sent'
            ? 'Delivered'
            : emailResult.status === 'NotConfigured' || emailResult.status === 'DeliveryFailed'
              ? 'Failed'
              : 'Invited',
        delivery_status: emailResult.status,
        delivery_error: emailResult.error ?? null,
        sent_at: emailResult.status === 'Sent' ? new Date().toISOString() : null,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'admin.invitation.created',
        entityType: 'admin_invitation',
        entityId: created.invitation_id,
        details: {
          invited_email: created.email,
          role: created.role_name,
          branch_ids: created.assigned_branch_ids,
          delivery_status: emailResult.status,
          require_approval: created.require_approval,
          expires_at: created.expires_at,
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json(
        {
          invitation: { ...updated, token_hash: undefined },
          emailDelivery: {
            status: emailResult.status,
            provider: emailResult.provider,
            error: emailResult.error ?? null,
          },
          // Only returned once in HTTP response when automated email transport is not configured
          manualActivationUrl:
            emailResult.status !== 'Sent' ? activationUrl : undefined,
        },
        { status: emailResult.status === 'Sent' ? 201 : 202 }
      );
    }
  );
}

