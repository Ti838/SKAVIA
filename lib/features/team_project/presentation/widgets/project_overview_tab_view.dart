import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import 'team_member_tile.dart';
import 'team_progress_bar.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

class ProjectOverviewTabView extends StatelessWidget {
  final double budget;
  final double progressPercent;
  final List<Map<String, dynamic>> teamMembers;
  final VoidCallback? onAddMember;
  final VoidCallback? onFundMilestone;
  final VoidCallback? onCompleteProject;
  final VoidCallback? onReviewProject;

  const ProjectOverviewTabView({
    super.key,
    required this.budget,
    this.progressPercent = 0.60,
    required this.teamMembers,
    this.onAddMember,
    this.onFundMilestone,
    this.onCompleteProject,
    this.onReviewProject,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return SingleChildScrollView(
      key: const ValueKey('overview_tab'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TeamProgressBar(progressPercent: progressPercent, budget: budget),
          if (onFundMilestone != null && budget > 0) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onFundMilestone,
                icon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                ),
                label: Text(
                  context.pick(
                    'Fund Milestone Escrow (SSLCommerz)',
                    'মাইলস্টোনের টাকা এসক্রোতে জমা দিন (SSLCommerz)',
                  ),
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.brandAccent,
                  side: BorderSide(color: tokens.brandAccent, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ],
          if (onCompleteProject != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onCompleteProject,
                icon: const Icon(Icons.task_alt_rounded, size: 18),
                label: Text(
                  context.pick(
                    'Mark Project Complete',
                    'প্রজেক্ট শেষ হিসেবে চিহ্নিত করুন',
                  ),
                ),
              ),
            ),
          ],
          if (onReviewProject != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onReviewProject,
                icon: const Icon(Icons.star_rounded, size: 18),
                label: Text(context.pick('Rate the Team', 'টিমকে রেটিং দিন')),
              ),
            ),
          ],
          const SizedBox(height: 24),

          Row(
            children: [
              Expanded(
                child: Text(
                  context.pick(
                    'Team Members (${teamMembers.length})',
                    'টিমের সদস্য (${Formatters.toBengaliDigits(teamMembers.length)})',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Column(
            children: teamMembers.map((member) {
              return TeamMemberTile(member: member, showChatButton: false);
            }).toList(),
          ),
          const SizedBox(height: 18),

          if (onAddMember != null)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onAddMember,
                icon: const Icon(Icons.add, size: 18),
                label: Text(
                  context.pick('Add Member', 'সদস্য যোগ করুন'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.brandAccent,
                  foregroundColor: tokens.onBrandAccent,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
