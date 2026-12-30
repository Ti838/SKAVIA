import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Interactive task item card for Project Management board
class ProjectTaskItemCard extends StatelessWidget {
  final Map<String, dynamic> task;
  final VoidCallback onToggleStatus;
  final VoidCallback? onSubmitDeliverable;
  final VoidCallback? onReviewTask;
  final ValueChanged<String>? onOpenProof;

  const ProjectTaskItemCard({
    super.key,
    required this.task,
    required this.onToggleStatus,
    this.onSubmitDeliverable,
    this.onReviewTask,
    this.onOpenProof,
  });

  @override
  Widget build(BuildContext context) {
    final title = task['title'] as String? ?? context.pick('Task', 'টাস্ক');
    final status = task['status'] as String? ?? 'Pending';
    final date = task['date'] as String? ?? 'TBD';
    final submissionNotes = task['submissionNotes']?.toString() ?? '';
    final revisionNotes = task['revisionNotes']?.toString() ?? '';
    final attachmentUrl = task['attachmentUrl']?.toString() ?? '';

    final isCompleted = status == 'Completed' || status == 'Verified';
    final isSubmitted = status == 'Submitted';
    final isInProgress = status == 'In Progress';

    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final completedMarkColor = context.isDarkMode
        ? tokens.canvasBg
        : Colors.white;

    Color statusColor;
    Color statusBg;

    if (isCompleted) {
      statusColor = tokens.success;
      statusBg = tokens.softMintBg;
    } else if (isInProgress) {
      statusColor = tokens.brandAccent;
      statusBg = tokens.softBlueBg;
    } else {
      statusColor = tokens.warning;
      statusBg = tokens.softPeachBg;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onToggleStatus,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isCompleted ? tokens.success : tokens.border,
                  width: 2,
                ),
                color: isCompleted ? tokens.success : Colors.transparent,
              ),
              child: isCompleted
                  ? Icon(Icons.check, size: 14, color: completedMarkColor)
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isCompleted
                        ? tokens.secondaryText
                        : colorScheme.onSurface,
                    decoration: isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        context.localized(status),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                    Text(
                      context.localized(date),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: tokens.mutedText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                if (revisionNotes.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    context.pick(
                      'Revision requested: $revisionNotes',
                      'সংশোধন চাওয়া হয়েছে: $revisionNotes',
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.error,
                    ),
                  ),
                ],
                if (submissionNotes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    context.pick(
                      'Deliverable: $submissionNotes',
                      'জমা দেওয়া কাজ: $submissionNotes',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: tokens.secondaryText,
                    ),
                  ),
                ],
                if (attachmentUrl.isNotEmpty && onOpenProof != null)
                  TextButton.icon(
                    onPressed: () => onOpenProof!(attachmentUrl),
                    icon: const Icon(Icons.image_outlined, size: 15),
                    label: Text(
                      context.pick('View work proof', 'কাজের প্রমাণ দেখুন'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                if (!isCompleted &&
                    (onSubmitDeliverable != null || onReviewTask != null)) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!isSubmitted && onSubmitDeliverable != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: onSubmitDeliverable,
                          icon: const Icon(Icons.upload_file_rounded, size: 15),
                          label: Text(
                            context.pick('Submit Work', 'কাজ জমা দিন'),
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      if (isSubmitted && onReviewTask != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: onReviewTask,
                          icon: const Icon(
                            Icons.rate_review_outlined,
                            size: 15,
                          ),
                          label: Text(
                            context.pick('Review / Verify', 'দেখে যাচাই করুন'),
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
