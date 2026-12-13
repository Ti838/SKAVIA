import { redirect } from 'next/navigation';
import StaffPortalScreen from '@/features/staff/StaffPortalScreen';
import { AuthorizationError } from '@/server/auth/rbac';
import { resolveVerifiedStaffSession } from '@/server/auth/staff-session';

export default async function StaffPortalPage({
  searchParams,
}: {
  searchParams: Promise<{ tab?: string }>;
}) {
  try {
    await resolveVerifiedStaffSession();
    const params = await searchParams;
    const initialTab = params.tab === 'hr' ? 'hr' : 'workspace';
    return <StaffPortalScreen initialTab={initialTab} />;
  } catch (err) {
    if (err instanceof AuthorizationError && err.statusCode === 403) {
      redirect('/access-denied');
    }
    redirect('/staff-login');
  }
}
