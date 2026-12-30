import { NextResponse } from 'next/server';
import { ZodError } from 'zod';
import type { AdminSessionContext, AdminWorkspaceKey, PermissionKey } from '@/lib/contracts';
import { getAdminRepository } from '../db/store-factory';
import type { AdminRepository } from '../db/repository';
import { ServerConfigError } from '../config/env';
import {
  AuthorizationError,
  assertAuthorized,
  assertPrimarySuperAdminOnly,
  assertStepUp,
} from '../auth/rbac';
import { resolveVerifiedAdminSession } from '../auth/session';
import { extractClientIp } from '../audit/logger';
import { ApkInspectionError } from '../releases/apk-inspector';
import { ReleaseValidationError } from '../releases/release-validator';

export interface AdminRequestContext {
  session: AdminSessionContext;
  repo: AdminRepository;
  correlationId: string;
  ipAddress: string;
}

export interface GuardOptions {
  permission?: PermissionKey;
  requireStepUp?: boolean;
  requirePrimarySuperAdmin?: boolean;
  targetBranchId?: string | null;
}

// /api/admin/auth/* is each admin's own sessions and passkeys, so it needs no workspace.
const API_WORKSPACE_PREFIXES: Array<[string, AdminWorkspaceKey]> = [
  ['/api/admin/admins', 'admins'],
  ['/api/admin/invitations', 'admins'],
  ['/api/admin/branches', 'branches'],
  ['/api/admin/workers', 'verifications'],
  ['/api/admin/verifications', 'verifications'],
  ['/api/admin/customers', 'companies'],
  ['/api/admin/services', 'services'],
  ['/api/admin/bookings', 'projects'],
  ['/api/admin/teams', 'projects'],
  ['/api/admin/disputes', 'support'],
  ['/api/admin/support', 'support'],
  ['/api/admin/messages', 'support'],
  ['/api/admin/finance/payouts', 'payments'],
  ['/api/admin/finance/commissions', 'payments'],
  ['/api/admin/finance/approvals', 'payments'],
  ['/api/admin/finance/requests', 'payments'],
  ['/api/admin/finance', 'finance'],
  ['/api/admin/reports', 'reports'],
  ['/api/admin/security', 'security'],
  ['/api/admin/notifications', 'emails'],
  ['/api/admin/releases', 'settings'],
  ['/api/admin/settings', 'settings'],
  ['/api/admin/dashboard', 'dashboard'],
  ['/api/admin/search', 'dashboard'],
];

function workspaceForAdminApi(url: string): AdminWorkspaceKey | null {
  const pathname = new URL(url).pathname;
  return API_WORKSPACE_PREFIXES.find(([prefix]) =>
    pathname === prefix || pathname.startsWith(`${prefix}/`)
  )?.[1] ?? null;
}

export function jsonErrorResponse(error: unknown, correlationId: string) {
  if (error instanceof AuthorizationError) {
    return NextResponse.json(
      {
        error: {
          code: error.code,
          message: error.message,
          correlationId,
        },
      },
      { status: error.statusCode }
    );
  }

  if (error instanceof ServerConfigError) {
    return NextResponse.json(
      {
        error: {
          code: error.code,
          message: error.message,
          correlationId,
        },
      },
      { status: 503 }
    );
  }

  if (error instanceof ApkInspectionError || error instanceof ReleaseValidationError) {
    return NextResponse.json(
      {
        error: {
          code: error.code,
          message: error.message,
          correlationId,
        },
      },
      { status: error.statusCode }
    );
  }

  if (error instanceof ZodError) {
    return NextResponse.json(
      {
        error: {
          code: 'VALIDATION_ERROR',
          message: error.issues.map((i) => `${i.path.join('.')}: ${i.message}`).join('; '),
          correlationId,
        },
      },
      { status: 400 }
    );
  }

  console.error('[AdminRouteError]', { correlationId, error });
  return NextResponse.json(
    {
      error: {
        code: 'INTERNAL_ERROR',
        message: 'Something went wrong on our side. Try again in a moment.',
        correlationId,
      },
    },
    { status: 500 }
  );
}

/**
 * Wraps an Admin Web route handler in fail-closed authentication, workspace isolation, RBAC/branch checks,
 * optional MFA step-up enforcement, structured error serialization, and 403 security telemetry auditing.
 */
export async function withAdminRoute(
  req: Request,
  options: GuardOptions,
  handler: (ctx: AdminRequestContext) => Promise<NextResponse>
): Promise<NextResponse> {
  const correlationId =
    req.headers.get('x-correlation-id') || crypto.randomUUID();
  const ipAddress = extractClientIp(req);

  try {
    const repo = getAdminRepository();
    const session = await resolveVerifiedAdminSession(repo, req);

    const requiredWorkspace = workspaceForAdminApi(req.url);
    if (
      requiredWorkspace &&
      !session.isPrimarySuperAdmin &&
      !session.assignedWorkspaces.includes(requiredWorkspace)
    ) {
      throw new AuthorizationError(
        'WORKSPACE_ACCESS_DENIED',
        'This account is not assigned to the required management workspace.',
        403
      );
    }

    if (options.requirePrimarySuperAdmin) {
      assertPrimarySuperAdminOnly(session);
    }

    if (options.permission) {
      assertAuthorized(session, {
        permission: options.permission,
        requireStepUp: options.requireStepUp,
        targetBranchId: options.targetBranchId,
      });
    } else if (options.requireStepUp) {
      assertStepUp(session);
    }

    const res = await handler({
      session,
      repo,
      correlationId,
      ipAddress,
    });
    res.headers.set('X-Correlation-Id', correlationId);
    res.headers.set('Cache-Control', 'no-store');
    return res;
  } catch (error) {
    if (error instanceof AuthorizationError && error.statusCode === 403) {
      // Best-effort security telemetry when authenticated actor attempts forbidden access
      try {
        const repo = getAdminRepository();
        const session = await resolveVerifiedAdminSession(repo, req).catch(
          () => null
        );
        if (session) {
          await repo.writeAuditLog({
            userId: session.userId,
            action: 'security.access.denied',
            entityType: 'api_route',
            entityId: new URL(req.url).pathname,
            details: {
              correlation_id: correlationId,
              required_permission: options.permission ?? null,
              reason: error.code,
            },
            ipAddress,
          });
        }
      } catch {
        // Do not obscure original 403
      }
    }

    const res = jsonErrorResponse(error, correlationId);
    res.headers.set('X-Correlation-Id', correlationId);
    res.headers.set('Cache-Control', 'no-store');
    return res;
  }
}

