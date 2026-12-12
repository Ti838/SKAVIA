import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function BranchManagerPortalPage() {
  await requireAdminPortalAccess({
    permission: 'branch.analytics.view',
    allowedRoles: ['Branch Manager'],
  });

  return (
    <RolePortalOverview
      roleTag="BRANCH MANAGER"
      portalTitle="SKAVIA Branch Operations Portal"
      portalSubtitle="Branch-scoped worker verification, booking dispatch, project teams, and complaint handling."
    />
  );
}
