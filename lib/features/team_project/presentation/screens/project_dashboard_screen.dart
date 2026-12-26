import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../billing/presentation/screens/checkout_escrow_screen.dart';
import '../../data/datasources/project_remote_datasource.dart';
import '../widgets/project_action_dialogs.dart';
import '../widgets/project_members_tab_view.dart';
import '../widgets/project_overview_tab_view.dart';
import '../widgets/project_tasks_tab_view.dart';
import '../widgets/project_top_tab_selector.dart';
import 'task_board_screen.dart';
import 'team_roster_screen.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Project Management & Task Board Screen aligned with Screen 10 & Screen 12 of SKAVIA reference design.
/// Supports Overview, Tasks, and Members tabs with live Supabase query + LocalCacheService fallback.
class ProjectDashboardScreen extends StatefulWidget {
  final String? projectId;
  final String projectTitle;
  final bool isTab;

  const ProjectDashboardScreen({
    super.key,
    this.projectId,
    this.projectTitle = 'Projects',
    this.isTab = false,
  });

  @override
  State<ProjectDashboardScreen> createState() => _ProjectDashboardScreenState();
}

class _ProjectDashboardScreenState extends State<ProjectDashboardScreen> {
  int _selectedTopTab = 0; // 0: Overview, 1: Tasks, 2: Members
  int _selectedTaskFilter = 0; // 0: Tasks, 1: Files, 2: Milestones

  bool _isLoading = true;
  String? _loadError;
  String _title = 'Projects';
  String? _resolvedProjectId;
  double _budget = 0.0;
  List<Map<String, dynamic>> _teamMembers = [];
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _milestones = [];
  final _projectRemote = ProjectRemoteDataSource();

  String? get _cacheKey {
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {}
    final projId = _resolvedProjectId ?? widget.projectId;
    if (uid == null || uid.isEmpty || projId == null || projId.isEmpty) {
      return null;
    }
    return 'project_dashboard_state_${uid}_$projId';
  }

  @override
  void initState() {
    super.initState();
    _title = widget.projectTitle;
    _fetchRealProjectData();
  }

  void _saveLocalState() {
    final key = _cacheKey;
    if (key == null) return;
    LocalCacheService.instance.put(key, {
      'teamMembers': _teamMembers,
      'tasks': _tasks,
    });
  }

  Future<void> _fetchRealProjectData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      User? user;
      try {
        user = FirebaseAuth.instance.currentUser;
      } catch (_) {
        user = null;
      }
      final SupabaseClient? client = tryGetSupabaseClient();
      if (client == null) return;

      Map<String, dynamic>? project;

      if (widget.projectId != null && UuidUtil.isValidUuid(widget.projectId)) {
        project = await client
            .from('projects')
            .select('*')
            .eq('project_id', widget.projectId!)
            .maybeSingle();
      } else if (user != null) {
        final userProjects = await _projectRemote.getProjectsForUser(user.uid);
        if (userProjects.isNotEmpty) {
          final firstProj = userProjects.first;
          project = {
            'project_id': firstProj.projectId,
            'title': firstProj.title,
            'total_budget': firstProj.budget,
            'status': firstProj.status,
          };
        }
      }

      if (project != null) {
        _title = project['title']?.toString() ?? widget.projectTitle;
        _budget = (project['total_budget'] as num?)?.toDouble() ?? 0.0;
        final projId = project['project_id']?.toString();
        _resolvedProjectId = projId;
        if (projId == null) return;

        final teamRes = await client
            .from('teams')
            .select('team_id, name, status')
            .eq('project_id', projId)
            .maybeSingle();

        if (teamRes != null) {
          final teamId = teamRes['team_id']?.toString();
          if (teamId != null) {
            final membersRes = await client
                .from('team_members')
                .select(
                  'team_member_id, role_in_team, is_team_leader, allocation_type, allocation_value, '
                  'worker_profiles ( worker_profile_id, user_id, title, location, rating_average, users ( full_name ) )',
                )
                .eq('team_id', teamId);

            final members = <Map<String, dynamic>>[];
            for (final m in membersRes) {
              final wp = m['worker_profiles'] as Map<String, dynamic>?;
              final u = wp?['users'] as Map<String, dynamic>?;
              members.add({
                'teamMemberId': m['team_member_id']?.toString(),
                'workerProfileId': wp?['worker_profile_id']?.toString(),
                'userId': wp?['user_id']?.toString(),
                'name': u?['full_name'] ?? 'Assigned Member',
                'role': m['role_in_team'] ?? wp?['title'] ?? 'Developer',
                'isLeader': m['is_team_leader'] == true,
                'allocationType':
                    m['allocation_type']?.toString() ?? 'PERCENTAGE',
                'allocationValue':
                    (m['allocation_value'] as num?)?.toDouble() ?? 0.0,
              });
            }

            if (members.isNotEmpty) {
              _teamMembers = members;
            }
          }
        }

        final tasksRes = await client
            .from('tasks')
            .select(
              'task_id, title, status, description, deadline, created_at, '
              'submission_notes, attachment_url, revision_notes',
            )
            .eq('project_id', projId)
            .order('created_at', ascending: true);

        if (tasksRes.isNotEmpty) {
          _tasks = tasksRes.map((t) {
            final statusRaw = t['status']?.toString() ?? 'Pending';
            String statusClean = 'Pending';
            if (statusRaw == 'Verified' || statusRaw == 'Completed') {
              statusClean = 'Completed';
            } else if (statusRaw == 'Submitted') {
              statusClean = 'Submitted';
            } else if (statusRaw == 'In Progress') {
              statusClean = 'In Progress';
            }
            final rawDate =
                (t['deadline'] ?? t['created_at'])?.toString() ?? '';
            final shortDate = rawDate.length >= 10
                ? rawDate.substring(0, 10)
                : 'TBD';
            final attachUrl = t['attachment_url']?.toString() ?? '';
            return {
              'id': t['task_id']?.toString() ?? '',
              'title': t['title']?.toString() ?? 'Task',
              'status': statusClean,
              'date': shortDate,
              'submissionNotes': t['submission_notes']?.toString() ?? '',
              'revisionNotes': t['revision_notes']?.toString() ?? '',
              'attachmentName': attachUrl.isNotEmpty ? 'Deliverable Proof' : '',
              'hasAttachment': attachUrl.isNotEmpty,
            };
          }).toList();
        }

        _milestones = await _projectRemote.getProjectMilestones(projId);
      }
    } catch (e) {
      debugPrint('Error fetching live project data: $e');
      if (mounted) {
        _loadError = pickText('Unable to load project workspace. Please check connection and retry.', 'প্রজেক্ট লোড করা যায়নি। সংযোগ দেখে আবার চেষ্টা করুন।');
      }
    } finally {
      if (mounted) {
        final key = _cacheKey;
        final cached = key != null ? LocalCacheService.instance.get(key) : null;
        if (_teamMembers.isEmpty &&
            cached is Map &&
            cached['teamMembers'] is List) {
          _teamMembers = (cached['teamMembers'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (_tasks.isEmpty && cached is Map && cached['tasks'] is List) {
          _tasks = (cached['tasks'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _onAddNewTask() async {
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
                  content: Text(pickText('Could not save task. ${userErrorText(e)}', 'টাস্ক সংরক্ষণ করা যায়নি। ${userErrorText(e)}')),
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
          content: Text(pickText('Create or open a project before assigning verified specialists.', 'যাচাইকৃত বিশেষজ্ঞ যোগ করার আগে একটি প্রজেক্ট তৈরি করুন বা খুলুন।')),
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

  Future<void> _toggleTaskStatus(int index) async {
    if (index < 0 || index >= _tasks.length) return;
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
    final client = tryGetSupabaseClient();
    if (client != null && UuidUtil.isValidUuid(taskId)) {
      try {
        await client
            .from('tasks')
            .update({'status': nextStatus})
            .eq('task_id', taskId!);
      } catch (e) {
        if (mounted) {
          setState(() {
            _tasks[index]['status'] = currentStatus;
          });
          _saveLocalState();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(pickText('Could not update task status. ${userErrorText(e)}', 'টাস্কের অবস্থা আপডেট করা যায়নি। ${userErrorText(e)}'))),
          );
        }
      }
    }
  }

  void _onFundMilestone() {
    final targetProjectId = _resolvedProjectId ?? widget.projectId;
    if (targetProjectId == null || !UuidUtil.isValidUuid(targetProjectId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText('Save or open an active turnkey project before funding a milestone.', 'মাইলস্টোনে টাকা জমা দেওয়ার আগে একটি চালু প্রজেক্ট খুলুন বা সংরক্ষণ করুন।'),
          ),
        ),
      );
      return;
    }

    final controller = TextEditingController(
      text: (_budget * 0.5).clamp(500.0, _budget).toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(pickText('Fund Milestone Escrow', 'মাইলস্টোনের টাকা এসক্রোতে জমা দিন')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pickText('Project Budget: ৳ ${_budget.toStringAsFixed(0)}', 'প্রজেক্টের বাজেট: ৳ ${Formatters.toBengaliDigits(_budget.toStringAsFixed(0))}')),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: pickText('Milestone Amount (BDT)', 'মাইলস্টোনের পরিমাণ (টাকা)'),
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
                final existingPending = _milestones.firstWhere(
                  (m) => m['status']?.toString() == 'Pending',
                  orElse: () => const {},
                );
                if (existingPending['milestone_id'] != null) {
                  milestoneId = existingPending['milestone_id'].toString();
                } else {
                  final nextSeq = _milestones.length + 1;
                  final created = await _projectRemote.createProjectMilestone(
                    projectId: targetProjectId,
                    sequenceNo: nextSeq,
                    title: 'Milestone $nextSeq',
                    grossAmount: amt,
                  );
                  milestoneId = created['milestone_id']?.toString();
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(pickText('Could not prepare milestone record. ${userErrorText(e)}', 'মাইলস্টোনের রেকর্ড তৈরি করা যায়নি। ${userErrorText(e)}')),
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
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutEscrowScreen(
          title: milestone['title']?.toString() ?? '$_title — Milestone',
          amount: amt,
          projectId: targetProjectId,
          milestoneId: milestoneId,
          specialistName: 'SKAVIA Turnkey Team',
        ),
      ),
    ).then((_) => _fetchRealProjectData());
  }

  Future<void> _onSubmitTaskDeliverable(Map<String, dynamic> task) async {
    final taskId = task['id']?.toString() ?? '';
    final notesCtrl = TextEditingController();
    dynamic pickedFile;
    bool submitting = false;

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
                pickText('Submit Work • ${task['title']}', 'কাজ জমা দিন • ${task['title']}'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: pickText('Work Summary / Deliverable Notes', 'কাজের সারাংশ / নোট'),
                  hintText: pickText('Describe completed work and test verification...', 'কী কাজ শেষ হয়েছে ও কীভাবে পরীক্ষা করেছেন তা লিখুন...'),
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
                      ? pickText('Proof Photo Attached', 'প্রমাণের ছবি যুক্ত হয়েছে')
                      : pickText('Attach Work Proof Photo (Optional)', 'কাজের প্রমাণের ছবি যোগ করুন (ঐচ্ছিক)'),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final notes = notesCtrl.text.trim();
                        if (notes.isEmpty) return;
                        setSheetState(() => submitting = true);
                        String? attachmentUrl;
                        if (pickedFile != null) {
                          final deliverablePrefix =
                              UuidUtil.isValidUuid(widget.projectId)
                              ? '${widget.projectId}/deliverables'
                              : 'deliverables';
                          final res = await RemoteStorageDataSource()
                              .uploadFileDetailed(
                                file: pickedFile,
                                path:
                                    '$deliverablePrefix/task_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                bucket: StorageBuckets.projectFiles,
                              );
                          if (res.isSuccess) {
                            attachmentUrl = res.url;
                          }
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
                                pickText('Work submitted for Team Leader / Client sign-off.', 'টিম লিডার / গ্রাহকের অনুমোদনের জন্য কাজ জমা হয়েছে।'),
                              ),
                            ),
                          );
                          await _fetchRealProjectData();
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                localizedOrNull(res['error']) ??
                                    pickText('Could not submit deliverable.', 'কাজ জমা দেওয়া যায়নি।'),
                              ),
                            ),
                          );
                        }
                      },
                child: Text(
                  submitting ? pickText('Submitting...', 'জমা হচ্ছে...') : pickText('Submit for Sign-off', 'অনুমোদনের জন্য জমা দিন'),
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
        title: Text(pickText('Review Deliverable • ${task['title']}', 'জমা দেওয়া কাজ দেখুন • ${task['title']}')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((task['submissionNotes']?.toString() ?? '').isNotEmpty) ...[
              Text(pickText('Submission: ${task['submissionNotes']}', 'জমা দেওয়া নোট: ${task['submissionNotes']}')),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: revCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: pickText('Revision Note (required only if requesting changes)', 'সংশোধনের নোট (শুধু পরিবর্তন চাইলে লাগবে)'),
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
                ? pickText('Task deliverable verified!', 'টাস্কের কাজ যাচাই হয়েছে!')
                : pickText('Revision requested from assignee.', 'দায়িত্বপ্রাপ্ত সদস্যের কাছে সংশোধন চাওয়া হয়েছে।'),
          ),
        ),
      );
      await _fetchRealProjectData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(localizedOrNull(res['error']) ?? pickText('Could not review task.', 'টাস্ক যাচাই করা যায়নি।')),
        ),
      );
    }
  }

  Future<void> _onSubmitMilestone(String milestoneId) async {
    final res = await _projectRemote.submitProjectMilestone(milestoneId);
    if (!mounted) return;
    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pickText('Milestone submitted for client approval & release!', 'মাইলস্টোনটি গ্রাহকের অনুমোদন ও পেমেন্ট ছাড়ের জন্য জমা হয়েছে!')),
        ),
      );
      await _fetchRealProjectData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedOrNull(res['error']) ?? pickText('Could not submit milestone.', 'মাইলস্টোন জমা দেওয়া যায়নি।'),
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
          content: Text(pickText('Milestone approved & 85% worker pool released!', 'মাইলস্টোন অনুমোদিত হয়েছে এবং কর্মীদের ৮৫% অংশ ছাড় হয়েছে!')),
        ),
      );
      await _fetchRealProjectData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedOrNull(res['error']) ?? pickText('Could not release milestone payout.', 'মাইলস্টোনের পেমেন্ট ছাড় করা যায়নি।'),
          ),
        ),
      );
    }
  }

  void _onAddNewMilestone() {
    final targetProjectId = _resolvedProjectId ?? widget.projectId;
    if (targetProjectId == null || !UuidUtil.isValidUuid(targetProjectId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pickText('Open a live turnkey project before adding milestones.', 'মাইলস্টোন যোগ করার আগে একটি চালু প্রজেক্ট খুলুন।')),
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
        title: Text(pickText('Add Project Milestone', 'প্রজেক্ট মাইলস্টোন যোগ করুন')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: pickText('Milestone Title', 'মাইলস্টোনের শিরোনাম'),
                hintText: pickText('e.g. Phase 1 Wiring & Sign-off', 'যেমন: ধাপ ১ ওয়্যারিং ও অনুমোদন'),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: pickText('Gross Amount (BDT · 85% pool / 15% fee)', 'মোট পরিমাণ (টাকা · ৮৫% টিমের / ১৫% ফি)'),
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
                    SnackBar(content: Text(pickText('Milestone error. ${userErrorText(e)}', 'মাইলস্টোনে সমস্যা হয়েছে। ${userErrorText(e)}'))),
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

  double _computeProgressPercent() {
    if (_tasks.isEmpty) return 0.0;
    final completed = _tasks.where((t) => t['status'] == 'Completed').length;
    return (completed / _tasks.length).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: widget.isTab
          ? null
          : AppBar(
              backgroundColor: colorScheme.surface,
              elevation: 0,
              centerTitle: false,
              leading: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: colorScheme.onSurface,
                  size: 20,
                ),
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                },
              ),
              title: Text(
                context.localized(_title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.headingFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  color: colorScheme.onSurface,
                ),
              ),
              actions: _buildActionButtons(colorScheme),
            ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
          : Column(
              children: [
                if (widget.isTab)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.localized(_title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.headingFont,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        ..._buildActionButtons(colorScheme),
                      ],
                    ),
                  ),
                ProjectTopTabSelector(
                  selectedIndex: _selectedTopTab,
                  onTabSelected: (idx) => setState(() => _selectedTopTab = idx),
                ),
                if (_loadError != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Material(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _loadError!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _fetchRealProjectData,
                              child: Text(context.pick('Retry', 'আবার চেষ্টা করুন')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),

                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _buildSelectedTabBody(),
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> _buildActionButtons(ColorScheme colorScheme) {
      final targetProjectId = _resolvedProjectId ?? widget.projectId ?? '';
      return [
      IconButton(
        tooltip: context.pick('AI Team & Task Assistant', 'এআই টিম ও টাস্ক সহকারী'),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: const EdgeInsets.all(6),
        icon: Icon(
          Icons.auto_awesome_rounded,
          color: colorScheme.primary,
          size: 20,
        ),
        onPressed: () {
          Navigator.pushNamed(
            context,
            AppRoutes.skaviaAi,
            arguments: {
              'appContext': 'team_leader',
              'workflowHint': 'team_coordination_summary',
              'initialPrompt': 'Summarize team tasks, priorities, and progress for $_title',
            },
          );
        },
      ),
      IconButton(
        tooltip: context.pick('Kanban Task Board', 'টাস্ক বোর্ড'),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: const EdgeInsets.all(6),
        icon: Icon(
          Icons.view_kanban_outlined,
          color: colorScheme.onSurface,
          size: 21,
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TaskBoardScreen(
                projectId: targetProjectId,
                projectTitle: _title,
              ),
            ),
          ).then((_) => _fetchRealProjectData());
        },
      ),
      IconButton(
        tooltip: context.pick('Team Roster', 'টিমের তালিকা'),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: const EdgeInsets.all(6),
        icon: Icon(
          Icons.people_outline_rounded,
          color: colorScheme.onSurface,
          size: 21,
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TeamRosterScreen(
                projectId: targetProjectId,
                projectTitle: _title,
              ),
            ),
          ).then((_) => _fetchRealProjectData());
        },
      ),
      if (UuidUtil.isValidUuid(targetProjectId))
        IconButton(
          tooltip: context.pick('Escalate Project Issue', 'প্রজেক্টের সমস্যা জানান'),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: const EdgeInsets.all(6),
          icon: Icon(
            Icons.report_problem_outlined,
            color: colorScheme.error,
            size: 20,
          ),
          onPressed: () {
            Navigator.pushNamed(
              context,
              AppRoutes.submitComplaint,
              arguments: {'projectId': targetProjectId},
            );
          },
        ),
      IconButton(
        tooltip: context.pick('Add Item', 'যোগ করুন'),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: const EdgeInsets.all(6),
        icon: Icon(Icons.add, color: colorScheme.onSurface, size: 22),
        onPressed: () {
          if (_selectedTopTab == 1) {
            _onAddNewTask();
          } else {
            _onAddNewMember();
          }
        },
      ),
    ];
  }

  Widget _buildSelectedTabBody() {
    switch (_selectedTopTab) {
      case 0:
        return ProjectOverviewTabView(
          budget: _budget,
          progressPercent: _computeProgressPercent(),
          teamMembers: _teamMembers,
          onAddMember: _onAddNewMember,
          onFundMilestone: _budget > 0 ? _onFundMilestone : null,
        );
      case 1:
        return ProjectTasksTabView(
          tasks: _tasks,
          milestones: _milestones,
          selectedTaskFilter: _selectedTaskFilter,
          onFilterChanged: (filter) =>
              setState(() => _selectedTaskFilter = filter),
          onToggleTaskStatus: _toggleTaskStatus,
          onAddTask: _onAddNewTask,
          onFundMilestoneItem: _onFundSpecificMilestone,
          onSubmitMilestone: _onSubmitMilestone,
          onApproveMilestone: _onApproveAndReleaseMilestone,
          onAddMilestone: _resolvedProjectId != null ? _onAddNewMilestone : null,
          onSubmitTaskDeliverable: _onSubmitTaskDeliverable,
          onReviewTask: _onReviewTask,
        );
      case 2:
      default:
        return ProjectMembersTabView(
          teamMembers: _teamMembers,
          onAddMember: _onAddNewMember,
        );
    }
  }
}
