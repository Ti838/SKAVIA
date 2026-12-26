part of 'main_scaffold_screen.dart';

/// Who is signed in, which role they use, and signing out.
mixin _MainScaffoldScreenStateAccount on _MainScaffoldScreenStateBase {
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
        Navigator.of(context)
            .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      }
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
}
