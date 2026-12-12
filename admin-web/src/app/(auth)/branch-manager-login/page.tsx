import { LoginScreen } from '@/features/auth/LoginScreen';

export default function BranchManagerLoginPage() {
  return (
    <LoginScreen
      forcedSurface="admin"
      portalTitle="SKAVIA Branch Manager"
      portalSubtitle="Sign in for your assigned branch. Branch access and every action are checked on the server."
    />
  );
}
