import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/motion/sakuga_rating.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Interactive 5-star rating selector with Sakuga spring pop-in & glints.
class ReviewRatingSelector extends StatelessWidget {
  final int rating;
  final ValueChanged<int> onRatingChanged;

  const ReviewRatingSelector({
    super.key,
    required this.rating,
    required this.onRatingChanged,
  });

  String _getRatingLabel(int r) {
    switch (r) {
      case 5:
        return pickText('Outstanding & Flawless', 'অসাধারণ');
      case 4:
        return pickText('Very Good & Professional', 'খুব ভালো ও পেশাদার');
      case 3:
        return pickText('Satisfactory Work', 'সন্তোষজনক কাজ');
      case 2:
        return pickText('Needs Improvement', 'আরও ভালো হওয়া দরকার');
      case 1:
        return pickText('Unsatisfactory Experience', 'অসন্তোষজনক অভিজ্ঞতা');
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Column(
      children: [
        Text(
          context.pick(
            'How was your service experience?',
            'সার্ভিস কেমন লেগেছে?',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        SakugaRating(
          rating: rating,
          starSize: 40,
          activeColor: AppColors.warningAmber,
          inactiveColor: tokens.mutedText,
          onChanged: onRatingChanged,
        ),
        const SizedBox(height: 8),
        Text(
          _getRatingLabel(rating),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: tokens.brandAccent,
          ),
        ),
      ],
    );
  }
}
