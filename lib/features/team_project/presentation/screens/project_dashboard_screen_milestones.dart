part of 'project_dashboard_screen.dart';

/// Funding, handing in and releasing milestones.
mixin _ProjectDashboardScreenStateMilestones
    on _ProjectDashboardScreenStateBase, _ProjectDashboardScreenStateData {
  void _onFundMilestone() {
    final targetProjectId = _resolvedProjectId ?? widget.projectId;
    if (targetProjectId == null || !UuidUtil.isValidUuid(targetProjectId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Save or open an active turnkey project before funding a milestone.',
              'মাইলস্টোনে টাকা জমা দেওয়ার আগে একটি চালু প্রজেক্ট খুলুন বা সংরক্ষণ করুন।',
            ),
          ),
        ),
      );
      return;
    }

    // An unpaid milestone already has its price; the server charges that one.
    final unpaid = unpaidMilestone(_milestones);
    if (unpaid != null) {
      _onFundSpecificMilestone(unpaid);
      return;
    }

    final controller = TextEditingController(
      text: suggestedMilestoneAmount(_budget).toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          pickText(
            'Fund Milestone Escrow',
            'মাইলস্টোনের টাকা এসক্রোতে জমা দিন',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pickText(
                'Project Budget: ৳ ${_budget.toStringAsFixed(0)}',
                'প্রজেক্টের বাজেট: ৳ ${Formatters.toBengaliDigits(_budget.toStringAsFixed(0))}',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: pickText(
                  'Milestone Amount (BDT)',
                  'মাইলস্টোনের পরিমাণ (টাকা)',
                ),
                prefixText: '৳ ',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(pickText('Cancel', 'বাতিল')),
          ),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(controller.text.trim()) ?? 0.0;
              if (amt <= 0) return;
              Navigator.pop(ctx);
              String? milestoneId;
              try {
                final nextSeq = _milestones.length + 1;
                final created = await _projectRemote.createProjectMilestone(
                  projectId: targetProjectId,
                  sequenceNo: nextSeq,
                  title: 'Milestone $nextSeq',
                  grossAmount: amt,
                );
                milestoneId = created['milestone_id']?.toString();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        pickText(
                          'Could not prepare milestone record. ${userErrorText(e)}',
                          'মাইলস্টোনের রেকর্ড তৈরি করা যায়নি। ${userErrorText(e)}',
                        ),
                      ),
                    ),
                  );
                }
                return;
              }
              if (!mounted) return;
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => CheckoutEscrowScreen(
                        title: '$_title — Milestone Payment',
                        amount: amt,
                        projectId: targetProjectId,
                        milestoneId: milestoneId,
                        specialistName: 'SKAVIA Turnkey Team',
                      ),
                    ),
                  )
                  .then((_) => _fetchRealProjectData());
            },
            child: Text(pickText('Proceed to Checkout', 'পেমেন্টে যান')),
          ),
        ],
      ),
    ).then((_) => controller.dispose());
  }

  void _onFundSpecificMilestone(Map<String, dynamic> milestone) {
    final targetProjectId = _resolvedProjectId ?? widget.projectId;
    final milestoneId = milestone['milestone_id']?.toString();
    final amt = (milestone['gross_amount'] as num?)?.toDouble() ?? 0.0;
    if (targetProjectId == null ||
        !UuidUtil.isValidUuid(targetProjectId) ||
        amt <= 0) {
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => CheckoutEscrowScreen(
              title: milestone['title']?.toString() ?? '$_title — Milestone',
              amount: amt,
              projectId: targetProjectId,
              milestoneId: milestoneId,
              specialistName: 'SKAVIA Turnkey Team',
            ),
          ),
        )
        .then((_) => _fetchRealProjectData());
  }

  Future<void> _onSubmitMilestone(String milestoneId) async {
    final res = await _projectRemote.submitProjectMilestone(milestoneId);
    if (!mounted) return;
    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Milestone submitted for client approval & release!',
              'মাইলস্টোনটি গ্রাহকের অনুমোদন ও পেমেন্ট ছাড়ের জন্য জমা হয়েছে!',
            ),
          ),
        ),
      );
      await _fetchRealProjectData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedOrNull(res['error']) ??
                pickText(
                  'Could not submit milestone.',
                  'মাইলস্টোন জমা দেওয়া যায়নি।',
                ),
          ),
        ),
      );
    }
  }

  Future<void> _onApproveAndReleaseMilestone(String milestoneId) async {
    final res = await _projectRemote.approveAndReleaseMilestone(milestoneId);
    if (!mounted) return;
    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Milestone approved & 85% worker pool released!',
              'মাইলস্টোন অনুমোদিত হয়েছে এবং কর্মীদের ৮৫% অংশ ছাড় হয়েছে!',
            ),
          ),
        ),
      );
      await _fetchRealProjectData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedOrNull(res['error']) ??
                pickText(
                  'Could not release milestone payout.',
                  'মাইলস্টোনের পেমেন্ট ছাড় করা যায়নি।',
                ),
          ),
        ),
      );
    }
  }

  Future<void> _onCompleteProject() async {
    final projectId = _resolvedProjectId;
    if (projectId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          pickText(
            'Mark project complete?',
            'প্রজেক্ট শেষ হিসেবে চিহ্নিত করবেন?',
          ),
        ),
        content: Text(
          pickText(
            'This closes the project. You can then rate a team member.',
            'এতে প্রজেক্টটি বন্ধ হবে। এরপর টিমের একজন সদস্যকে রেটিং দিতে পারবেন।',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(pickText('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(pickText('Complete', 'শেষ করুন')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final res = await _projectRemote.completeProject(projectId);
    if (!mounted) return;
    if (res['success'] == true) {
      UiFeedbackHelper.showSuccess(
        context,
        pickText('Project completed.', 'প্রজেক্ট শেষ হয়েছে।'),
      );
      await _fetchRealProjectData();
    } else {
      UiFeedbackHelper.showError(
        context,
        localizedOrNull(res['error']) ??
            pickText(
              'Could not complete the project.',
              'প্রজেক্ট শেষ করা যায়নি।',
            ),
      );
    }
  }

  /// One review per project, for a member the client picks (leader first).
  Future<void> _onReviewProject() async {
    final projectId = _resolvedProjectId;
    final members = [..._teamMembers]
      ..sort(
        (a, b) =>
            (b['isLeader'] == true ? 1 : 0) - (a['isLeader'] == true ? 1 : 0),
      );
    if (projectId == null || members.isEmpty) return;
    final member = members.length == 1
        ? members.first
        : await showDialog<Map<String, dynamic>>(
            context: context,
            builder: (ctx) => SimpleDialog(
              title: Text(
                pickText('Who do you want to rate?', 'কাকে রেটিং দেবেন?'),
              ),
              children: [
                for (final m in members)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, m),
                    child: Text('${m['name']}'),
                  ),
              ],
            ),
          );
    if (member == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SubmitReviewScreen(
          workerProfileId: member['workerProfileId']?.toString() ?? '',
          workerName: member['name']?.toString() ?? 'Specialist',
          projectId: projectId,
        ),
      ),
    );
    if (mounted) await _fetchRealProjectData();
  }

  void _onAddNewMilestone() {
    final targetProjectId = _resolvedProjectId ?? widget.projectId;
    if (targetProjectId == null || !UuidUtil.isValidUuid(targetProjectId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Open a live turnkey project before adding milestones.',
              'মাইলস্টোন যোগ করার আগে একটি চালু প্রজেক্ট খুলুন।',
            ),
          ),
        ),
      );
      return;
    }
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController(
      text: (_budget > 0 ? (_budget * 0.25) : 5000).toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          pickText('Add Project Milestone', 'প্রজেক্ট মাইলস্টোন যোগ করুন'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: pickText('Milestone Title', 'মাইলস্টোনের শিরোনাম'),
                hintText: pickText(
                  'e.g. Phase 1 Wiring & Sign-off',
                  'যেমন: ধাপ ১ ওয়্যারিং ও অনুমোদন',
                ),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: pickText(
                  'Gross Amount (BDT · 85% pool / 15% fee)',
                  'মোট পরিমাণ (টাকা · ৮৫% টিমের / ১৫% ফি)',
                ),
                prefixText: '৳ ',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(pickText('Cancel', 'বাতিল')),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = titleCtrl.text.trim();
              final amt = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
              if (title.isEmpty || amt <= 0) return;
              Navigator.pop(ctx);
              try {
                await _projectRemote.createProjectMilestone(
                  projectId: targetProjectId,
                  sequenceNo: _milestones.length + 1,
                  title: title,
                  grossAmount: amt,
                );
                if (mounted) await _fetchRealProjectData();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        pickText(
                          'Milestone error. ${userErrorText(e)}',
                          'মাইলস্টোনে সমস্যা হয়েছে। ${userErrorText(e)}',
                        ),
                      ),
                    ),
                  );
                }
              }
            },
            child: Text(pickText('Create Milestone', 'মাইলস্টোন তৈরি করুন')),
          ),
        ],
      ),
    ).then((_) {
      titleCtrl.dispose();
      amountCtrl.dispose();
    });
  }
}
