import DashboardScreen from '@/features/dashboard/DashboardScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'branch.analytics.view' });
  return <DashboardScreen />;
}
