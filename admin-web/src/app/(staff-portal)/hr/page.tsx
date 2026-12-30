import { redirect } from 'next/navigation';
import HrPortalScreen from '@/features/hr/HrPortalScreen';
import { AuthorizationError } from '@/server/auth/rbac';
import { resolveHrActor } from '@/server/auth/staff-session';
import { resolveVerifiedAdminSession } from '@/server/auth/session';
import { getAdminRepository } from '@/server/db/store-factory';
import { SessionProvider } from '@/components/shell/SessionProvider';
import { AdminShell } from '@/components/shell/AdminShell';

export const dynamic = 'force-dynamic';

export default async function HrPortalPage() {
  // redirect() works by throwing, so it must stay outside the try block.
  let actor;
  let session = null;
  try {
    actor = await resolveHrActor(false);
    if (actor.portalRole !== 'staff') {
      session = await resolveVerifiedAdminSession(getAdminRepository());
    }
  } catch (err) {
    if (err instanceof AuthorizationError && err.statusCode === 403) {
      redirect('/access-denied');
    }
    redirect('/staff-login');
  }
  if (!session) redirect('/staff?tab=hr');

  return (
    <SessionProvider initialSession={session}>
      <AdminShell>
        <HrPortalScreen
          actorLabel={actor.roleLabel}
          canInviteStaff={actor.canInviteStaff}
          canManageDepartments={actor.canManageDepartments}
          canManageRecruitment={actor.canManageRecruitment}
          canManageLeave={actor.canManageLeave}
          canOffboardStaff={actor.canOffboardStaff}
          canManageStaffPermissions={actor.canManageStaffPermissions}
          staffPermissionKeys={actor.staffPermissionKeys}
          branchManager={actor.portalRole === 'branch_manager'}
          assignedBranchId={actor.scopeBranchIds?.[0] ?? null}
          embedded
        />
      </AdminShell>
    </SessionProvider>
  );
}
