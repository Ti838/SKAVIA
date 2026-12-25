import { LoginScreen } from '@/features/auth/LoginScreen';

export default function SuperAdminLoginPage() {
  return (
    <LoginScreen
      forcedSurface="superadmin"
      portalTitle="Super Admin"
      portalTitleBn="স্ক্যাভিয়া সুপার অ্যাডমিন গভর্ন্যান্স"
      portalSubtitle="Sign in to manage SKAVIA."
      portalSubtitleBn="প্ল্যাটফর্ম পরিচালনা, নিরাপত্তা, অর্থ অনুমোদন ও রিলিজ নিয়ন্ত্রণের জন্য মালিক-নির্দিষ্ট প্রবেশাধিকার।"
    />
  );
}
