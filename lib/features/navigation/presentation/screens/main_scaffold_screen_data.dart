part of 'main_scaffold_screen.dart';

/// Loads what the home tab shows and keeps it current.
mixin _MainScaffoldScreenStateData
    on _MainScaffoldScreenStateBase, _MainScaffoldScreenStateAccount {
  @override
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
}
