import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function CompanyAdminPortalPage() {
  await requireAdminPortalAccess({
    permission: 'analytics.global.view',
    allowedRoles: ['Super Admin', 'Company Admin'],
  });

  return (
    <RolePortalOverview
      roleTag="COMPANY ADMIN"
      roleTagBn="কোম্পানি অ্যাডমিন"
      portalTitle="SKAVIA Company-Wide Operations Portal"
      portalTitleBn="স্ক্যাভিয়া কোম্পানি-ব্যাপী অপারেশনস পোর্টাল"
      portalSubtitle="Cross-branch dispatch supervision, quality compliance, financial review, and operational dispute resolution."
      portalSubtitleBn="শাখাসমূহে কাজ বণ্টন, মান নিয়ন্ত্রণ, আর্থিক পর্যালোচনা ও কার্যক্রম-সংক্রান্ত বিরোধ নিষ্পত্তি।"
    />
  );
}
