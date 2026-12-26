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

class MainScaffoldScreen extends StatefulWidget {
  const MainScaffoldScreen({super.key});

  @override
  State<MainScaffoldScreen> createState() => _MainScaffoldScreenState();
}

class _MainScaffoldScreenState extends State<MainScaffoldScreen>
    with WidgetsBindingObserver {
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

  void _selectTab(int index) {
    setState(() {
      _visitedTabs.add(index);
      _navIndex = index;
    });
  }

  void _scheduleNotificationPermissionCheck() {
    _permissionTimer?.cancel();
    _permissionTimer = Timer(const Duration(milliseconds: 1600), () async {
      if (!mounted) return;
      try {
        final status = await NotificationService.instance
            .checkPermissionStatus();
        if (!status.isGranted && mounted) {
          await NotificationPermissionSheet.show(context);
        }
      } catch (_) {}
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(PresenceService.instance.updateOwnPresence(UserPresenceStatus.online));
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

  /// Signs out here when the member signed this device out from another one.
  Future<void> _checkRemoteSignOut() async {
    final userId = _safeCurrentUserId();
    if (userId == null || userId.isEmpty) return;
    if (!await ProfileController.shared.isSignedOutRemotely(userId)) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.pick(
            'You were signed out from another device.',
            'অন্য ডিভাইস থেকে আপনাকে সাইন আউট করা হয়েছে।',
          ),
        ),
      ),
    );
    await _handleLogout(fromAnyScreen: true);
  }

  void _onProfileChanged() {
    if (!mounted) return;
    final profile = ProfileController.shared.profile;
    if (profile == null) return;
    setState(() {
      if (profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty) {
        _customAvatarUrl = profile.avatarUrl;
      }
      if (profile.coverUrl != null && profile.coverUrl!.isNotEmpty) {
        _customCoverUrl = profile.coverUrl;
      }
      if (profile.fullName.trim().isNotEmpty) {
        _userFullName = profile.fullName.trim();
      }
    });
  }

  void _onNotificationsChanged() {
    if (!mounted) return;
    setState(() {
      _hasUnreadNotifications =
          NotificationCenterController.instance.unreadCount > 0;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(PresenceService.instance.updateOwnPresence(UserPresenceStatus.online));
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
      unawaited(PresenceService.instance.updateOwnPresence(UserPresenceStatus.away));
    } else if (state == AppLifecycleState.detached) {
      PresenceService.instance.stopHeartbeat();
      unawaited(PresenceService.instance.updateOwnPresence(UserPresenceStatus.offline));
    }
  }

  void _onUpdateStateChanged() {
    _evaluateAndPresentAppUpdate();
  }

  void _evaluateAndPresentAppUpdate() {
    if (!mounted || _updatePromptScheduled) return;
    final provider = AppUpdateProvider.instance;
    final eval = provider.evaluation;
    if (eval == null) return;

    if (eval.requiresImmediateBlockingUpdate && !_mandatoryScreenPushed) {
      _mandatoryScreenPushed = true;
      _updatePromptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updatePromptScheduled = false;
        if (!mounted) return;
        Navigator.of(context)
            .pushNamed(AppRoutes.appUpdate, arguments: {'blocking': true});
      });
      return;
    }

    if (provider.shouldShowAutomaticDialog && !_mandatoryScreenPushed) {
      _updatePromptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        _updatePromptScheduled = false;
        if (!mounted) return;
        await AppUpdateDialog.show(
          context,
          evaluation: eval,
          provider: provider,
        );
      });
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

  /// 1. Real-Time Hardware GPS Location Initialization
  Future<void> _initRealTimeLocation() async {
    setState(() => _isLocating = true);
    try {
      final loc = await LocationService.getRealTimeLocation();
      if (mounted) {
        setState(() {
          _currentLocationZone = loc.zone;
          _currentFormattedLocation = loc.formattedAddress;
          _isGpsVerified = loc.isFromGps;
          _isLocating = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  dynamic _safeCurrentUser() {
    try {
      final user = _authController.user;
      if (user != null) return user;
    } catch (_) {}
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  String? _safeCurrentUserId() {
    try {
      final uid = _authController.user?.uid;
      if (uid != null && uid.isNotEmpty) return uid;
    } catch (_) {}
    try {
      final fbUid = FirebaseAuth.instance.currentUser?.uid;
      if (fbUid != null && fbUid.isNotEmpty) return fbUid;
    } catch (_) {}
    try {
      final suUid = tryGetSupabaseClient()?.auth.currentUser?.id;
      if (suUid != null && suUid.isNotEmpty) return suUid;
    } catch (_) {}
    try {
      final sessionUid = tryGetSupabaseClient()?.auth.currentSession?.user.id;
      if (sessionUid != null && sessionUid.isNotEmpty) return sessionUid;
    } catch (_) {}
    return null;
  }

  String? get _effectiveAvatarUrl {
    final profileUrl = ProfileController.shared.profile?.avatarUrl;
    final firebasePhoto = _safeCurrentUser()?.photoURL as String?;
    for (final candidate in [_customAvatarUrl, profileUrl, firebasePhoto]) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }

  String get _effectiveUserName {
    final profileName = ProfileController.shared.profile?.fullName;
    final user = _safeCurrentUser();
    final fbName = user?.displayName as String?;
    final fbEmail = user?.email as String?;
    for (final candidate in [_userFullName, profileName, fbName, fbEmail]) {
      if (candidate != null &&
          candidate.trim().isNotEmpty &&
          candidate.trim() != 'SKAVIA Member') {
        return candidate.trim();
      }
    }
    return '';
  }

  Set<AppRoleMode> get _authorizedModeSet {
    final modes = <AppRoleMode>{AppRoleMode.customer, _currentMode};
    if (_authorizedRoles.hasEnterprise) modes.add(AppRoleMode.enterprise);
    if (_authorizedRoles.hasWorker) modes.add(AppRoleMode.worker);
    return modes;
  }

  /// 2. Load Real Supabase Data for Dashboard via DashboardRepository
  Future<void> _loadDashboardData({bool respectLocalMode = false}) async {
    final uid = _safeCurrentUserId();
    if (uid == null) return;
    final startRevision = _modeRevision;

    try {
      final results = await Future.wait([
        _dashboardRepository.getActiveClientBooking(uid),
        _dashboardRepository.getUserProfileRecord(uid),
        _dashboardRepository.getWorkerStats(uid),
        _dashboardRepository.getOpenRequirements(),
        _dashboardRepository.hasUnreadNotifications(uid),
        _dashboardRepository.getAuthorizedRoles(uid),
        _dashboardRepository.getBusinessStats(uid),
        _dashboardRepository.getAvailableSpecialistCount(),
      ]);

      final activeBookingRes = results[0] as Map<String, dynamic>?;
      final userRecord = results[1] as Map<String, dynamic>?;
      final workerStats = results[2] as DashboardWorkerStats;
      final liveReqs = results[3] as List<JobRequirementItem>;
      final hasUnread = results[4] as bool;
      final authRoles = results[5] as AuthorizedRoleSummary;
      final bizStats = results[6] as DashboardBusinessStats;
      final activeTechCount = results[7] as int;

      if (mounted) {
        setState(() {
          _activeClientBooking = activeBookingRes;
          _authorizedRoles = authRoles;
          _businessStats = bizStats;
          _activeTechCount = activeTechCount;
          if (userRecord != null) {
            if (userRecord['full_name'] != null &&
                (userRecord['full_name'] as String).trim().isNotEmpty) {
              _userFullName = (userRecord['full_name'] as String).trim();
            }
            if (userRecord['avatar_url'] != null &&
                (userRecord['avatar_url'] as String).trim().isNotEmpty) {
              _customAvatarUrl = userRecord['avatar_url'] as String?;
            }
            if (userRecord['cover_url'] != null &&
                (userRecord['cover_url'] as String).trim().isNotEmpty) {
              _customCoverUrl = userRecord['cover_url'] as String?;
            }
            // Only apply remote active_mode if user didn't switch locally mid-flight
            if (!respectLocalMode && startRevision == _modeRevision) {
              final modeStr = userRecord['active_mode']
                  ?.toString()
                  .toLowerCase();
              if (modeStr == 'worker') {
                _currentMode = AppRoleMode.worker;
              } else if (modeStr == 'enterprise' || modeStr == 'business') {
                _currentMode = AppRoleMode.enterprise;
              } else if (modeStr == 'client' || modeStr == 'customer') {
                _currentMode = AppRoleMode.customer;
              }
            }
            if (userRecord['location'] != null &&
                (userRecord['location'] as String).isNotEmpty) {
              _currentFormattedLocation = userRecord['location'] as String;
            }
          }
          _workerCompletedJobs = workerStats.completedJobs;
          _workerTotalReviews = workerStats.totalReviews;
          _workerRating = workerStats.ratingAverage;
          _workerEarnings = workerStats.totalEarnings;
          _isWorkerAvailable = workerStats.isAvailable;
          _workerVerificationStatus = workerStats.verificationStatus;
          _liveJobRequests = workerStats.incomingRequests;
          _activeWorkerJob = workerStats.activeJob;
          _liveRequirements = liveReqs;
          _dashboardLoadError = null;
          _hasUnreadNotifications =
              hasUnread ||
              NotificationCenterController.instance.unreadCount > 0;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _dashboardLoadError = e.toString();
        });
      }
    }
  }

  /// Switch between authorized Customer, Enterprise and Worker modes without race conditions.
  Future<void> _switchMode(AppRoleMode mode) async {
    _modeRevision++;
    setState(() {
      _currentMode = mode;
      _visitedTabs.add(0);
      if (_navIndex == 1 || _navIndex == 3) {
        _navIndex = 0;
      }
    });

    final uid = _safeCurrentUserId();
    if (uid != null) {
      final modeStr = mode == AppRoleMode.worker
          ? 'worker'
          : (mode == AppRoleMode.enterprise ? 'business' : 'customer');
      await _dashboardRepository.updateActiveMode(uid, modeStr);
    }
    await _loadDashboardData(respectLocalMode: true);
  }

  void _handleSetupRole(AppRoleMode mode) {
    if (mode == AppRoleMode.worker) {
      Navigator.pushNamed(
        context,
        AppRoutes.workerProfile,
        arguments: {'isEdit': true},
      ).then((_) => _loadDashboardData(respectLocalMode: true));
    } else {
      Navigator.pushNamed(
        context,
        AppRoutes.roleSelection,
      ).then((_) => _loadDashboardData(respectLocalMode: true));
    }
  }

  /// Toggle Worker online availability status via DashboardRepository
  Future<void> _toggleWorkerAvailability(bool val) async {
    final prev = _isWorkerAvailable;
    setState(() => _isWorkerAvailable = val);
    final uid = _safeCurrentUserId();
    if (uid != null) {
      final ok = await _dashboardRepository.updateWorkerAvailability(uid, val);
      if (!ok && mounted) {
        setState(() => _isWorkerAvailable = prev);
      }
    }
  }

  Future<void> _handleLogout({bool fromAnyScreen = false}) async {
    unawaited(_bookingChannel?.unsubscribe());
    _bookingChannel = null;
    unawaited(PresenceService.instance.clearOnLogout());
    SessionLifecycleService.instance.markUnauthenticated();
    setState(() {
      _activeClientBooking = null;
      _workerEarnings = 0.0;
      _workerCompletedJobs = 0;
      _workerTotalReviews = 0;
      _workerRating = 0.0;
      _liveJobRequests = [];
      _activeWorkerJob = null;
      _customAvatarUrl = null;
      _customCoverUrl = null;
      _userFullName = null;
      _currentMode = AppRoleMode.customer;
      _navIndex = 0;
    });
    await _authController.logout();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (fromAnyScreen || ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.login,
          (_) => false,
        );
      }
    });
  }

  void _showAvatarPickerModal() {
    AvatarPickerSheet.show(
      context,
      currentAvatarUrl: _effectiveAvatarUrl,
      userId: _safeCurrentUserId(),
      slot: ProfileMediaSlot.avatar,
      onAvatarSelected: (url) {
        setState(() => _customAvatarUrl = url.isEmpty ? null : url);
        _loadDashboardData(respectLocalMode: true);
      },
    );
  }

  void _showCoverPickerModal() {
    AvatarPickerSheet.show(
      context,
      currentAvatarUrl: _customCoverUrl,
      userId: _safeCurrentUserId(),
      slot: ProfileMediaSlot.cover,
      onAvatarSelected: (url) {
        setState(() => _customCoverUrl = url.isEmpty ? null : url);
        _loadDashboardData(respectLocalMode: true);
      },
    );
  }

  void _showLocationPickerSheet() {
    DashboardLocationSheet.show(
      context,
      currentLocationZone: _currentLocationZone,
      onZoneSelected: (zone) {
        setState(() {
          _currentLocationZone = zone;
          _currentFormattedLocation = '$zone, Dhaka';
          _isGpsVerified = false;
        });
        LocationService.syncLocationToSupabase('$zone, Dhaka');
      },
      onDetectGps: _initRealTimeLocation,
    );
  }

  void _showQuickBookingSheet(
    String serviceName,
    String categoryId,
    double startingRate,
  ) {
    QuickBookingSheet.show(
      context,
      serviceName: serviceName,
      categoryId: categoryId,
      startingRate: startingRate,
      currentLocationZone: _currentLocationZone,
      currentFormattedLocation: _currentFormattedLocation,
      currentUserId: _safeCurrentUserId(),
      onBookingSuccess: () => _loadDashboardData(respectLocalMode: true),
    );
  }

  void _openSettings() {
    Navigator.pushNamed(context, AppRoutes.settings);
  }

  /// Launch Support Contact
  Future<void> _callHelpline() async {
    final hasPhone = AppConstants.supportHelpline.trim().isNotEmpty;
    final Uri supportUri = hasPhone
        ? Uri(scheme: 'tel', path: AppConstants.supportHelpline.trim())
        : Uri(
            scheme: 'mailto',
            path: AppConstants.supportEmail,
            queryParameters: {'subject': 'SKAVIA Support Request'},
          );
    try {
      if (await canLaunchUrl(supportUri)) {
        await launchUrl(supportUri);
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hasPhone
                ? pickText('Helpline: ${AppConstants.supportHelpline}', 'হেল্পলাইন: ${AppConstants.supportHelpline}')
                : pickText('Support Email: ${AppConstants.supportEmail}', 'সাপোর্ট ইমেইল: ${AppConstants.supportEmail}'),
          ),
        ),
      );
    }
  }

  Future<void> _handleViewActiveBookingOtp() async {
    final id = _activeClientBooking?['service_request_id']?.toString();
    if (id == null) return;
    await JobOtpDialog.loadAndShow(context, bookingId: id);
  }

  /// Opens the full booking: progress, price, completion code, cancel, review.
  Future<void> _openActiveBooking() async {
    final booking = _activeClientBooking;
    final id = booking?['service_request_id']?.toString();
    if (booking == null || id == null) return;
    final worker = booking['worker_profiles'];
    final workerUser = worker is Map ? worker['users'] : null;
    final scheduled = DateTime.tryParse(
      booking['scheduled_at']?.toString() ?? '',
    )?.toLocal();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingTimelineScreen(
          requestId: id,
          jobTitle: 'SKAVIA booking',
          workerName: workerUser is Map
              ? workerUser['full_name']?.toString() ?? 'Specialist'
              : 'Specialist',
          tradeTitle: worker is Map
              ? worker['title']?.toString() ?? 'Specialist'
              : 'Specialist',
          scheduledSlot: scheduled == null
              ? ''
              : Formatters.localizeDate(DateFormat('EEE, d MMM, h:mm a').format(scheduled)),
          totalPrice: (booking['agreed_price'] as num?)?.toDouble() ?? 0,
          jobOtp: '',
          address: '',
          workerPhone: workerUser is Map
              ? workerUser['phone']?.toString()
              : null,
        ),
      ),
    );
    if (mounted) await _loadDashboardData(respectLocalMode: true);
  }

  /// Keeps the home booking current while the app is open.
  void _subscribeToBookings() {
    final client = tryGetSupabaseClient();
    final uid = _safeCurrentUserId();
    if (client == null || uid == null || _bookingChannel != null) return;
    var channel = client.channel('home_bookings_$uid');
    for (final table in const ['service_requests', 'payments']) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'client_id',
          value: uid,
        ),
        callback: (_) {
          if (mounted) _loadDashboardData(respectLocalMode: true);
        },
      );
    }
    _bookingChannel = channel.subscribe();
  }

  /// The home tab carries the header inside its own branded area, so it can
  /// scroll with the page. The other tabs keep it fixed at the top.
  Widget _buildTopBar({required bool embedded}) {
    return DashboardTopAppBar(
                  embedded: embedded,
                  customAvatarUrl: _effectiveAvatarUrl,
                  userName: _effectiveUserName,
                  hasUnreadNotifications: _hasUnreadNotifications,
                  unreadNotificationCount:
                      NotificationCenterController.instance.unreadCount,
                  currentLocationZone: _currentLocationZone,
                  isLocating: _isLocating,
                  isGpsVerified: _isGpsVerified,
                  currentMode: _currentMode,
                  customerTypeLabel: _authorizedRoles.customerType,
                  authorizedModes: _authorizedModeSet,
                  onAvatarTap: () => _selectTab(4),
                  onNotificationsTap: () async {
                    await Navigator.pushNamed(
                      context,
                      AppRoutes.notificationCenter,
                    );
                    if (mounted) {
                      unawaited(
                        NotificationCenterController.instance.syncFromBackend(),
                      );
                    }
                  },
                  onLocationTap: _showLocationPickerSheet,
                  onModeSwitch: _switchMode,
                  onSetupRole: _handleSetupRole,
                );
  }

  /// Current Tab Content Router using lazy-mounted IndexedStack for 0ms smooth tab switches.
  Widget _buildCurrentTabContent() {
    final currentUser = _safeCurrentUser();
    final isWorker = _currentMode == AppRoleMode.worker;
    final isCustomer = _currentMode == AppRoleMode.customer;

    return IndexedStack(
      index: _navIndex,
      children: [
        // Tab 0: Role-scoped Home Dashboard
        RefreshIndicator(
          onRefresh: () => _loadDashboardData(respectLocalMode: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_dashboardLoadError != null)
                  Container(
                    margin: EdgeInsets.fromLTRB(
                      16,
                      MediaQuery.paddingOf(context).top + 8,
                      16,
                      12,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.errorContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.pick('Some live data failed to refresh. Pull down or retry.', 'কিছু তথ্য রিফ্রেশ করা যায়নি। নিচে টানুন অথবা আবার চেষ্টা করুন।'),
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              _loadDashboardData(respectLocalMode: true),
                          child: Text(context.pick('Retry', 'আবার চেষ্টা করুন')),
                        ),
                      ],
                    ),
                  ),
                isWorker
                    ? WorkerDashboardView(
                        topBar: _buildTopBar(embedded: true),
                        workerEarnings: _workerEarnings,
                        workerCompletedJobs: _workerCompletedJobs,
                        workerRating:
                            _workerTotalReviews > 0 ? _workerRating : 0.0,
                        isWorkerAvailable: _isWorkerAvailable,
                        locationZone: _currentLocationZone,
                        liveJobRequests: _liveJobRequests,
                        onToggleAvailability: _toggleWorkerAvailability,
                        verificationStatus: _workerVerificationStatus,
                        activeJob: _activeWorkerJob,
                      )
                    : CustomerDashboardView(
                        topBar: _buildTopBar(embedded: true),
                        searchController: _searchController,
                        currentLocationZone: _currentLocationZone,
                        userId: currentUser?.uid,
                        userIdentifier: _effectiveUserName.isNotEmpty
                            ? _effectiveUserName
                            : (currentUser?.email ?? currentUser?.phoneNumber),
                        userAvatarUrl: _effectiveAvatarUrl,
                        isEnterpriseMode:
                            _currentMode == AppRoleMode.enterprise,
                        businessStats: _businessStats,
                        activeClientBooking: _activeClientBooking,
                        onSelectServicesTab: () => _selectTab(1),
                        onOpenChat: () => _selectTab(2),
                        onOpenProjectsTab: () => _selectTab(3),
                        onViewOtp: _handleViewActiveBookingOtp,
                        onOpenBooking: _openActiveBooking,
                        onCallHelpline: _callHelpline,
                        onQuickBookService: (name, catId, rate) =>
                            _showQuickBookingSheet(name, catId, rate),
                        activeTechCount: _activeTechCount,
                        onLocationSelected: (selectedAddress) {
                          final trimmed = selectedAddress.trim();
                          if (trimmed.isEmpty) return;
                          final shortZone = trimmed.split(',').first.trim();
                          setState(() {
                            _currentLocationZone =
                                shortZone.isNotEmpty ? shortZone : trimmed;
                            _currentFormattedLocation = trimmed;
                            _isGpsVerified = false;
                          });
                        },
                        liveRequirements: _liveRequirements,
                      ),
              ],
            ),
          ),
        ),

        // Tab 1: Incoming Requests (Worker) or Category Catalog (Customer/Business)
        _visitedTabs.contains(1)
            ? (isWorker
                  ? const IncomingRequestsScreen(
                      key: ValueKey('tab1_worker'),
                      isTab: true,
                    )
                  : const CategoryCatalogScreen(
                      key: ValueKey('tab1_catalog'),
                      isTab: true,
                    ))
            : const SizedBox.shrink(),

        // Tab 2: Live Chat Inbox
        _visitedTabs.contains(2)
            ? const ChatListScreen(isTab: true)
            : const SizedBox.shrink(),

        // Tab 3: Live Feed (Customer) or Projects (Worker/Business)
        _visitedTabs.contains(3)
            ? (isCustomer
                  ? const LiveJobFeedScreen(
                      key: ValueKey('tab3_feed'),
                      isTab: true,
                    )
                  : const ProjectDashboardScreen(
                      key: ValueKey('tab3_projects'),
                      isTab: true,
                    ))
            : const SizedBox.shrink(),

        // Tab 4: Unified Profile & Settings
        _visitedTabs.contains(4)
            ? UnifiedProfileView(
                authController: _authController,
                customAvatarUrl: _effectiveAvatarUrl,
                customCoverUrl: _customCoverUrl,
                currentMode: _currentMode,
                onAvatarPick: _showAvatarPickerModal,
                onCoverPick: _showCoverPickerModal,
                onOpenSettings: _openSettings,
                onOpenProjects: () => isCustomer
                    ? Navigator.pushNamed(context, AppRoutes.projectDashboard)
                    : _selectTab(3),
                onCallHelpline: _callHelpline,
                onSwitchRole: () {
                  RoleSwitchBottomSheet.show(
                    context,
                    currentMode: _currentMode,
                    authorizedModes: _authorizedModeSet,
                    onRoleSelected: (newMode) => _switchMode(newMode),
                    onSetupRole: _handleSetupRole,
                  );
                },
                onLogout: _handleLogout,
              )
            : const SizedBox.shrink(),
      ],
    );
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
                      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => _selectTab(0),
                      const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => _selectTab(1),
                      const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => _selectTab(2),
                      const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => _selectTab(3),
                      const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => _selectTab(4),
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
                              color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
                            ),
                            Expanded(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 1200),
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
