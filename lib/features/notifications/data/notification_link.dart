import '../../../app/router/app_routes.dart';

/// Where a notification written by the database leads, by its stored type.
class NotificationLink {
  /// Groups the many stored types into the ones the filters know.
  final String category;

  /// The screen to open, or null when it depends on whether the person is the
  /// customer or the specialist of the booking.
  final String? route;

  const NotificationLink(this.category, this.route);

  /// The screen a notification opens. A new proposal is stored with the job
  /// feed as its route, but the customer has to see it on their own posts.
  static String? routeFor(String type, String? storedRoute) {
    if (type == 'job_bid') return AppRoutes.myRequirements;
    final stored = storedRoute?.trim() ?? '';
    return stored.isNotEmpty ? stored : forType(type).route;
  }

  static NotificationLink forType(String type) => switch (type) {
    'job_bid' => const NotificationLink('job_bid', AppRoutes.myRequirements),
    'booking_requested' => const NotificationLink(
      'booking',
      AppRoutes.incomingRequests,
    ),
    'booking_update' ||
    'quote_accepted' ||
    'quote_rejected' ||
    'booking_quote' ||
    'job_completed' => const NotificationLink('booking', null),
    'payout_requested' ||
    'escrow_released' ||
    'cash_commission_logged' ||
    'commission_received' ||
    'payout_disbursed' ||
    'payment_received' ||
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
    'project_update' => const NotificationLink(
      'project',
      AppRoutes.projectDashboard,
    ),
    'support_ticket_update' || 'complaint_update' => const NotificationLink(
      'support',
      AppRoutes.submitComplaint,
    ),
    'verification_update' => const NotificationLink(
      'profile',
      AppRoutes.nidVerification,
    ),
    'bid_declined' => const NotificationLink('job', AppRoutes.liveJobFeed),
    _ => NotificationLink(type, null),
  };
}
