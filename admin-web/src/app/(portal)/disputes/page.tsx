import DisputesScreen from '@/features/disputes/DisputesScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'dispute.view' });
  return <DisputesScreen />;
}
