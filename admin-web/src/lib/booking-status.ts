/** Finished bookings. The admin portal may not reassign or reschedule these. */
export function isClosedBooking(status: string): boolean {
  return ['Completed', 'Cancelled', 'Canceled', 'Rejected'].includes(status);
}
