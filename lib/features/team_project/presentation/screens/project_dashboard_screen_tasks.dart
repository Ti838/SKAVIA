part of 'project_dashboard_screen.dart';

/// Adding members and tasks, handing work in and reviewing it.
mixin _ProjectDashboardScreenStateTasks
    on _ProjectDashboardScreenStateBase, _ProjectDashboardScreenStateData {
  Future<void> _onAddNewTask() async {
    final projectId = _resolvedProjectId ?? widget.projectId;
    if (projectId == null ||
        !UuidUtil.isValidUuid(projectId) ||
        tryGetSupabaseClient() == null) {
      UiFeedbackHelper.showInfo(
        context,
        pickText(
          'Create or open a project before adding tasks.',
          'টাস্ক যোগ করার আগে একটি প্রজেক্ট তৈরি করুন বা খুলুন।',
        ),
      );
      return;
    }
    ProjectActionDialogs.showAddTaskDialog(
      context,
      onTaskAdded: (text) async {
        final newId = UuidUtil.generateV4();
        final newItem = <String, dynamic>{
          'id': newId,
          'title': text,
          'status': 'Pending',
          'date': 'Today',
        };
        setState(() {
          _tasks.add(newItem);
        });
        _saveLocalState();

        final client = tryGetSupabaseClient();
        final targetProjectId = _resolvedProjectId ?? widget.projectId;
        if (client != null &&
            targetProjectId != null &&
            UuidUtil.isValidUuid(targetProjectId)) {
          try {
            await client.from('tasks').insert({
              'task_id': newId,
              'project_id': targetProjectId,
              'title': text,
              'status': 'Assigned',
            });
          } catch (e) {
            if (mounted) {
              setState(() {
                _tasks.removeWhere((t) => t['id'] == newId);
              });
              _saveLocalState();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    pickText(
                      'Could not save task. ${userErrorText(e)}',
                      'টাস্ক সংরক্ষণ করা যায়নি। ${userErrorText(e)}',
                    ),
                  ),
                ),
              );
            }
          }
        }
      },
    );
  }

  void _onAddNewMember() {
    final targetProjectId = _resolvedProjectId ?? widget.projectId ?? '';
    if (!UuidUtil.isValidUuid(targetProjectId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Create or open a project before assigning verified specialists.',
              'যাচাইকৃত বিশেষজ্ঞ যোগ করার আগে একটি প্রজেক্ট তৈরি করুন বা খুলুন।',
            ),
          ),
        ),
      );
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => TeamRosterScreen(
              projectId: targetProjectId,
              projectTitle: _title,
            ),
          ),
        )
        .then((_) => _fetchRealProjectData());
  }

  Future<void> _openProof(String reference) async {
    final url = await RemoteStorageDataSource.resolveDisplayUrl(reference);
    final uri = url == null ? null : Uri.tryParse(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!opened && mounted) {
      UiFeedbackHelper.showError(
        context,
        pickText('Could not open the work proof.', 'কাজের প্রমাণ খোলা যায়নি।'),
      );
    }
  }

  Future<void> _toggleTaskStatus(int index) async {
    if (index < 0 || index >= _tasks.length) return;
    if (!_permissions.canManageTasks) {
      UiFeedbackHelper.showInfo(
        context,
        pickText(
          'Only the project owner or Team Leader can change task status.',
          'শুধু প্রজেক্টের মালিক বা টিম লিডার টাস্কের অবস্থা বদলাতে পারেন।',
        ),
      );
      return;
    }
    final task = _tasks[index];
    final currentStatus = task['status'] as String? ?? 'Pending';
    final nextStatus = currentStatus == 'Completed'
        ? 'In Progress'
        : (currentStatus == 'In Progress' ? 'Completed' : 'In Progress');

    setState(() {
      _tasks[index]['status'] = nextStatus;
    });
    _saveLocalState();

    final taskId = task['id']?.toString();
    if (tryGetSupabaseClient() != null && UuidUtil.isValidUuid(taskId)) {
      try {
        await _projectRemote.updateTaskStatus(taskId!, nextStatus);
      } catch (e) {
        if (mounted) {
          setState(() {
            _tasks[index]['status'] = currentStatus;
          });
          _saveLocalState();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                pickText(
                  'Could not update task status. ${userErrorText(e)}',
                  'টাস্কের অবস্থা আপডেট করা যায়নি। ${userErrorText(e)}',
                ),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _onSubmitTaskDeliverable(Map<String, dynamic> task) async {
    final taskId = task['id']?.toString() ?? '';
    final notesCtrl = TextEditingController();
    dynamic pickedFile;
    bool submitting = false;
    String? uploadError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pickText(
                  'Submit Work • ${task['title']}',
                  'কাজ জমা দিন • ${task['title']}',
                ),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: pickText(
                    'Work Summary / Deliverable Notes',
                    'কাজের সারাংশ / নোট',
                  ),
                  hintText: pickText(
                    'Describe completed work and test verification...',
                    'কী কাজ শেষ হয়েছে ও কীভাবে পরীক্ষা করেছেন তা লিখুন...',
                  ),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: submitting
                    ? null
                    : () async {
                        final f = await MediaPickerService.pickImage();
                        if (f != null) setSheetState(() => pickedFile = f);
                      },
                icon: Icon(
                  pickedFile != null
                      ? Icons.check_circle_rounded
                      : Icons.attach_file_rounded,
                ),
                label: Text(
                  pickedFile != null
                      ? pickText(
                          'Proof Photo Attached',
                          'প্রমাণের ছবি যুক্ত হয়েছে',
                        )
                      : pickText(
                          'Attach Work Proof Photo (Optional)',
                          'কাজের প্রমাণের ছবি যোগ করুন (ঐচ্ছিক)',
                        ),
                ),
              ),
              if (uploadError != null) ...[
                const SizedBox(height: 8),
                Text(
                  uploadError!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final notes = notesCtrl.text.trim();
                        if (notes.isEmpty) return;
                        setSheetState(() {
                          submitting = true;
                          uploadError = null;
                        });
                        String? attachmentUrl;
                        if (pickedFile != null) {
                          // Under the project id, so the client can read it.
                          final deliverablePrefix =
                              UuidUtil.isValidUuid(_resolvedProjectId)
                              ? '$_resolvedProjectId/deliverables'
                              : 'deliverables';
                          final res = await RemoteStorageDataSource()
                              .uploadFileDetailed(
                                file: pickedFile,
                                path:
                                    '$deliverablePrefix/task_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                bucket: StorageBuckets.projectFiles,
                              );
                          if (!res.isSuccess) {
                            // Do not hand in work without the chosen photo.
                            if (ctx.mounted) {
                              setSheetState(() {
                                submitting = false;
                                uploadError = pickText(
                                  'Photo upload failed. Nothing was submitted; try again.',
                                  'ছবি আপলোড হয়নি। কিছুই জমা হয়নি, আবার চেষ্টা করুন।',
                                );
                              });
                            }
                            return;
                          }
                          attachmentUrl = res.url;
                        }
                        final res = await _projectRemote.submitTaskDeliverable(
                          taskId: taskId,
                          submissionNotes: notes,
                          attachmentUrl: attachmentUrl,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (!mounted) return;
                        if (res['success'] == true) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                pickText(
                                  'Work submitted for Team Leader / Client sign-off.',
                                  'টিম লিডার / গ্রাহকের অনুমোদনের জন্য কাজ জমা হয়েছে।',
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
                                      'Could not submit deliverable.',
                                      'কাজ জমা দেওয়া যায়নি।',
                                    ),
                              ),
                            ),
                          );
                        }
                      },
                child: Text(
                  submitting
                      ? pickText('Submitting...', 'জমা হচ্ছে...')
                      : pickText(
                          'Submit for Sign-off',
                          'অনুমোদনের জন্য জমা দিন',
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    notesCtrl.dispose();
  }

  Future<void> _onReviewTask(Map<String, dynamic> task) async {
    final taskId = task['id']?.toString() ?? '';
    final revCtrl = TextEditingController();

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          pickText(
            'Review Deliverable • ${task['title']}',
            'জমা দেওয়া কাজ দেখুন • ${task['title']}',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((task['submissionNotes']?.toString() ?? '').isNotEmpty) ...[
              Text(
                pickText(
                  'Submission: ${task['submissionNotes']}',
                  'জমা দেওয়া নোট: ${task['submissionNotes']}',
                ),
              ),
              const SizedBox(height: 12),
            ],
            if ((task['attachmentUrl']?.toString() ?? '').isNotEmpty) ...[
              OutlinedButton.icon(
                onPressed: () => _openProof(task['attachmentUrl'].toString()),
                icon: const Icon(Icons.image_outlined),
                label: Text(pickText('View work proof', 'কাজের প্রমাণ দেখুন')),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: revCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: pickText(
                  'Revision Note (required only if requesting changes)',
                  'সংশোধনের নোট (শুধু পরিবর্তন চাইলে লাগবে)',
                ),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'revise'),
            child: Text(pickText('Request Revision', 'সংশোধন চান')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'approve'),
            child: Text(pickText('Verify & Approve', 'যাচাই করে অনুমোদন দিন')),
          ),
        ],
      ),
    );

    if (action == null) {
      revCtrl.dispose();
      return;
    }
    final res = await _projectRemote.reviewProjectTask(
      taskId: taskId,
      approve: action == 'approve',
      revisionNotes: action == 'revise' ? revCtrl.text.trim() : null,
    );
    revCtrl.dispose();
    if (!mounted) return;
    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'approve'
                ? pickText(
                    'Task deliverable verified!',
                    'টাস্কের কাজ যাচাই হয়েছে!',
                  )
                : pickText(
                    'Revision requested from assignee.',
                    'দায়িত্বপ্রাপ্ত সদস্যের কাছে সংশোধন চাওয়া হয়েছে।',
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
                pickText('Could not review task.', 'টাস্ক যাচাই করা যায়নি।'),
          ),
        ),
      );
    }
  }
}
