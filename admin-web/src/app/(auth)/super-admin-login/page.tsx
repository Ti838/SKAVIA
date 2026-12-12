import { LoginScreen } from '@/features/auth/LoginScreen';

export default function SuperAdminLoginPage() {
  return (
    <LoginScreen
      forcedSurface="superadmin"
      portalTitle="SKAVIA Super Admin Governance"
      portalSubtitle="Owner-only access for platform governance, security, finance approvals and release control."
    />
  );
}
