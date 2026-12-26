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
        _loadError = pickText(
          'Unable to load project workspace. Please check connection and retry.',
          'প্রজেক্ট লোড করা যায়নি। সংযোগ দেখে আবার চেষ্টা করুন।',
        );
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
}
