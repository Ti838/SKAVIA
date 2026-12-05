import WorkersScreen from '@/features/workers/WorkersScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'worker.view' });
  return <WorkersScreen />;
}
