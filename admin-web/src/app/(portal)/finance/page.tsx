import FinanceScreen from '@/features/finance/FinanceScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'payment.view' });
  return <FinanceScreen />;
}
