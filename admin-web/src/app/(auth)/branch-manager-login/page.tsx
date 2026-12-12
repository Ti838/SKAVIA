import { LoginScreen } from '@/features/auth/LoginScreen';

export default function BranchManagerLoginPage() {
  return (
    <LoginScreen
      forcedSurface="admin"
      portalTitle="SKAVIA Branch Manager"
      portalTitleBn="স্ক্যাভিয়া ব্রাঞ্চ ম্যানেজার"
      portalSubtitle="Sign in for your assigned branch. Branch access and every action are checked on the server."
      portalSubtitleBn="আপনার নির্ধারিত শাখার জন্য প্রবেশ করুন। শাখা প্রবেশাধিকার ও প্রতিটি কাজ সার্ভারে যাচাই হয়।"
    />
  );
}
