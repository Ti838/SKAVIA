import ReleasesScreen from '@/features/releases/ReleasesScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'release.view', primarySuperAdminOnly: true });
  return <ReleasesScreen />;
}
