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
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../billing/presentation/screens/checkout_escrow_screen.dart';
import '../../data/datasources/project_remote_datasource.dart';
import '../../data/models/project_model.dart';
import '../../domain/entities/project_permissions.dart';
import '../../../reviews/presentation/screens/submit_review_screen.dart';

import 'package:url_launcher/url_launcher.dart';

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

part 'project_dashboard_screen_data.dart';
part 'project_dashboard_screen_tasks.dart';
part 'project_dashboard_screen_milestones.dart';
part 'project_dashboard_screen_sections.dart';

/// Project Management & Task Board Screen aligned with Screen 10 & Screen 12 of SKAVIA reference design.
/// Supports Overview, Tasks, and Members tabs with live Supabase query + LocalCacheService fallback.
class ProjectDashboardScreen extends StatefulWidget {
  final String? projectId;
  final String projectTitle;
  final bool isTab;
  final bool isWorkerMode;

  /// False while this is a hidden tab; the data reloads when it is shown again.
  final bool isActive;

  const ProjectDashboardScreen({
    super.key,
    this.projectId,
    this.projectTitle = 'Projects',
    this.isTab = false,
    this.isWorkerMode = false,
    this.isActive = true,
  });

  @override
  State<ProjectDashboardScreen> createState() => _ProjectDashboardScreenState();
}

/// What the parts of this screen share.
abstract class _ProjectDashboardScreenStateBase
    extends State<ProjectDashboardScreen> {
  int _selectedTopTab = 0;

  // 0: Overview, 1: Tasks, 2: Members
  int _selectedTaskFilter = 0;

  // 0: Tasks, 1: Files, 2: Milestones

  bool _isLoading = true;

  String? _loadError;

  String _title = 'Projects';

  String? _resolvedProjectId;

  double _budget = 0.0;

  List<Map<String, dynamic>> _teamMembers = [];

  List<Map<String, dynamic>> _tasks = [];

  List<Map<String, dynamic>> _milestones = [];

  /// The user's projects when no single project was asked for.
  List<ProjectModel> _projects = [];

  ProjectPermissions _permissions = ProjectPermissions.none;

  String? _projectStatus;

  bool _hasReview = false;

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
}

class _ProjectDashboardScreenState extends _ProjectDashboardScreenStateBase
    with
        _ProjectDashboardScreenStateData,
        _ProjectDashboardScreenStateTasks,
        _ProjectDashboardScreenStateMilestones,
        _ProjectDashboardScreenStateSections {
  @override
  void initState() {
    super.initState();
    _title = widget.projectTitle;
    _fetchRealProjectData();
  }

  @override
  void didUpdateWidget(ProjectDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _fetchRealProjectData();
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
                if (_projects.length > 1) _buildProjectPicker(),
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
                              child: Text(
                                context.pick('Retry', 'আবার চেষ্টা করুন'),
                              ),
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
}
