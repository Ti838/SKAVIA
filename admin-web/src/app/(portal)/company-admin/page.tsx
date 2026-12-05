import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function CompanyAdminPortalPage() {
  await requireAdminPortalAccess({
    permission: 'analytics.global.view',
    allowedRoles: ['Super Admin', 'Company Admin'],
  });

  return (
    <RolePortalOverview
      roleTag="COMPANY ADMIN"
      portalTitle="SKAVIA Company-Wide Operations Portal"
      portalSubtitle="Cross-branch dispatch supervision, quality compliance, financial review, and operational dispute resolution."
    />
  );
}
