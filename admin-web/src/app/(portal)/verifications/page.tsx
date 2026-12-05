import VerificationsScreen from '@/features/verifications/VerificationsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'worker.verify' });
  return <VerificationsScreen />;
}
