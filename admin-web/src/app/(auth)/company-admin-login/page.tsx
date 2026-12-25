import { LoginScreen } from '@/features/auth/LoginScreen';

export default function CompanyAdminLoginPage() {
  return (
    <LoginScreen
      forcedSurface="admin"
      portalTitle="Company Admin"
      portalTitleBn="স্ক্যাভিয়া কোম্পানি অ্যাডমিন"
      portalSubtitle="Sign in to manage company operations."
      portalSubtitleBn="অনুমোদিত গ্রাহক, কর্মী, শাখা, অর্থ ও সহায়তা কার্যক্রম পরিচালনা করুন।"
    />
  );
}
