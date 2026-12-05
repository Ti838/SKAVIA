import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function SuperAdminPortalPage() {
  await requireAdminPortalAccess({
    permission: 'admin.view',
    primarySuperAdminOnly: true,
  });

  return (
    <RolePortalOverview
      roleTag="PRIMARY SUPER ADMIN"
      portalTitle="SKAVIA Super Admin Governance Portal"
      portalSubtitle="Platform-wide oversight across Admin IAM, Passkeys, Security Audits, APK Releases, Finance, HR, and Branch Operations."
    />
  );
}
