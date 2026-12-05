import SecurityScreen from '@/features/security/SecurityScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function SystemAdminPortalPage() {
  await requireAdminPortalAccess({
    permission: 'security.audit.view',
    primarySuperAdminOnly: true,
  });

  return <SecurityScreen />;
}
