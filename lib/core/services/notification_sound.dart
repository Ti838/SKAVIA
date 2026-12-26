/// Notification sound categories supported across the SKAVIA ecosystem.
enum NotificationSoundType { general, urgent, message, completed }

/// Which sound a notification makes, by its stored type. The server's
/// `send-push-notification` function uses the same groups for closed apps.
NotificationSoundType notificationSoundFor(String type) {
  final value = type.toLowerCase();
  bool any(List<String> words) => words.any(value.contains);
  if (any(['chat', 'message', 'quote', 'reschedule'])) {
    return NotificationSoundType.message;
  }
  if (any(['urgent', 'dispatch', 'booking_requested', 'job_request', 'bid'])) {
    return NotificationSoundType.urgent;
  }
  if (any(['complet', 'payment', 'receipt', 'payout', 'escrow', 'refund'])) {
    return NotificationSoundType.completed;
  }
  return NotificationSoundType.general;
}
