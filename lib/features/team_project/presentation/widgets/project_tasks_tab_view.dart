import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import 'project_task_item_card.dart';

class ProjectTasksTabView extends StatelessWidget {
  final List<Map<String, dynamic>> tasks;
  final List<Map<String, dynamic>> milestones;
  final int selectedTaskFilter;
  final ValueChanged<int> onFilterChanged;
  final ValueChanged<int> onToggleTaskStatus;
  final VoidCallback onAddTask;
  final ValueChanged<Map<String, dynamic>>? onFundMilestoneItem;
  final ValueChanged<String>? onSubmitMilestone;
  final ValueChanged<String>? onApproveMilestone;
  final VoidCallback? onAddMilestone;
  final ValueChanged<Map<String, dynamic>>? onSubmitTaskDeliverable;
  final ValueChanged<Map<String, dynamic>>? onReviewTask;

  const ProjectTasksTabView({
    super.key,
    required this.tasks,
    this.milestones = const [],
    required this.selectedTaskFilter,
    required this.onFilterChanged,
    required this.onToggleTaskStatus,
    required this.onAddTask,
    this.onFundMilestoneItem,
    this.onSubmitMilestone,
    this.onApproveMilestone,
    this.onAddMilestone,
    this.onSubmitTaskDeliverable,
    this.onReviewTask,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isMilestonesTab = selectedTaskFilter == 2;

    final indexedTasks = tasks.asMap().entries.where((entry) {
      final t = entry.value;
      if (selectedTaskFilter == 1) {
        return t['hasAttachment'] == true ||
            (t['attachmentName']?.toString().isNotEmpty ?? false);
      }
      if (isMilestonesTab) {
        return t['status'] == 'Completed' || t['isMilestone'] == true;
      }
      return true;
    }).toList();

    return Column(
      key: const ValueKey('tasks_tab'),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              _buildTaskSubTab(context, 0, 'Tasks (${tasks.length})'),
              const SizedBox(width: 10),
              _buildTaskSubTab(context, 1, 'Files'),
              const SizedBox(width: 10),
              _buildTaskSubTab(
                context,
                2,
                milestones.isNotEmpty
                    ? 'Milestones (${milestones.length})'
                    : 'Milestones',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: isMilestonesTab && milestones.isNotEmpty
              ? ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  itemCount: milestones.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) =>
                      _buildMilestoneCard(context, milestones[idx]),
                )
              : indexedTasks.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          selectedTaskFilter == 1
                              ? Icons.folder_open_rounded
                              : (isMilestonesTab
                                    ? Icons.flag_outlined
                                    : Icons.assignment_outlined),
                          size: 46,
                          color: tokens.mutedText,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          selectedTaskFilter == 1
                              ? 'No deliverable files attached yet'
                              : (isMilestonesTab
                                    ? 'No project milestones defined yet'
                                    : 'No project tasks yet'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          selectedTaskFilter == 1
                              ? 'Upload files on task submissions to track deliverables here.'
                              : (isMilestonesTab
                                    ? 'Add stage milestones with 85% team pool / 15% fee escrow release.'
                                    : 'Add tasks to start planning and coordinating deliverables.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  itemCount: indexedTasks.length,
                  itemBuilder: (context, idx) {
                    final entry = indexedTasks[idx];
                    return ProjectTaskItemCard(
                      task: entry.value,
                      onToggleStatus: () => onToggleTaskStatus(entry.key),
                      onSubmitDeliverable: onSubmitTaskDeliverable != null
                          ? () => onSubmitTaskDeliverable!(entry.value)
                          : null,
                      onReviewTask: onReviewTask != null
                          ? () => onReviewTask!(entry.value)
                          : null,
                    );
                  },
                ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (isMilestonesTab && onAddMilestone != null)
                  ? onAddMilestone
                  : onAddTask,
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                (isMilestonesTab && onAddMilestone != null)
                    ? 'Add Milestone'
                    : 'Add Task',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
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
        ),
      ],
    );
  }

  Widget _buildMilestoneCard(BuildContext context, Map<String, dynamic> m) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final milestoneId = m['milestone_id']?.toString() ?? '';
    final seq = (m['sequence_no'] as num?)?.toInt() ?? 1;
    final title = m['title']?.toString() ?? 'Project Milestone';
    final status = m['status']?.toString() ?? 'Pending';
    final gross =
        ((m['amount_bdt'] ?? m['gross_amount']) as num?)?.toDouble() ?? 0.0;
    final commission =
        ((m['skavia_fee_bdt'] ?? m['skavia_commission']) as num?)?.toDouble() ??
        (gross * 0.15);
    final pool =
        ((m['worker_pool_bdt'] ?? m['worker_pool_amount']) as num?)
            ?.toDouble() ??
        (gross - commission);

    final canFund = status == 'Pending' || status == 'AwaitingPayment';
    final canSubmitWork = status == 'EscrowHeld';
    final canApproveRelease =
        status == 'EscrowHeld' ||
        status == 'Submitted' ||
        status == 'ClientApproved';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'M$seq · $title',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SkaviaBadge(
                label: status,
                tone: status == 'Released'
                    ? SkaviaBadgeTone.success
                    : (canApproveRelease
                          ? SkaviaBadgeTone.primary
                          : SkaviaBadgeTone.neutral),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Gross: ৳${gross.toStringAsFixed(0)} · 85% Pool: ৳${pool.toStringAsFixed(0)} · 15% Fee: ৳${commission.toStringAsFixed(0)}',
            style: TextStyle(fontSize: 11.5, color: tokens.secondaryText),
          ),
          if (canFund || canApproveRelease) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (canFund && onFundMilestoneItem != null)
                  OutlinedButton.icon(
                    onPressed: () => onFundMilestoneItem!(m),
                    icon: const Icon(Icons.lock_outline_rounded, size: 16),
                    label: const Text('Fund Escrow'),
                  ),
                if (canSubmitWork &&
                    onSubmitMilestone != null &&
                    milestoneId.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => onSubmitMilestone!(milestoneId),
                    icon: const Icon(Icons.upload_file_rounded, size: 16),
                    label: const Text('Submit Milestone'),
                  ),
                if (canApproveRelease &&
                    onApproveMilestone != null &&
                    milestoneId.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: () => onApproveMilestone!(milestoneId),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tokens.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.task_alt_rounded, size: 16),
                    label: const Text('Approve & Release'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskSubTab(BuildContext context, int index, String title) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isSelected = selectedTaskFilter == index;

    return GestureDetector(
      onTap: () => onFilterChanged(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? tokens.softBlueBg : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? tokens.brandAccent : tokens.border,
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected
                ? tokens.brandAccent
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
