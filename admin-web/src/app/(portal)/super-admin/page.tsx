import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function SuperAdminPortalPage() {
  await requireAdminPortalAccess({
    permission: 'admin.view',
    primarySuperAdminOnly: true,
  });

  return (
    <RolePortalOverview
      roleTag="PRIMARY SUPER ADMIN"
      roleTagBn="প্রধান সুপার অ্যাডমিন"
      portalTitle="SKAVIA Super Admin Governance Portal"
      portalTitleBn="স্ক্যাভিয়া সুপার অ্যাডমিন গভর্ন্যান্স পোর্টাল"
      portalSubtitle="Platform-wide oversight across Admin IAM, Passkeys, Security Audits, APK Releases, Finance, HR, and Branch Operations."
      portalSubtitleBn="অ্যাডমিন পরিচয়, পাসকি, নিরাপত্তা অডিট, এপিকে রিলিজ, অর্থ, এইচআর ও শাখা কার্যক্রমের সার্বিক তদারকি।"
    />
  );
}
