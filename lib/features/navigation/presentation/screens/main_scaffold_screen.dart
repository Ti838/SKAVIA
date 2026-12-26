import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/presence_service.dart';
import '../../../../core/services/session_lifecycle_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../notifications/presentation/widgets/notification_permission_sheet.dart';
import '../../../../shared/widgets/offline_sync_banner.dart';
import '../../../app_update/presentation/widgets/app_update_banner.dart';
import '../../../app_update/presentation/widgets/app_update_dialog.dart';
import '../../../app_update/providers/app_update_provider.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../../chat/presentation/screens/chat_list_screen.dart';
import '../../../customer/presentation/screens/category_catalog_screen.dart';
import '../../../customer/presentation/screens/live_job_feed_screen.dart';
import '../../../profile/presentation/widgets/avatar_picker_sheet.dart';
import '../../../customer/presentation/widgets/customer_dashboard_view.dart';
import '../../../customer/presentation/widgets/dashboard_location_sheet.dart';
import '../../../customer/presentation/widgets/job_otp_dialog.dart';
import '../../../customer/presentation/widgets/quick_booking_sheet.dart';
import '../../../notifications/presentation/controllers/notification_center_controller.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../../../profile/presentation/widgets/unified_profile_view.dart';
import '../../../team_project/presentation/screens/project_dashboard_screen.dart';
import '../../../worker/presentation/screens/incoming_requests_screen.dart';
import '../../../../shared/enums/app_role_mode.dart';
import '../../../worker/presentation/widgets/worker_dashboard_view.dart';
import '../../data/repositories/dashboard_repository.dart';
import '../widgets/dashboard_bottom_nav_bar.dart';
import '../widgets/dashboard_top_app_bar.dart';
import '../widgets/role_switch_bottom_sheet.dart';
import '../../../customer/presentation/screens/booking_timeline_screen.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

export '../../../../shared/enums/app_role_mode.dart';

part 'main_scaffold_screen_account.dart';
part 'main_scaffold_screen_data.dart';
part 'main_scaffold_screen_prompts.dart';
part 'main_scaffold_screen_actions.dart';
part 'main_scaffold_screen_tabs.dart';

class MainScaffoldScreen extends StatefulWidget {
  const MainScaffoldScreen({super.key});

  @override
  State<MainScaffoldScreen> createState() => _MainScaffoldScreenState();
}

/// What the parts of this screen share.
abstract class _MainScaffoldScreenStateBase extends State<MainScaffoldScreen> {
  AppRoleMode _currentMode = AppRoleMode.customer;

  int _navIndex = 0;

  int _modeRevision = 0;

  final AuthController _authController = AuthController();

  final DashboardRepository _dashboardRepository = DashboardRepository();

  // Synchronized Profile Identity
  String? _customAvatarUrl;

  String? _customCoverUrl;

  String? _userFullName;

  AuthorizedRoleSummary _authorizedRoles = const AuthorizedRoleSummary();

  DashboardBusinessStats _businessStats = const DashboardBusinessStats();

  // Real-Time GPS Location State
  String _currentLocationZone = 'Dhaka';

  String _currentFormattedLocation = 'Dhaka, Bangladesh';

  bool _isLocating = false;

  bool _isGpsVerified = false;

  // Real-time Active Booking State (Client)
  Map<String, dynamic>? _activeClientBooking;

  // Worker Mode Metrics (Worker)
  double _workerEarnings = 0.0;

  int _workerCompletedJobs = 0;

  int _workerTotalReviews = 0;

  double _workerRating = 0.0;

  bool _isWorkerAvailable = false;

  String _workerVerificationStatus = 'Unverified';

  List<Map<String, dynamic>> _liveJobRequests = [];

  Map<String, dynamic>? _activeWorkerJob;

  // Search Query Controller
  final TextEditingController _searchController = TextEditingController();

  // Live Requirements
  List<JobRequirementItem> _liveRequirements = [];

  // Notifications State
  bool _hasUnreadNotifications = false;

  int _activeTechCount = 0;

  bool _initializedFromArgs = false;

  bool _updatePromptScheduled = false;

  bool _mandatoryScreenPushed = false;

  String? _dashboardLoadError;

  Timer? _permissionTimer;

  RealtimeChannel? _bookingChannel;

  final Set<int> _visitedTabs = {0};

  Future<void> _loadDashboardData({bool respectLocalMode = false});
}

class _MainScaffoldScreenState extends _MainScaffoldScreenStateBase
    with
        WidgetsBindingObserver,
        _MainScaffoldScreenStateAccount,
        _MainScaffoldScreenStateData,
        _MainScaffoldScreenStatePrompts,
        _MainScaffoldScreenStateActions,
        _MainScaffoldScreenStateTabs {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      PresenceService.instance.updateOwnPresence(UserPresenceStatus.online),
    );
    PresenceService.instance.startHeartbeat();
    AppUpdateProvider.instance.addListener(_onUpdateStateChanged);
    ProfileController.shared.addListener(_onProfileChanged);
    NotificationCenterController.instance.addListener(_onNotificationsChanged);
    _initRealTimeLocation();
    _loadDashboardData();
    _subscribeToBookings();
    _scheduleNotificationPermissionCheck();
    unawaited(_checkRemoteSignOut());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _evaluateAndPresentAppUpdate();
      unawaited(
        AppUpdateProvider.instance
            .checkForUpdates(trigger: 'dashboard_mount')
            .then<void>((_) {}, onError: (_, _) {}),
      );
      unawaited(
        NotificationCenterController.instance.syncFromBackend().then<void>(
          (_) {},
          onError: (_, _) {},
        ),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        PresenceService.instance.updateOwnPresence(UserPresenceStatus.online),
      );
      PresenceService.instance.startHeartbeat();
      unawaited(_loadDashboardData(respectLocalMode: true));
      unawaited(_checkRemoteSignOut());
      unawaited(
        AppUpdateProvider.instance
            .checkForUpdates(trigger: 'foreground_resume')
            .then<void>((_) {}, onError: (_, _) {}),
      );
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(
        PresenceService.instance.updateOwnPresence(UserPresenceStatus.away),
      );
    } else if (state == AppLifecycleState.detached) {
      PresenceService.instance.stopHeartbeat();
      unawaited(
        PresenceService.instance.updateOwnPresence(UserPresenceStatus.offline),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedFromArgs) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      final modeStr = args?['initialMode']?.toString().toLowerCase();
      if (modeStr != null) {
        if (modeStr == 'worker') {
          _currentMode = AppRoleMode.worker;
        } else if (modeStr == 'enterprise' || modeStr == 'business') {
          _currentMode = AppRoleMode.enterprise;
        } else {
          _currentMode = AppRoleMode.customer;
        }
      }
      _initializedFromArgs = true;
    }
  }

  @override
  void dispose() {
    _permissionTimer?.cancel();
    _bookingChannel?.unsubscribe();
    PresenceService.instance.stopHeartbeat();
    WidgetsBinding.instance.removeObserver(this);
    AppUpdateProvider.instance.removeListener(_onUpdateStateChanged);
    ProfileController.shared.removeListener(_onProfileChanged);
    NotificationCenterController.instance.removeListener(
      _onNotificationsChanged,
    );
    _authController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLanguageService.localeNotifier,
      builder: (context, currentLang, _) {
        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                // 1. Global Synchronized Brand Header & Responsive Utility Strip
                // The profile tab opens with the member's own cover instead.
                if (_navIndex == 4)
                  AnnotatedRegion<SystemUiOverlayStyle>(
                    value: Theme.of(context).brightness == Brightness.dark
                        ? SystemUiOverlayStyle.light
                        : SystemUiOverlayStyle.dark,
                    child: SizedBox(
                      width: double.infinity,
                      height: MediaQuery.paddingOf(context).top,
                    ),
                  )
                else if (_navIndex != 0)
                  _buildTopBar(embedded: false),

                // 2. Real-time Offline Connectivity & Synchronization Banner
                const OfflineSyncBanner(),

                // 3. Deferred / Important App Update Banner
                const AppUpdateBanner(),

                // 4. Adaptive Tablet/Desktop NavigationRail + Tab Content
                Expanded(
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(
                        LogicalKeyboardKey.digit1,
                        control: true,
                      ): () =>
                          _selectTab(0),
                      const SingleActivator(
                        LogicalKeyboardKey.digit2,
                        control: true,
                      ): () =>
                          _selectTab(1),
                      const SingleActivator(
                        LogicalKeyboardKey.digit3,
                        control: true,
                      ): () =>
                          _selectTab(2),
                      const SingleActivator(
                        LogicalKeyboardKey.digit4,
                        control: true,
                      ): () =>
                          _selectTab(3),
                      const SingleActivator(
                        LogicalKeyboardKey.digit5,
                        control: true,
                      ): () =>
                          _selectTab(4),
                    },
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 760;
                        if (!isWide) {
                          return _buildCurrentTabContent();
                        }
                        return Row(
                          children: [
                            DashboardNavigationRail(
                              currentIndex: _navIndex,
                              currentMode: _currentMode,
                              extended: constraints.maxWidth >= 1120,
                              onTabSelected: _selectTab,
                            ),
                            VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: Theme.of(context).dividerColor
                                  .withValues(alpha: 0.4),
                            ),
                            Expanded(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1200,
                                  ),
                                  child: _buildCurrentTabContent(),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Phone Bottom Navigation Bar (hidden on >=760dp tablets & desktops where NavigationRail renders)
          bottomNavigationBar: MediaQuery.sizeOf(context).width >= 760
              ? null
              : DashboardBottomNavBar(
                  currentIndex: _navIndex,
                  currentMode: _currentMode,
                  onTabSelected: _selectTab,
                ),
        );
      },
    );
  }
}
