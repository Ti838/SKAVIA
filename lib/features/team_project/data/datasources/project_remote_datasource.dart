import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../domain/entities/project_permissions.dart';
import '../models/project_model.dart';
import '../models/task_item_model.dart';

class ProjectRemoteDataSource {
  final SupabaseClient? _injectedClient;

  ProjectRemoteDataSource({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient? get _client => _injectedClient ?? tryGetSupabaseClient();

  /// Newest first. [memberOnly] (worker mode) keeps only the projects where the
  /// user is on the team, not the ones they or their organization ordered.
  Future<List<ProjectModel>> getProjectsForUser(
    String userId, {
    bool memberOnly = false,
    bool throwOnError = false,
  }) async {
    final client = _client;
    if (client == null || userId.isEmpty) return [];
    final byId = <String, ProjectModel>{};
    try {
      final List<dynamic> res = memberOnly
          ? const []
          : await client
                .from('projects')
                .select('*')
                .eq('client_id', userId)
                .order('created_at', ascending: false);

      for (final r in res.whereType<Map>()) {
        final model = ProjectModel.fromJson(Map<String, dynamic>.from(r));
        if (model.projectId.isNotEmpty) {
          byId[model.projectId] = model;
        }
      }

      // Projects of the organizations the user is an active member of.
      final List<dynamic> orgRows = memberOnly
          ? const []
          : await client
                .from('organization_members')
                .select('organization_id')
                .eq('user_id', userId)
                .eq('status', 'Active');
      final orgIds = orgRows
          .whereType<Map>()
          .map((r) => r['organization_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      if (orgIds.isNotEmpty) {
        final orgProjects = await client
            .from('projects')
            .select('*')
            .inFilter('organization_id', orgIds)
            .order('created_at', ascending: false);
        for (final r in (orgProjects as List).whereType<Map>()) {
          final model = ProjectModel.fromJson(Map<String, dynamic>.from(r));
          if (model.projectId.isNotEmpty) {
            byId.putIfAbsent(model.projectId, () => model);
          }
        }
      }

      // Also include projects where user participates via worker_profiles -> team_members -> teams
      final wp = await client
          .from('worker_profiles')
          .select('worker_profile_id')
          .eq('user_id', userId)
          .maybeSingle();
      final wpId = wp?['worker_profile_id']?.toString();
      if (wpId != null && wpId.isNotEmpty) {
        final memberRows = await client
            .from('team_members')
            .select('teams!inner(projects(*))')
            .eq('worker_profile_id', wpId);
        for (final row in (memberRows as List).whereType<Map>()) {
          final team = row['teams'] as Map?;
          final proj = team?['projects'] as Map?;
          if (proj != null) {
            final model = ProjectModel.fromJson(
              Map<String, dynamic>.from(proj),
            );
            if (model.projectId.isNotEmpty) {
              byId.putIfAbsent(model.projectId, () => model);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[ProjectRemoteDataSource] getProjectsForUser notice: $e');
      if (throwOnError) rethrow;
    }
    return byId.values.toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  /// What [userId] may do in the project. Returns none when it cannot be read.
  Future<ProjectPermissions> fetchPermissions(
    String projectId,
    String? userId,
  ) async {
    final client = _client;
    if (client == null || userId == null || !UuidUtil.isValidUuid(projectId)) {
      return ProjectPermissions.none;
    }
    try {
      final project = await client
          .from('projects')
          .select('client_id, organization_id')
          .eq('project_id', projectId)
          .maybeSingle();
      if (project == null) return ProjectPermissions.none;
      final orgId = project['organization_id']?.toString();
      String? orgRole;
      if (orgId != null) {
        final row = await client
            .from('organization_members')
            .select('org_role')
            .eq('organization_id', orgId)
            .eq('user_id', userId)
            .eq('status', 'Active')
            .maybeSingle();
        orgRole = row?['org_role']?.toString();
      }
      return ProjectPermissions.resolve(
        userId: userId,
        clientId: project['client_id']?.toString(),
        members: await fetchProjectTeamMembers(projectId),
        orgRole: orgRole,
      );
    } catch (e) {
      debugPrint('[ProjectRemoteDataSource] fetchPermissions notice: $e');
      return ProjectPermissions.none;
    }
  }

  Future<Map<String, dynamic>> setTeamLeader({
    required String projectId,
    required String teamMemberId,
  }) => _projectRpc('set_project_team_leader', {
    'p_project_id': projectId,
    'p_team_member_id': teamMemberId,
  });

  Future<Map<String, dynamic>> completeProject(String projectId) =>
      _projectRpc('complete_project', {'p_project_id': projectId});

  Future<Map<String, dynamic>> _projectRpc(
    String name,
    Map<String, dynamic> params,
  ) async {
    final client = _client;
    if (client == null) {
      return {'success': false, 'error': 'Offline: no connection.'};
    }
    try {
      final res = await client.rpc(name, params: params);
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      debugPrint('[ProjectRemoteDataSource] $name notice: $e');
      return {'success': false, 'error': null};
    }
  }

  Future<ProjectModel?> getProjectById(String projectId) async {
    final client = _client;
    if (client == null || projectId.isEmpty) return null;
    try {
      final res = await client
          .from('projects')
          .select('*')
          .eq('project_id', projectId)
          .maybeSingle();

      if (res != null) return ProjectModel.fromJson(res);
      return null;
    } catch (e) {
      debugPrint('[ProjectRemoteDataSource] getProjectById notice: $e');
      return null;
    }
  }

  /// Null when the tasks could not be loaded; empty means there are none.
  Future<List<TaskItemModel>?> getProjectTasks(String projectId) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(projectId)) return null;
    try {
      final res = await client
          .from('tasks')
          .select('*, team_members(worker_profiles(users(full_name)))')
          .eq('project_id', projectId)
          .order('created_at', ascending: true);

      return (res as List)
          .whereType<Map>()
          .map((r) => TaskItemModel.fromJson(Map<String, dynamic>.from(r)))
          .toList();
    } catch (e) {
      debugPrint('[ProjectRemoteDataSource] getProjectTasks notice: $e');
      return null;
    }
  }

  Future<TaskItemModel?> createTask({
    required String projectId,
    required String title,
    String? description,
    String? assignedTeamMemberId,
    DateTime? deadline,
    String priority = 'Medium',
    double budgetWeight = 0,
  }) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(projectId)) return null;
    final payload = <String, dynamic>{
      'project_id': projectId,
      'title': title.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      'status': 'Assigned',
      'priority': priority,
      if (budgetWeight > 0) 'budget_weight': budgetWeight,
      if (assignedTeamMemberId != null &&
          UuidUtil.isValidUuid(assignedTeamMemberId))
        'assigned_team_member_id': assignedTeamMemberId,
      if (deadline != null)
        'deadline': deadline.toIso8601String().split('T').first,
    };
    final row = await client.from('tasks').insert(payload).select().single();
    return TaskItemModel.fromJson(Map<String, dynamic>.from(row));
  }

  Future<bool> updateTaskStatus(String taskId, String newStatus) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(taskId)) {
      throw StateError('Task status requires a live project connection.');
    }
    // Row-level security skips the row instead of failing, so ask for it back.
    final updated = await client
        .from('tasks')
        .update({
          'status': newStatus,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('task_id', taskId)
        .select('task_id');
    if (updated.isEmpty) {
      throw StateError('Task status was not changed.');
    }
    return true;
  }

  Future<bool> assignTask(String taskId, String assignedTeamMemberId) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(taskId)) {
      throw StateError('Task assignment requires a live project connection.');
    }
    await client
        .from('tasks')
        .update({'assigned_team_member_id': assignedTeamMemberId})
        .eq('task_id', taskId);
    return true;
  }

  /// Worker/Lead submits work notes + optional proof attachment for a task.
  Future<Map<String, dynamic>> submitTaskDeliverable({
    required String taskId,
    required String submissionNotes,
    String? attachmentUrl,
  }) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(taskId)) {
      return const {
        'success': false,
        'error': 'Active database connection required to submit deliverable.',
      };
    }
    try {
      try {
        final raw = await client.rpc(
          'submit_task_deliverable',
          params: {
            'p_task_id': taskId,
            'p_submission_notes': submissionNotes.trim(),
            if (attachmentUrl != null && attachmentUrl.trim().isNotEmpty)
              'p_attachment_url': attachmentUrl.trim(),
          },
        );
        if (raw is Map) {
          if (raw['success'] == true) {
            return Map<String, dynamic>.from(raw);
          }
          if (raw['error'] != null) {
            return Map<String, dynamic>.from(raw);
          }
        }
      } catch (rpcErr) {
        final msg = rpcErr.toString().toLowerCase();
        if (!msg.contains('submit_task_deliverable') &&
            !msg.contains('could not find') &&
            !msg.contains('pgrst202')) {
          return {'success': false, 'error': rpcErr.toString()};
        }
      }

      await client
          .from('tasks')
          .update({
            'status': 'Submitted',
            'submission_notes': submissionNotes.trim(),
            if (attachmentUrl != null && attachmentUrl.trim().isNotEmpty)
              'attachment_url': attachmentUrl.trim(),
            'submitted_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('task_id', taskId);
      return const {'success': true};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Team Leader or Client verifies a submitted task OR requests revisions.
  Future<Map<String, dynamic>> reviewProjectTask({
    required String taskId,
    required bool approve,
    String? revisionNotes,
  }) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(taskId)) {
      return const {
        'success': false,
        'error': 'Active database connection required to review task.',
      };
    }
    try {
      try {
        final raw = await client.rpc(
          'review_project_task',
          params: {
            'p_task_id': taskId,
            'p_decision': approve ? 'Verified' : 'RevisionRequested',
            if (revisionNotes != null && revisionNotes.trim().isNotEmpty)
              'p_revision_notes': revisionNotes.trim(),
          },
        );
        if (raw is Map) {
          return Map<String, dynamic>.from(raw);
        }
      } catch (rpcErr) {
        final msg = rpcErr.toString().toLowerCase();
        if (!msg.contains('review_project_task') &&
            !msg.contains('could not find') &&
            !msg.contains('pgrst202')) {
          return {'success': false, 'error': rpcErr.toString()};
        }
      }

      await client
          .from('tasks')
          .update({
            'status': approve ? 'Verified' : 'In Progress',
            'revision_notes': approve ? null : revisionNotes?.trim(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('task_id', taskId);
      return {'success': true, 'status': approve ? 'Verified' : 'In Progress'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Fetches team members (`team_member_id`, `worker_profile_id`, `user_id`, `name`, `role`) for a project.
  Future<List<Map<String, dynamic>>> fetchProjectTeamMembers(
    String projectId,
  ) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(projectId)) return const [];
    try {
      final rows = await client
          .from('team_members')
          .select(
            'team_member_id, worker_profile_id, role_in_team, is_team_leader, '
            'allocation_type, allocation_value, teams!inner(project_id), '
            'worker_profiles(user_id, title, rating_average, verification_status, '
            'users(full_name, avatar_url))',
          )
          .eq('teams.project_id', projectId);

      return (rows as List).whereType<Map>().map((m) {
        final wp = m['worker_profiles'] as Map<String, dynamic>?;
        final u = wp?['users'] as Map<String, dynamic>?;
        return {
          'teamMemberId': m['team_member_id']?.toString() ?? '',
          'workerProfileId': m['worker_profile_id']?.toString() ?? '',
          'userId': wp?['user_id']?.toString() ?? '',
          'name': u?['full_name']?.toString().trim() ?? 'Specialist',
          'role':
              m['role_in_team']?.toString() ??
              wp?['title']?.toString() ??
              'Specialist',
          'isLeader': m['is_team_leader'] == true,
          'allocationType': m['allocation_type']?.toString() ?? 'PERCENTAGE',
          'allocationValue': (m['allocation_value'] as num?)?.toDouble() ?? 0.0,
        };
      }).toList();
    } catch (e) {
      debugPrint(
        '[ProjectRemoteDataSource] fetchProjectTeamMembers notice: $e',
      );
      return const [];
    }
  }

  /// Adds an authentic specialist (`worker_profile_id`) to a project's team in
  /// PostgreSQL. Returns null on success, otherwise the reason.
  Future<String?> addTeamMemberToProject({
    required String projectId,
    required String workerProfileId,
    required String roleInTeam,
    bool isTeamLeader = false,
  }) async {
    final client = _client;
    if (client == null ||
        !UuidUtil.isValidUuid(projectId) ||
        !UuidUtil.isValidUuid(workerProfileId)) {
      return 'Could not add the specialist.';
    }

    final cleanRole = roleInTeam.trim().isEmpty
        ? 'Specialist'
        : roleInTeam.trim();
    final res = await _projectRpc('add_project_team_member', {
      'p_project_id': projectId,
      'p_worker_profile_id': workerProfileId,
      'p_role_in_team': cleanRole,
      'p_is_team_leader': isTeamLeader,
    });
    if (res['success'] == true) return null;
    return res['error']?.toString() ?? 'Could not add the specialist.';
  }

  /// Computes canonical Phase 1 Decision 2 milestone split:
  /// 15% SKAVIA commission + 85% worker pool.
  static Map<String, double> computeMilestoneSplit(double grossAmount) {
    final safeGross = grossAmount < 0 ? 0.0 : grossAmount;
    final commission = double.parse(
      (safeGross * AppConfig.skaviaPlatformFeePercent).toStringAsFixed(2),
    );
    final workerPool = double.parse(
      (safeGross - commission).toStringAsFixed(2),
    );
    return {
      'amount_bdt': safeGross,
      'skavia_fee_bdt': commission,
      'worker_pool_bdt': workerPool,
      'gross_amount': safeGross,
      'skavia_commission': commission,
      'worker_pool_amount': workerPool,
    };
  }

  Future<List<Map<String, dynamic>>> getProjectMilestones(
    String projectId,
  ) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(projectId)) return [];
    try {
      final res = await client
          .from('project_milestones')
          .select(
            'milestone_id, project_id, sequence_no, title, description, '
            'amount_bdt, skavia_fee_bdt, worker_pool_bdt, status, '
            'approved_at, released_at, submitted_at, submitted_by, revision_notes',
          )
          .eq('project_id', projectId)
          .order('sequence_no', ascending: true);

      return (res as List).whereType<Map>().map((raw) {
        final m = Map<String, dynamic>.from(raw);
        final amt = (m['amount_bdt'] as num?)?.toDouble() ?? 0.0;
        final fee = (m['skavia_fee_bdt'] as num?)?.toDouble() ?? (amt * 0.15);
        final pool = (m['worker_pool_bdt'] as num?)?.toDouble() ?? (amt - fee);
        m['gross_amount'] = amt;
        m['skavia_commission'] = fee;
        m['worker_pool_amount'] = pool;
        m['deliverable_summary'] = m['description'];
        return m;
      }).toList();
    } catch (e) {
      debugPrint('[ProjectRemoteDataSource] getProjectMilestones notice: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> createProjectMilestone({
    required String projectId,
    required int sequenceNo,
    required String title,
    required double grossAmount,
    String? deliverableSummary,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Active connection required to create project milestone.',
      );
    }
    final split = computeMilestoneSplit(grossAmount);
    // skavia_fee_bdt and worker_pool_bdt are GENERATED ALWAYS AS STORED columns in Part 10 SQL.
    final inserted = await client
        .from('project_milestones')
        .insert({
          'project_id': projectId,
          'sequence_no': sequenceNo,
          'title': title.trim(),
          if (deliverableSummary != null &&
              deliverableSummary.trim().isNotEmpty)
            'description': deliverableSummary.trim(),
          'amount_bdt': split['amount_bdt'],
          'status': 'Pending',
        })
        .select()
        .single();
    return Map<String, dynamic>.from(inserted);
  }

  /// Team Leader submits an EscrowHeld milestone for client review & release.
  Future<Map<String, dynamic>> submitProjectMilestone(
    String milestoneId,
  ) async {
    final client = _client;
    if (client == null || !UuidUtil.isValidUuid(milestoneId)) {
      return const {
        'success': false,
        'error': 'Active connection required to submit milestone.',
      };
    }
    try {
      try {
        final raw = await client.rpc(
          'submit_project_milestone',
          params: {'p_milestone_id': milestoneId},
        );
        if (raw is Map) {
          return Map<String, dynamic>.from(raw);
        }
      } catch (rpcErr) {
        final msg = rpcErr.toString().toLowerCase();
        if (!msg.contains('submit_project_milestone') &&
            !msg.contains('could not find') &&
            !msg.contains('pgrst202')) {
          return {'success': false, 'error': rpcErr.toString()};
        }
      }

      await client
          .from('project_milestones')
          .update({
            'status': 'Submitted',
            'submitted_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('milestone_id', milestoneId);
      return const {'success': true, 'status': 'Submitted'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Client approval & release RPC (`approve_and_release_project_milestone`).
  Future<Map<String, dynamic>> approveAndReleaseMilestone(
    String milestoneId,
  ) async {
    final client = _client;
    if (client == null || milestoneId.isEmpty) {
      return const {
        'success': false,
        'error': 'Offline: active connection required to release milestone.',
      };
    }
    try {
      final raw = await client.rpc(
        'approve_and_release_project_milestone',
        params: {'p_milestone_id': milestoneId},
      );
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return const {
        'success': false,
        'error': 'Unexpected milestone response.',
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }
}
