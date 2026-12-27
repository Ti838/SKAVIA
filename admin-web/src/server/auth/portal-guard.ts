import { cache } from 'react';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import type { AdminRoleName, AdminSessionContext, PermissionKey } from '@/lib/contracts';
import { AuthorizationError } from './rbac';
import { ADMIN_SESSION_COOKIE, resolveVerifiedAdminSession } from './session';
import { getAdminRepository } from '@/server/db/store-factory';

/** The layout and the page both need the session. This checks it once per page load. */
export const getPageSession = cache(() => resolveVerifiedAdminSession(getAdminRepository()));

export interface AdminPortalGateOptions {
  permission?: PermissionKey;
  primarySuperAdminOnly?: boolean;
  allowedRoles?: AdminRoleName[];
}

export async function requireAdminPortalAccess(
  options: AdminPortalGateOptions = {}
): Promise<AdminSessionContext> {
  const cookieStore = await cookies();
  if (!cookieStore.get(ADMIN_SESSION_COOKIE)?.value) {
    redirect('/login');
  }

  let session: AdminSessionContext;
  try {
    session = await getPageSession();
  } catch (err) {
    if (err instanceof AuthorizationError) {
      redirect('/login');
    }
    throw err;
  }

  if (options.primarySuperAdminOnly && !session.isPrimarySuperAdmin) {
    redirect('/access-denied');
  }
  if (options.allowedRoles && !options.allowedRoles.includes(session.primaryRole)) {
    redirect('/access-denied');
  }
  if (options.permission && !session.effectivePermissions.includes(options.permission)) {
    redirect('/access-denied');
  }

  return session;
}
