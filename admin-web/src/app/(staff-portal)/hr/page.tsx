import { redirect } from 'next/navigation';
import HrPortalScreen from '@/features/hr/HrPortalScreen';
import { AuthorizationError } from '@/server/auth/rbac';
import { resolveHrActor } from '@/server/auth/staff-session';

export default async function HrPortalPage() {
  try {
    const actor = await resolveHrActor(false);
    return <HrPortalScreen actorLabel={actor.roleLabel} canInviteStaff={actor.canInviteStaff} />;
  } catch (err) {
    if (err instanceof AuthorizationError && err.statusCode === 403) {
      redirect('/access-denied');
    }
    redirect('/staff-login');
  }
}
