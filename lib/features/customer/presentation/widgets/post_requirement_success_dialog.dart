import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../team_project/presentation/widgets/create_project_dialog.dart';
import '../screens/candidate_matches_screen.dart';
import '../../../../core/localization/bilingual_text.dart';

class PostRequirementSuccessDialog extends StatelessWidget {
  final String? requirementId;
  final String title;
  final double budget;
  final String selectedLocation;
  final String requirementType;
  final String? categoryId;
  final List<String> requiredSkills;

  const PostRequirementSuccessDialog({
    super.key,
    this.requirementId,
    required this.title,
    required this.budget,
    required this.selectedLocation,
    required this.requirementType,
    this.categoryId,
    this.requiredSkills = const [],
  });

  static Future<void> show(
    BuildContext context, {
    String? requirementId,
    required String title,
    required double budget,
    required String selectedLocation,
    required String requirementType,
    String? categoryId,
    List<String> requiredSkills = const [],
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PostRequirementSuccessDialog(
        requirementId: requirementId,
        title: title,
        budget: budget,
        selectedLocation: selectedLocation,
        requirementType: requirementType,
        categoryId: categoryId,
        requiredSkills: requiredSkills,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;

    return AlertDialog(
      scrollable: true,
      backgroundColor: tokens.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.statusActive.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.statusActive,
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.pick('Job Posted Successfully', 'কাজটি পোস্ট হয়েছে'),
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.pick(
              'Your requirement for "$title" has been posted across the SKAVIA network.',
              '"$title" অনুরোধটি SKAVIA-তে পোস্ট হয়েছে।',
            ),
            style: TextStyle(
              fontSize: 14,
              color: colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: tokens.softBlueBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, color: tokens.brandAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.pick(
                      'Algorithmic match engine is calculating top-rated technicians in your area...',
                      'আপনার এলাকার ভালো রেটিংয়ের টেকনিশিয়ান খোঁজা হচ্ছে...',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: tokens.brandAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.end,
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            Navigator.pop(context);
          },
          child: Text(
            context.pick('Dashboard', 'ড্যাশবোর্ড'),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (requirementType == 'Complex')
          OutlinedButton.icon(
            onPressed: () {
              // This dialog's context is gone once it closes, and the project
              // form needs a live one to open the new project afterwards.
              final navigator = Navigator.of(context);
              navigator.pop();
              CreateProjectDialog.show(
                navigator.context,
                initialTitle: title,
                initialBudget: budget,
                requirementId: requirementId,
              );
            },
            icon: const Icon(Icons.folder_open_rounded, size: 17),
            label: Text(context.pick('Create Project', 'প্রজেক্ট তৈরি করুন')),
          ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primarySky,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () {
            Navigator.pop(context);
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => CandidateMatchesScreen(
                  requirementId:
                      (requirementId != null && requirementId!.isNotEmpty)
                      ? requirementId!
                      : 'req_${DateTime.now().millisecondsSinceEpoch}',
                  requirementTitle: title,
                  requirementZone: selectedLocation,
                  budget: budget,
                  isComplexProject: requirementType == 'Complex',
                  categoryId: categoryId,
                  requiredSkills: requiredSkills,
                ),
              ),
            );
          },
          child: Text(
            context.pick('View Top Matches', 'সেরা মিল দেখুন'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
