import NotificationsScreen from '@/features/notifications/NotificationsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function NotificationsPage() {
  await requireAdminPortalAccess({ permission: 'system.settings.manage' });
  return <NotificationsScreen />;
}
