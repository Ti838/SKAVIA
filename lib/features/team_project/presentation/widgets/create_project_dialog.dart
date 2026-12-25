import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../customer/data/datasources/customer_remote_datasource.dart';
import '../../../../core/utils/user_error_text.dart';

/// Modal dialog allowing Business / Organization / Complex Project clients
/// to instantiate a turnkey `projects` record directly in PostgreSQL.
class CreateProjectDialog {
  static Future<String?> show(
    BuildContext context, {
    String? initialTitle,
    double? initialBudget,
    String? requirementId,
    String? initialDescription,
  }) async {
    final titleCtrl = TextEditingController(text: initialTitle ?? '');
    final budgetCtrl = TextEditingController(
      text: initialBudget != null && initialBudget > 0
          ? initialBudget.toStringAsFixed(0)
          : '',
    );
    final descCtrl = TextEditingController(text: initialDescription ?? '');
    final formKey = GlobalKey<FormState>();
    DateTime? deadline = DateTime.now().add(const Duration(days: 30));
    bool isSaving = false;

    final createdProjectId = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          scrollable: true,
          title: const Text('Start Turnkey Project'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Project Title',
                    hintText: 'e.g. Office Electrical & Network Overhaul',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().length < 4)
                      ? 'Enter a descriptive title (min 4 chars)'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Estimated Budget (৳ BDT)',
                    hintText: 'e.g. 50000',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final parsed = double.tryParse((v ?? '').trim());
                    if (parsed == null || parsed <= 0) {
                      return 'Enter positive budget';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Scope & Milestones Summary',
                    hintText: 'Site details, deliverables, and compliance notes',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                deadline ??
                                DateTime.now().add(const Duration(days: 30)),
                            firstDate: DateTime.now(),
                            lastDate:
                                DateTime.now().add(const Duration(days: 730)),
                          );
                          if (picked != null) {
                            setState(() => deadline = picked);
                          }
                        },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    deadline == null
                        ? 'Select Target Deadline'
                        : 'Target Deadline: ${deadline!.toIso8601String().split('T').first}',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      String? uid;
                      try {
                        uid = FirebaseAuth.instance.currentUser?.uid;
                      } catch (_) {}
                      if (uid == null || uid.isEmpty) {
                        UiFeedbackHelper.showError(
                          context,
                          'Please sign in to create a project.',
                        );
                        return;
                      }
                      setState(() => isSaving = true);
                      try {
                        final id = await CustomerRemoteDataSource()
                            .createProject(
                              clientId: uid,
                              title: titleCtrl.text.trim(),
                              totalBudget: double.parse(budgetCtrl.text.trim()),
                              description: descCtrl.text.trim(),
                              deadline: deadline,
                              requirementId: requirementId,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, id);
                      } catch (e) {
                        setState(() => isSaving = false);
                        if (context.mounted) {
                          UiFeedbackHelper.showError(
                            context,
                            'Failed creating project. ${userErrorText(e)}',
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create Project'),
            ),
          ],
        ),
      ),
    );

    titleCtrl.dispose();
    budgetCtrl.dispose();
    descCtrl.dispose();

    if (createdProjectId != null && context.mounted) {
      Navigator.pushNamed(
        context,
        AppRoutes.projectDashboard,
        arguments: {
          'projectId': createdProjectId,
          'projectTitle': initialTitle ?? 'Turnkey Project',
        },
      );
    }
    return createdProjectId;
  }
}
