import { LoginScreen } from '@/features/auth/LoginScreen';

export default function CompanyAdminLoginPage() {
  return (
    <LoginScreen
      forcedSurface="admin"
      portalTitle="SKAVIA Company Admin"
      portalSubtitle="Company-wide operations for authorized Customer, Worker, Branch, Finance and Support workspaces."
    />
  );
}
