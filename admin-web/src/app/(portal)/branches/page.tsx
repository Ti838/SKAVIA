import BranchesScreen from '@/features/branches/BranchesScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'branch.view' });
  return <BranchesScreen />;
}
