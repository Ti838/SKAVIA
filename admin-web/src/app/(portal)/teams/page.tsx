import TeamsScreen from '@/features/teams/TeamsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'project.team.manage' });
  return <TeamsScreen />;
}
