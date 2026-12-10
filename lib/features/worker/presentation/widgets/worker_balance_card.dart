import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import 'earnings_metric_tile.dart';

/// Top header card displaying net available wallet balance, pending escrow,
/// lifetime earnings, Cash-job commission due, and refund recovery due.
class WorkerBalanceCard extends StatelessWidget {
  final double availableBalance;
  final double pendingEscrow;
  final double totalEarned;
  final double commissionDue;
  final double refundRecoveryDue;

  const WorkerBalanceCard({
    super.key,
    required this.availableBalance,
    required this.pendingEscrow,
    required this.totalEarned,
    this.commissionDue = 0.0,
    this.refundRecoveryDue = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.paddingLarge,
        vertical: AppDimensions.paddingSmall,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppDimensions.radiusLarge),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        child: Column(
          children: [
            const Text(
              'Available Wallet Balance',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '৳ ${availableBalance.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (refundRecoveryDue > 0)
                  EarningsMetricTile(
                    label: 'Refund Recovery Due',
                    value: 'à§³ ${refundRecoveryDue.toStringAsFixed(0)}',
                  ),
                EarningsMetricTile(
                  label: 'Pending Escrow',
                  value: '৳ ${pendingEscrow.toStringAsFixed(0)}',
                ),
                EarningsMetricTile(
                  label: 'Total Lifetime',
                  value: '৳ ${totalEarned.toStringAsFixed(0)}',
                ),
                if (commissionDue > 0)
                  EarningsMetricTile(
                    label: 'Commission Offset Due',
                    value: '৳ ${commissionDue.toStringAsFixed(0)}',
                  ),
              ],
            ),
            if (refundRecoveryDue > 0) ...[
              const SizedBox(height: 8),
              const Text(
                'Offset only from future verified earnings; the wallet balance is not debited.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
