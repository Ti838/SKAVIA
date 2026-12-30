part of 'project_dashboard_screen.dart';

/// The tab contents and the buttons under them.
mixin _ProjectDashboardScreenStateSections
    on
        _ProjectDashboardScreenStateBase,
        _ProjectDashboardScreenStateData,
        _ProjectDashboardScreenStateTasks,
        _ProjectDashboardScreenStateMilestones {
  double _computeProgressPercent() {
    if (_tasks.isEmpty) return 0.0;
    final completed = _tasks.where((t) => t['status'] == 'Completed').length;
    return (completed / _tasks.length).clamp(0.0, 1.0);
  }

  List<Widget> _buildActionButtons(ColorScheme colorScheme) {
    final targetProjectId = _resolvedProjectId ?? widget.projectId ?? '';
    return [
      IconButton(
        tooltip: context.pick(
          'AI Team & Task Assistant',
          'এআই টিম ও টাস্ক সহকারী',
        ),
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
              'initialPrompt':
                  'Summarize team tasks, priorities, and progress for $_title',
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
          Navigator.of(context)
              .push(
                MaterialPageRoute(
                  builder: (_) => TaskBoardScreen(
                    projectId: targetProjectId,
                    projectTitle: _title,
                  ),
                ),
              )
              .then((_) => _fetchRealProjectData());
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
        },
      ),
      if (UuidUtil.isValidUuid(targetProjectId))
        IconButton(
          tooltip: context.pick(
            'Escalate Project Issue',
            'প্রজেক্টের সমস্যা জানান',
          ),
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
      if (widget.isTab)
        IconButton(
          tooltip: context.pick('Refresh', 'রিফ্রেশ'),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: const EdgeInsets.all(6),
          icon: Icon(Icons.refresh, color: colorScheme.onSurface, size: 21),
          onPressed: _fetchRealProjectData,
        ),
      if (_selectedTopTab == 1
          ? _permissions.canManageTasks
          : _permissions.canAddMember)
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

  Widget _buildProjectPicker() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: DropdownButton<String>(
        isExpanded: true,
        value: _projects.any((p) => p.projectId == _resolvedProjectId)
            ? _resolvedProjectId
            : null,
        items: [
          for (final p in _projects)
            DropdownMenuItem(
              value: p.projectId,
              child: Text(
                p.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (id) {
          if (id != null) _selectProject(id);
        },
      ),
    );
  }

  Widget _buildSelectedTabBody() {
    switch (_selectedTopTab) {
      case 0:
        return ProjectOverviewTabView(
          budget: _budget,
          progressPercent: _computeProgressPercent(),
          teamMembers: _teamMembers,
          onAddMember: _permissions.canAddMember ? _onAddNewMember : null,
          onFundMilestone: _permissions.canManageMoney && _budget > 0
              ? _onFundMilestone
              : null,
          onCompleteProject:
              _permissions.canManageMoney &&
                  canCompleteProject(_projectStatus, _milestones)
              ? _onCompleteProject
              : null,
          onReviewProject:
              _permissions.isClient &&
                  _projectStatus == 'Completed' &&
                  !_hasReview &&
                  _teamMembers.isNotEmpty
              ? _onReviewProject
              : null,
        );
      case 1:
        return ProjectTasksTabView(
          tasks: _tasks,
          milestones: _milestones,
          selectedTaskFilter: _selectedTaskFilter,
          onFilterChanged: (filter) =>
              setState(() => _selectedTaskFilter = filter),
          onToggleTaskStatus: _toggleTaskStatus,
          onAddTask: _permissions.canManageTasks ? _onAddNewTask : null,
          onFundMilestoneItem: _permissions.canManageMoney
              ? _onFundSpecificMilestone
              : null,
          onSubmitMilestone: _permissions.canSubmitMilestone
              ? _onSubmitMilestone
              : null,
          onApproveMilestone: _permissions.canManageMoney
              ? _onApproveAndReleaseMilestone
              : null,
          onAddMilestone:
              _permissions.canManageMoney && _resolvedProjectId != null
              ? _onAddNewMilestone
              : null,
          onSubmitTaskDeliverable: _permissions.canSubmitWork
              ? _onSubmitTaskDeliverable
              : null,
          onReviewTask: _permissions.canReviewWork ? _onReviewTask : null,
          onOpenProof: _openProof,
        );
      case 2:
      default:
        return ProjectMembersTabView(
          teamMembers: _teamMembers,
          onAddMember: _permissions.canAddMember ? _onAddNewMember : null,
        );
    }
  }
}
