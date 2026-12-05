import SettingsScreen from '@/features/settings/SettingsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess();
  return <SettingsScreen />;
}
