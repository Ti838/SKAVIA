import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../data/models/specialist_search_result.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Card displaying a ranked specialist from filtered catalog search (`FR-D01`–`FR-D05`).
class CatalogSpecialistCard extends StatelessWidget {
  final SpecialistSearchResult specialist;
  final VoidCallback onTap;

  const CatalogSpecialistCard({
    super.key,
    required this.specialist,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.space12),
      child: Material(
        color: tokens.cardBg,
        borderRadius: AppDimensions.roundedMedium,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppDimensions.roundedMedium,
          child: Container(
            padding: const EdgeInsets.all(AppDimensions.paddingMedium),
            decoration: BoxDecoration(
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatar(
                      imageUrl: specialist.avatarUrl,
                      name: specialist.fullName,
                      radius: 24,
                      isVerified: specialist.isVerified,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            specialist.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            specialist.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: tokens.secondaryText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            specialist.expectedRate > 0
                                ? context.pick(
                                    '৳${specialist.expectedRate.toStringAsFixed(0)}/hr',
                                    '৳${Formatters.toBengaliDigits(specialist.expectedRate.toStringAsFixed(0))}/ঘণ্টা',
                                  )
                                : context.pick('Quote', 'দাম জেনে নিন'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (specialist.isVerified)
                      SkaviaBadge(
                        label: context.pick('KYC Verified', 'পরিচয় যাচাইকৃত'),
                        tone: SkaviaBadgeTone.verified,
                      ),
                    SkaviaBadge(
                      label: specialist.isAvailable
                          ? context.pick('Available', 'এখন আছেন')
                          : context.pick('Busy', 'ব্যস্ত'),
                      tone: specialist.isAvailable
                          ? SkaviaBadgeTone.success
                          : SkaviaBadgeTone.neutral,
                    ),
                    if (specialist.acceptsUrgentJobs)
                      SkaviaBadge(
                        label: context.pick(
                          'Takes urgent jobs',
                          'জরুরি কাজ নেন',
                        ),
                        tone: SkaviaBadgeTone.primary,
                      ),
                    if (specialist.totalReviews > 0)
                      SkaviaBadge(
                        label:
                            '★ ${specialist.ratingAverage.toStringAsFixed(1)} (${specialist.totalReviews})',
                        tone: SkaviaBadgeTone.primary,
                      ),
                    if (specialist.branchCode != null)
                      SkaviaBadge(
                        label: specialist.branchCode!,
                        tone: SkaviaBadgeTone.violet,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  specialist.workingArea,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.mutedText,
                  ),
                ),
                if (specialist.skills.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: specialist.skills.take(4).map((skill) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.subtleCardBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: tokens.subtleBorder),
                        ),
                        child: Text(
                          skill,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
