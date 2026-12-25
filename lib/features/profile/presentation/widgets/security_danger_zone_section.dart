import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Danger Zone section for Account Deactivation and Erasure Requests.
class SecurityDangerZoneSection extends StatelessWidget {
  final VoidCallback onDeactivate;
  final VoidCallback onDelete;

  const SecurityDangerZoneSection({
    super.key,
    required this.onDeactivate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 36),
        Text(
          context.pick('Danger Zone', 'সতর্কতার অংশ'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.errorRed.withValues(alpha: 0.95),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.pick(
            'Deactivation disables account access. A deletion request also disables access, but the current flow does not confirm personal data erasure or provide a grace-period cancellation option.',
            'অ্যাকাউন্ট বন্ধ করলে আর প্রবেশ করা যায় না। মুছে ফেলার অনুরোধেও প্রবেশ বন্ধ হয়, তবে এখনকার ব্যবস্থায় ব্যক্তিগত তথ্য মুছে গেছে কি না তা নিশ্চিত করা হয় না এবং অনুরোধ বাতিলের বাড়তি সময়ও নেই।',
          ),
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onDeactivate,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.warning),
              foregroundColor: AppColors.warning,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.pause_circle_outline_rounded,
                  color: AppColors.warning,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.pick(
                      'Deactivate Account Temporarily',
                      'সাময়িকভাবে অ্যাকাউন্ট বন্ধ করুন',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorRed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onDelete,
            child: Text(
              context.pick(
                'Request Account Deletion',
                'অ্যাকাউন্ট মুছে ফেলার অনুরোধ করুন',
              ),
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
