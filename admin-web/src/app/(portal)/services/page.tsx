import ServicesScreen from '@/features/services/ServicesScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'service.view' });
  return <ServicesScreen />;
}
