import '../../../app/config/app_config.dart';

/// Where an active job stands, worked out from the stored booking.
///
/// 0: accepted, 1: on the way, 2: work in progress, 3: completed.
int activeJobPhase({
  required String status,
  required bool onTheWay,
  int? cachedPhase,
}) {
  switch (status.trim().toLowerCase()) {
    case 'completed':
      return 3;
    case 'in progress':
      return 2;
    case 'on the way':
      return 1;
    default:
      // Work has not started on the server, so this device may only remember
      // that the specialist set out.
      return onTheWay || (cachedPhase ?? 0) >= 1 ? 1 : 0;
  }
}

/// What the specialist keeps after the platform fee.
double workerShare(double agreedPrice) =>
    agreedPrice * (1 - AppConfig.skaviaPlatformFeePercent);
