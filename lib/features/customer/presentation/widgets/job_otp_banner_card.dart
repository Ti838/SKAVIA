import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';

/// Shows the customer's 4-digit completion code. Sharing it releases payment.
class JobOtpBannerCard extends StatelessWidget {
  final String jobOtp;

  const JobOtpBannerCard({super.key, required this.jobOtp});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isBn = context.isBengali;
    final hasCode = RegExp(r'^\d{4}$').hasMatch(jobOtp.trim());

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.paddingLarge,
        AppDimensions.paddingSmall,
        AppDimensions.paddingLarge,
        0,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppDimensions.paddingMedium),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: AppDimensions.roundedControl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isBn ? 'কাজ শেষের কোড' : 'Completion code',
              style: textTheme.titleSmall?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            if (hasCode)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  jobOtp,
                  style: textTheme.displayMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    letterSpacing: 6,
                  ),
                ),
              )
            else
              Text(
                isBn
                    ? 'কোডটি এখনও পাওয়া যায়নি।'
                    : 'Your code is not available yet.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
