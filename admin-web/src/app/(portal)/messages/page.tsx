import MessagesScreen from '@/features/messages/MessagesScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function MessagesPortalPage() {
  await requireAdminPortalAccess({
    permission: 'complaint.view',
    allowedRoles: ['Super Admin', 'Company Admin'],
  });
  return <MessagesScreen />;
}
