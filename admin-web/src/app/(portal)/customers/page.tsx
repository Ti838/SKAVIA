import CustomersScreen from '@/features/customers/CustomersScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'customer.view' });
  return <CustomersScreen />;
}
