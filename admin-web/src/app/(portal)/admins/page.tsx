import AdminsScreen from '@/features/admins/AdminsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({
    permission: 'admin.view',
    allowedRoles: ['Super Admin', 'Company Admin'],
  });
  return <AdminsScreen />;
}
