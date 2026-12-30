import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../customer/data/datasources/customer_remote_datasource.dart';
import '../../../organization/data/datasources/organization_remote_datasource.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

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
          title: Text(
            pickText('Start Turnkey Project', 'নতুন প্রজেক্ট শুরু করুন'),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: pickText('Project Title', 'প্রজেক্টের শিরোনাম'),
                    hintText: pickText(
                      'e.g. Office Electrical & Network Overhaul',
                      'যেমন: অফিসের বৈদ্যুতিক ও নেটওয়ার্ক কাজ',
                    ),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().length < 4)
                      ? pickText(
                          'Enter a descriptive title (min 4 chars)',
                          'অন্তত ৪ অক্ষরের শিরোনাম লিখুন',
                        )
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: pickText(
                      'Estimated Budget (৳ BDT)',
                      'আনুমানিক বাজেট (৳ টাকা)',
                    ),
                    hintText: 'e.g. 50000',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final parsed = double.tryParse((v ?? '').trim());
                    if (parsed == null || parsed <= 0) {
                      return pickText(
                        'Enter positive budget',
                        'শূন্যের বেশি বাজেট লিখুন',
                      );
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: pickText(
                      'Scope & Milestones Summary',
                      'কাজের পরিধি ও মাইলস্টোনের সারাংশ',
                    ),
                    hintText: pickText(
                      'Site details, deliverables, and compliance notes',
                      'কাজের জায়গার তথ্য, কী কী দিতে হবে ও নিয়মকানুন',
                    ),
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
                            lastDate: DateTime.now().add(
                              const Duration(days: 730),
                            ),
                          );
                          if (picked != null) {
                            setState(() => deadline = picked);
                          }
                        },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    deadline == null
                        ? pickText(
                            'Select Target Deadline',
                            'শেষ করার তারিখ বেছে নিন',
                          )
                        : pickText(
                            'Target Deadline: ${deadline!.toIso8601String().split('T').first}',
                            'শেষ করার তারিখ: ${deadline!.toIso8601String().split('T').first}',
                          ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx, null),
              child: Text(pickText('Cancel', 'বাতিল')),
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
                          pickText(
                            'Please sign in to create a project.',
                            'প্রজেক্ট তৈরি করতে সাইন ইন করুন।',
                          ),
                        );
                        return;
                      }
                      setState(() => isSaving = true);
                      try {
                        final organizationId =
                            await OrganizationRemoteDataSource()
                                .fetchProjectOrganizationId(uid);
                        final id = await CustomerRemoteDataSource()
                            .createProject(
                              organizationId: organizationId,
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
                            pickText(
                              'Failed creating project. ${userErrorText(e)}',
                              'প্রজেক্ট তৈরি করা যায়নি। ${userErrorText(e)}',
                            ),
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
                  : Text(pickText('Create Project', 'প্রজেক্ট তৈরি করুন')),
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
