import type { AdminSessionContext } from '@/lib/contracts';
import { AuthorizationError } from './rbac';

/** Company desk chats are for Super Admin and Company Admin, whatever permissions others were given. */
export function assertCompanyDeskRole(session: AdminSessionContext): void {
  if (session.primaryRole !== 'Super Admin' && session.primaryRole !== 'Company Admin') {
    throw new AuthorizationError(
      'COMPANY_DESK_ROLE_REQUIRED',
      'Only a Super Admin or Company Admin can open company messages.',
      403
    );
  }
}
