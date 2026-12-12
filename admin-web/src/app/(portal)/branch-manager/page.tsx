import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function BranchManagerPortalPage() {
  await requireAdminPortalAccess({
    permission: 'branch.analytics.view',
    allowedRoles: ['Branch Manager'],
  });

  return (
    <RolePortalOverview
      roleTag="BRANCH MANAGER"
      roleTagBn="ব্রাঞ্চ ম্যানেজার"
      portalTitle="SKAVIA Branch Operations Portal"
      portalTitleBn="স্ক্যাভিয়া ব্রাঞ্চ অপারেশনস পোর্টাল"
      portalSubtitle="Branch-scoped worker verification, booking dispatch, project teams, and complaint handling."
      portalSubtitleBn="নিজস্ব শাখার কর্মী যাচাই, বুকিং বণ্টন, প্রকল্প দল ও অভিযোগ ব্যবস্থাপনা।"
    />
  );
}
