import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Progress Lifecycle Stepper for the Active Job Screen
class ActiveJobLifecycleStepper extends StatelessWidget {
  final int currentPhase;

  const ActiveJobLifecycleStepper({super.key, required this.currentPhase});

  Widget _buildPhaseTile(
    BuildContext context, {
    required int phaseIndex,
    required String title,
    required String subtitle,
    required IconData icon,
    bool isLast = false,
  }) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isDone = currentPhase >= phaseIndex;
    final isCurrent = currentPhase == phaseIndex;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDone ? tokens.brandAccent : tokens.subtleCardBg,
                border: Border.all(
                  color: isDone ? tokens.brandAccent : tokens.border,
                  width: isCurrent ? 2 : 1,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isDone ? tokens.onBrandAccent : tokens.mutedText,
                size: 18,
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 44,
                color: isDone ? tokens.brandAccent : tokens.border,
              ),
          ],
        ),
        const SizedBox(width: AppDimensions.paddingMedium),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDone ? colorScheme.onSurface : tokens.mutedText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    color: isDone ? tokens.secondaryText : tokens.mutedText,
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick('Dispatch Status', 'কাজের অবস্থা'),
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppDimensions.paddingMedium),
        _buildPhaseTile(
          context,
          phaseIndex: 0,
          title: context.pick('Job Accepted', 'কাজ গ্রহণ করা হয়েছে'),
          subtitle: context.pick(
            'Preparing tools & materials',
            'যন্ত্রপাতি ও মালামাল প্রস্তুত হচ্ছে',
          ),
          icon: Icons.check_circle_outline_rounded,
        ),
        _buildPhaseTile(
          context,
          phaseIndex: 1,
          title: context.pick(
            'Heading to Location',
            'গ্রাহকের ঠিকানায় যাচ্ছি',
          ),
          subtitle: context.pick(
            'En route to customer site',
            'গ্রাহকের ঠিকানায় যাচ্ছেন',
          ),
          icon: Icons.two_wheeler_rounded,
        ),
        _buildPhaseTile(
          context,
          phaseIndex: 2,
          title: context.pick('Work In Progress', 'কাজ চলছে'),
          subtitle: context.pick(
            'Executing service tasks on site',
            'গ্রাহকের জায়গায় কাজ হচ্ছে',
          ),
          icon: Icons.build_rounded,
        ),
        _buildPhaseTile(
          context,
          phaseIndex: 3,
          title: context.pick(
            'Completed & OTP Verified',
            'কাজ শেষ ও কোড যাচাই হয়েছে',
          ),
          subtitle: context.pick(
            'Escrow payment released to your account',
            'এসক্রোর টাকা আপনার অ্যাকাউন্টে ছাড় হয়েছে',
          ),
          icon: Icons.task_alt_rounded,
          isLast: true,
        ),
      ],
    );
  }
}
