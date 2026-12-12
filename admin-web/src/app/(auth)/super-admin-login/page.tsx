import { LoginScreen } from '@/features/auth/LoginScreen';

export default function SuperAdminLoginPage() {
  return (
    <LoginScreen
      forcedSurface="superadmin"
      portalTitle="SKAVIA Super Admin Governance"
      portalTitleBn="স্ক্যাভিয়া সুপার অ্যাডমিন গভর্ন্যান্স"
      portalSubtitle="Owner-only access for platform governance, security, finance approvals and release control."
      portalSubtitleBn="প্ল্যাটফর্ম পরিচালনা, নিরাপত্তা, অর্থ অনুমোদন ও রিলিজ নিয়ন্ত্রণের জন্য মালিক-নির্দিষ্ট প্রবেশাধিকার।"
    />
  );
}
