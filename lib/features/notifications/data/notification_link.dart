import '../../../app/router/app_routes.dart';

/// Where a notification written by the database leads, by its stored type.
class NotificationLink {
  /// Groups the many stored types into the ones the filters know.
  final String category;

  /// The screen to open, or null when it depends on whether the person is the
  /// customer or the specialist of the booking.
  final String? route;

  const NotificationLink(this.category, this.route);

  static NotificationLink forType(String type) => switch (type) {
    'booking_requested' => const NotificationLink(
      'booking',
      AppRoutes.incomingRequests,
    ),
    'booking_update' ||
    'quote_accepted' ||
    'quote_rejected' ||
    'job_completed' => const NotificationLink('booking', null),
    'payout_requested' ||
    'escrow_released' ||
    'cash_commission_logged' ||
    'refund_recovery_offset' => const NotificationLink(
      'payment',
      AppRoutes.workerEarnings,
    ),
    'refund_issued' => const NotificationLink(
      'payment',
      AppRoutes.transactionHistory,
    ),
    'organization_invitation' || 'organization_membership' =>
      const NotificationLink('organization', AppRoutes.organizationWorkspace),
    _ => NotificationLink(type, null),
  };
}
