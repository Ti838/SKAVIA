import type { AdminRepository } from '../db/repository';
import { AuthorizationError } from './rbac';

/**
 * The Super Admin is above everyone: no other admin may change that account.
 * With `includeCompanyAdmins`, Company Admin accounts are protected the same way.
 */
export async function assertMayChangeAccount(
  repo: AdminRepository,
  actorIsSuperAdmin: boolean,
  target: { userId?: string | null; email?: string | null },
  options: { includeCompanyAdmins?: boolean } = {}
): Promise<void> {
  if (actorIsSuperAdmin) return;
  const email = target.email?.trim().toLowerCase();
  let roles: string[] = [];
  if (target.userId) {
    roles = (await repo.resolveAdminIdentity(target.userId))?.roles ?? [];
  } else if (email) {
    const admins = await repo.listAdmins();
    roles = admins.find((admin) => admin.email?.toLowerCase() === email)?.roles ?? [];
  }
  if (
    roles.includes('Super Admin') ||
    (options.includeCompanyAdmins && roles.includes('Company Admin'))
  ) {
    throw new AuthorizationError(
      'PROTECTED_ACCOUNT',
      'This account belongs to a higher administrator. Only the Super Admin can change it.',
      403
    );
  }
}
