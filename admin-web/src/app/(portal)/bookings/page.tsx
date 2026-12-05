import BookingsScreen from '@/features/bookings/BookingsScreen';
import { requireAdminPortalAccess } from '@/server/auth/portal-guard';

export default async function RoutePage() {
  await requireAdminPortalAccess({ permission: 'booking.view' });
  return <BookingsScreen />;
}
