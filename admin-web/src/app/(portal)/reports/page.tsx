import ReportsScreen from '@/features/reports/ReportsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'report.view' });
  return <ReportsScreen />;
}
