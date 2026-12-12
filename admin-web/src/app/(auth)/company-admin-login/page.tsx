import { LoginScreen } from '@/features/auth/LoginScreen';

export default function CompanyAdminLoginPage() {
  return (
    <LoginScreen
      forcedSurface="admin"
      portalTitle="SKAVIA Company Admin"
      portalTitleBn="স্ক্যাভিয়া কোম্পানি অ্যাডমিন"
      portalSubtitle="Company-wide operations for authorized Customer, Worker, Branch, Finance and Support workspaces."
      portalSubtitleBn="অনুমোদিত গ্রাহক, কর্মী, শাখা, অর্থ ও সহায়তা কার্যক্রম পরিচালনা করুন।"
    />
  );
}
