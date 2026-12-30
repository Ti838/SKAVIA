part of 'project_dashboard_screen.dart';

/// Loads the project, its team, tasks and milestones.
mixin _ProjectDashboardScreenStateData on _ProjectDashboardScreenStateBase {
  void _saveLocalState() {
    final key = _cacheKey;
    if (key == null) return;
    LocalCacheService.instance.put(key, {
      'teamMembers': _teamMembers,
      'tasks': _tasks,
    });
  }

  void _clearProject() {
    _title = widget.projectTitle;
    _resolvedProjectId = null;
    _budget = 0;
    _projectStatus = null;
    _hasReview = false;
    _permissions = ProjectPermissions.none;
    _teamMembers = [];
    _tasks = [];
    _milestones = [];
  }

  /// Switches the Projects tab to another of the user's projects.
  void _selectProject(String projectId) {
    if (projectId == _resolvedProjectId) return;
    _clearProject();
    _resolvedProjectId = projectId;
    _fetchRealProjectData();
  }

  Future<void> _fetchRealProjectData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    // The cache is shown only when the server could not be read, so rows that
    // were deleted do not come back.
    var loaded = false;
    try {
      final SupabaseClient? client = tryGetSupabaseClient();
      if (client == null) return;
      final uid = currentAppUserId();

      var targetId = widget.projectId;
      if (targetId == null) {
        _projects = uid == null
            ? []
            : await _projectRemote.getProjectsForUser(
                uid,
                memberOnly: widget.isWorkerMode,
                throwOnError: true,
              );
        targetId = _projects.any((p) => p.projectId == _resolvedProjectId)
            ? _resolvedProjectId
            : (_projects.isEmpty ? null : _projects.first.projectId);
      }

      final project = targetId != null && UuidUtil.isValidUuid(targetId)
          ? await client
                .from('projects')
                .select('*')
                .eq('project_id', targetId)
                .maybeSingle()
          : null;
      final projId = project?['project_id']?.toString();
      if (project == null || projId == null) {
        _clearProject();
        loaded = true;
        return;
      }
      _title = project['title']?.toString() ?? widget.projectTitle;
      _budget = (project['total_budget'] as num?)?.toDouble() ?? 0.0;
      _projectStatus = project['status']?.toString();
      _resolvedProjectId = projId;

      final teamRes = await client
          .from('teams')
          .select('team_id, name, status')
          .eq('project_id', projId)
          .maybeSingle();

      final members = <Map<String, dynamic>>[];
      final teamId = teamRes?['team_id']?.toString();
      if (teamId != null) {
        final membersRes = await client
            .from('team_members')
            .select(
              'team_member_id, role_in_team, is_team_leader, allocation_type, allocation_value, '
              'worker_profiles ( worker_profile_id, user_id, title, location, rating_average, users ( full_name ) )',
            )
            .eq('team_id', teamId);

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
            'allocationType': m['allocation_type']?.toString() ?? 'PERCENTAGE',
            'allocationValue':
                (m['allocation_value'] as num?)?.toDouble() ?? 0.0,
          });
        }
      }
      _teamMembers = members;
      _permissions = await _projectRemote.fetchPermissions(projId, uid);

      final tasksRes = await client
          .from('tasks')
          .select(
            'task_id, title, status, description, deadline, created_at, '
            'submission_notes, attachment_url, revision_notes',
          )
          .eq('project_id', projId)
          .order('created_at', ascending: true);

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
        final rawDate = (t['deadline'] ?? t['created_at'])?.toString() ?? '';
        final shortDate = rawDate.length >= 10
            ? rawDate.substring(0, 10)
            : 'TBD';
        final attachUrl = t['attachment_url']?.toString() ?? '';
        return <String, dynamic>{
          'id': t['task_id']?.toString() ?? '',
          'title': t['title']?.toString() ?? 'Task',
          'status': statusClean,
          'date': shortDate,
          'submissionNotes': t['submission_notes']?.toString() ?? '',
          'revisionNotes': t['revision_notes']?.toString() ?? '',
          'attachmentName': attachUrl.isNotEmpty ? 'Deliverable Proof' : '',
          'attachmentUrl': attachUrl,
          'hasAttachment': attachUrl.isNotEmpty,
        };
      }).toList();

      _milestones = await _projectRemote.getProjectMilestones(projId);

      _hasReview = false;
      if (_projectStatus == 'Completed' && _permissions.isClient) {
        final reviews = await client
            .from('reviews')
            .select('review_id')
            .eq('project_id', projId)
            .limit(1);
        _hasReview = reviews.isNotEmpty;
      }
      loaded = true;
    } catch (e) {
      debugPrint('Error fetching live project data: $e');
      if (mounted) {
        _loadError = pickText(
          'Unable to load project workspace. Please check connection and retry.',
          'প্রজেক্ট লোড করা যায়নি। সংযোগ দেখে আবার চেষ্টা করুন।',
        );
      }
    } finally {
      if (mounted) {
        if (loaded) {
          _saveLocalState();
        } else {
          final key = _cacheKey;
          final cached = key != null
              ? LocalCacheService.instance.get(key)
              : null;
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
        }
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}
