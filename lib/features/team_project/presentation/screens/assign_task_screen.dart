import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/datasources/project_remote_datasource.dart';
import '../../data/models/task_item_model.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen allowing project managers or team leaders to assign new deliverables.
class AssignTaskScreen extends StatefulWidget {
  final String projectId;

  const AssignTaskScreen({super.key, required this.projectId});

  @override
  State<AssignTaskScreen> createState() => _AssignTaskScreenState();
}

class _AssignTaskScreenState extends State<AssignTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _budgetController = TextEditingController();

  String _priority = 'Medium';
  String _assignedWorkerName = 'Unassigned (Project Pool)';
  String _assignedWorkerId = 'unassigned';
  bool _isSaving = false;

  final List<Map<String, String>> _availableSpecialists = [
    {'id': 'unassigned', 'name': 'Unassigned (Project Pool)'},
  ];

  @override
  void initState() {
    super.initState();
    _loadTeamMembers();
  }

  Future<void> _loadTeamMembers() async {
    final members = await ProjectRemoteDataSource().fetchProjectTeamMembers(
      widget.projectId,
    );
    if (!mounted || members.isEmpty) return;
    setState(() {
      _availableSpecialists
        ..clear()
        ..add({'id': 'unassigned', 'name': 'Unassigned (Project Pool)'});
      for (final m in members) {
        final tmId = m['teamMemberId']?.toString() ?? '';
        final name = m['name']?.toString() ?? 'Specialist';
        final role = m['role']?.toString() ?? '';
        if (tmId.isNotEmpty) {
          _availableSpecialists.add({
            'id': tmId,
            'name': role.isNotEmpty ? '$name ($role)' : name,
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _saveTask() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final created = await ProjectRemoteDataSource().createTask(
        projectId: widget.projectId,
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        assignedTeamMemberId: _assignedWorkerId == 'unassigned'
            ? null
            : _assignedWorkerId,
        deadline: DateTime.now().add(const Duration(days: 7)),
      );
      if (!mounted) return;
      final task =
          created?.copyWith(
            priority: _priority,
            assignedWorkerName: _assignedWorkerName,
            budgetWeight: double.tryParse(_budgetController.text.trim()) ?? 0.0,
          ) ??
          TaskItemModel(
            taskId: 'task_${DateTime.now().millisecondsSinceEpoch}',
            projectId: widget.projectId,
            title: _titleController.text.trim(),
            description: _descController.text.trim(),
            priority: _priority,
            status: 'To Do',
            assignedWorkerId: _assignedWorkerId,
            assignedWorkerName: _assignedWorkerName,
            budgetWeight: double.tryParse(_budgetController.text.trim()) ?? 0.0,
            deadline: DateTime.now().add(const Duration(days: 7)),
          );
      UiFeedbackHelper.showSuccess(
        context,
        pickText(
          'Task assigned to $_assignedWorkerName',
          '${localizedText(_assignedWorkerName)}: টাস্ক সংরক্ষণ হয়েছে',
        ),
      );
      Navigator.of(context).pop(task);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Could not assign task. ${userErrorText(e)}',
            'টাস্ক দেওয়া যায়নি। ${userErrorText(e)}',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(title: context.pick('Assign a task', 'টাস্ক দিন')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.pick('Task Details', 'টাস্কের বিস্তারিত'),
                style: TextStyle(
                  fontFamily: AppTypography.headingFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                style: TextStyle(color: colorScheme.onSurface),
                validator: (val) => Validators.requiredField(
                  val,
                  context.pick(
                    'Task title is required',
                    'টাস্কের শিরোনাম লিখুন',
                  ),
                ),
                decoration: InputDecoration(
                  labelText: context.pick('Task Title', 'টাস্কের শিরোনাম'),
                  hintText: context.pick(
                    'e.g. Sub-panel Conduit & Circuit Testing',
                    'যেমন: সাব-প্যানেল কন্ডুইট ও সার্কিট পরীক্ষা',
                  ),
                  filled: true,
                  fillColor: tokens.inputBg,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descController,
                maxLines: 3,
                style: TextStyle(color: colorScheme.onSurface),
                decoration: InputDecoration(
                  labelText: context.pick(
                    'Detailed Scope & Acceptance Criteria',
                    'কাজের পরিধি ও গ্রহণের শর্ত',
                  ),
                  hintText: context.pick(
                    'Mention required equipment, safety protocols, and SLA',
                    'প্রয়োজনীয় যন্ত্রপাতি, নিরাপত্তা নিয়ম ও সময়সীমা লিখুন',
                  ),
                  filled: true,
                  fillColor: tokens.inputBg,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _budgetController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: colorScheme.onSurface),
                decoration: InputDecoration(
                  labelText: context.pick(
                    'Milestone Payout (৳ BDT)',
                    'মাইলস্টোনের পাওনা (৳ টাকা)',
                  ),
                  hintText: 'e.g. 8500',
                  filled: true,
                  fillColor: tokens.inputBg,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),

              // Priority Selector
              Text(
                context.pick('Priority Level', 'গুরুত্ব'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Low', 'Medium', 'High', 'Urgent'].map((p) {
                  final isSelected = _priority == p;
                  return ChoiceChip(
                    label: Text(context.localized(p)),
                    selected: isSelected,
                    selectedColor: tokens.softBlueBg,
                    backgroundColor: tokens.subtleCardBg,
                    side: BorderSide(
                      color: isSelected ? tokens.brandAccent : tokens.border,
                    ),
                    labelStyle: TextStyle(
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? tokens.brandAccent
                          : colorScheme.onSurface,
                    ),
                    onSelected: (val) {
                      if (val) setState(() => _priority = p);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Specialist Assignee
              Text(
                context.pick(
                  'Assign to Team Specialist',
                  'টিমের বিশেষজ্ঞকে দিন',
                ),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _assignedWorkerId,
                isExpanded: true,
                dropdownColor: tokens.cardBg,
                style: TextStyle(color: colorScheme.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: tokens.inputBg,
                  border: const OutlineInputBorder(),
                ),
                items: _availableSpecialists.map((s) {
                  return DropdownMenuItem(
                    value: s['id'],
                    child: Text(
                      context.localized(s['name']!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _assignedWorkerId = val;
                      _assignedWorkerName = _availableSpecialists.firstWhere(
                        (s) => s['id'] == val,
                      )['name']!;
                    });
                  }
                },
              ),
              const SizedBox(height: 32),

              AppButton(
                text: context.pick('Assign task', 'নিশ্চিত করে টাস্ক পাঠান'),
                onPressed: _saveTask,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
