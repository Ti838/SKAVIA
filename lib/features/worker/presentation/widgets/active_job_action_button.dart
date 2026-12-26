import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Phase-specific progression action button or completion badge for ActiveJobScreen.
class ActiveJobActionButton extends StatelessWidget {
  final int jobPhase;
  final VoidCallback onNextPhase;

  const ActiveJobActionButton({
    super.key,
    required this.jobPhase,
    required this.onNextPhase,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    if (jobPhase == 0) {
      return SizedBox(
        width: double.infinity,
        child: AppButton(
          text: context.pick('Heading to Location', 'গ্রাহকের ঠিকানায় যাচ্ছি'),
          onPressed: onNextPhase,
        ),
      );
    }

    if (jobPhase == 1) {
      return SizedBox(
        width: double.infinity,
        child: AppButton(
          text: context.pick(
            'Arrived at Site & Start Work',
            'পৌঁছেছি, কাজ শুরু করি',
          ),
          onPressed: onNextPhase,
        ),
      );
    }

    if (jobPhase == 2) {
      return SizedBox(
        width: double.infinity,
        child: AppButton(
          text: context.pick(
            'Complete Work (Enter Job OTP)',
            'কাজ শেষ (গ্রাহকের কোড লিখুন)',
          ),
          onPressed: onNextPhase,
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.successBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Text(
          context.pick('Job Finished & Verified', 'কাজ শেষ ও যাচাই হয়েছে'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: tokens.onSuccessBg,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
