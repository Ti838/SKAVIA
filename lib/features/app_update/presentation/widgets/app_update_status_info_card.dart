import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/app_release_model.dart';
import '../../../../core/localization/bilingual_text.dart';

class AppUpdateStatusInfoCard extends StatelessWidget {
  final AppUpdateEvaluation evaluation;
  final bool isBusy;
  final VoidCallback onRetry;

  const AppUpdateStatusInfoCard({
    super.key,
    required this.evaluation,
    required this.isBusy,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isOffline =
        evaluation.status == AppUpdateAvailability.networkUnavailable;
    final isUpToDate = evaluation.status == AppUpdateAvailability.upToDate;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color:
                  (isUpToDate
                          ? AppColors.success
                          : isOffline
                          ? AppColors.warning
                          : colorScheme.primary)
                      .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isUpToDate
                  ? Icons.check_circle_outline_rounded
                  : isOffline
                  ? Icons.wifi_off_rounded
                  : Icons.info_outline_rounded,
              size: 20,
              color: isUpToDate
                  ? AppColors.success
                  : isOffline
                  ? AppColors.warning
                  : colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusSubtitle(evaluation),
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                if (isOffline && !isBusy) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      context.pick('Retry Connection', 'আবার সংযোগ করুন'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _statusSubtitle(AppUpdateEvaluation eval) {
    return switch (eval.status) {
      AppUpdateAvailability.upToDate => pickText(
        'You are running the latest verified SKAVIA Android build.',
        'আপনি SKAVIA-র সর্বশেষ যাচাইকৃত অ্যান্ড্রয়েড সংস্করণ ব্যবহার করছেন।',
      ),
      AppUpdateAvailability.noPublishedRelease => pickText(
        'No newer Android release has been published on your release channel yet.',
        'এখনও নতুন কোনো অ্যান্ড্রয়েড সংস্করণ প্রকাশ হয়নি।',
      ),
      AppUpdateAvailability.networkUnavailable =>
        localizedOrNull(eval.errorMessage) ??
            pickText(
              'Could not reach SKAVIA release servers right now. You can continue using the app normally and retry when online.',
              'এখন SKAVIA-র আপডেট সার্ভারে পৌঁছানো যাচ্ছে না। অ্যাপ স্বাভাবিকভাবে চালাতে পারেন, পরে আবার চেষ্টা করুন।',
            ),
      AppUpdateAvailability.unconfigured => pickText(
        'This development build does not define SKAVIA_WEB_ORIGIN. Pass --dart-define=SKAVIA_WEB_ORIGIN=<url> when building, or download updates directly from the official SKAVIA website.',
        'এই সংস্করণে আপডেট দেখার ঠিকানা সেট করা নেই। SKAVIA-র ওয়েবসাইট থেকে সরাসরি আপডেট ডাউনলোড করুন।',
      ),
      AppUpdateAvailability.invalidMetadata =>
        localizedOrNull(eval.errorMessage) ??
            pickText(
              'Server returned incomplete or invalid release metadata. Safety checks aborted this update prompt.',
              'সার্ভার থেকে আপডেটের সম্পূর্ণ তথ্য আসেনি। নিরাপত্তার জন্য আপডেট থামানো হয়েছে।',
            ),
      _ => '',
    };
  }
}
