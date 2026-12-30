import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../../domain/active_job_state.dart';

/// The specialist's own share of the job and where the money is.
class ActiveJobEscrowBanner extends StatelessWidget {
  final double agreedPrice;

  /// `service_requests.payment_status`, or null while it is not loaded.
  final String? paymentStatus;

  const ActiveJobEscrowBanner({
    super.key,
    required this.agreedPrice,
    this.paymentStatus,
  });

  String? _statusText(BuildContext context) => switch (paymentStatus) {
    null => null,
    'EscrowHeld' => context.pick('Held safely', 'নিরাপদে জমা আছে'),
    'CashPending' => context.pick(
      'Collect ${Formatters.formatCurrency(agreedPrice)} in cash',
      'নগদ ${Formatters.formatCurrency(agreedPrice)} নিন',
    ),
    'Released' => context.pick('Released to you', 'আপনাকে দেওয়া হয়েছে'),
    'Paid' => context.pick('Paid', 'পরিশোধ হয়েছে'),
    _ => context.pick('Not paid yet', 'এখনও পেমেন্ট হয়নি'),
  };

  @override
  Widget build(BuildContext context) {
    final status = _statusText(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.paddingLarge,
        12,
        AppDimensions.paddingLarge,
        0,
      ),
      child: BrandSurface(
        borderRadius: BorderRadius.circular(24),
        ribbonWidth: 200,
        ribbonTop: -50,
        ribbonRight: -40,
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.monetization_on_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: AppDimensions.paddingMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.pick(
                      'Your share (after 15% platform fee)',
                      'আপনার অংশ (১৫% প্ল্যাটফর্ম ফি বাদে)',
                    ),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        Formatters.formatCurrency(workerShare(agreedPrice)),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (status != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
