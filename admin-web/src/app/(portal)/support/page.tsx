import SupportDeskScreen from '@/features/support/SupportDeskScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function SupportPortalPage() {
  await requireAdminPortalAccess({ permission: 'complaint.view' });
  return <SupportDeskScreen />;
}
