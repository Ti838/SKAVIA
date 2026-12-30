part of 'main_scaffold_screen.dart';

/// The header and the content of each tab.
mixin _MainScaffoldScreenStateTabs
    on
        _MainScaffoldScreenStateBase,
        _MainScaffoldScreenStateAccount,
        _MainScaffoldScreenStateData,
        _MainScaffoldScreenStateActions {
  void _selectTab(int index) {
    setState(() {
      _visitedTabs.add(index);
      _navIndex = index;
    });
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
        await Navigator.pushNamed(context, AppRoutes.notificationCenter);
        if (mounted) {
          unawaited(NotificationCenterController.instance.syncFromBackend());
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
        _StatusBarCover(
          child: RefreshIndicator(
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
                        color: Theme.of(context).colorScheme.errorContainer
                            .withValues(alpha: 0.55),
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
                              context.pick(
                                'Some live data failed to refresh. Pull down or retry.',
                                'কিছু তথ্য রিফ্রেশ করা যায়নি। নিচে টানুন অথবা আবার চেষ্টা করুন।',
                              ),
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                _loadDashboardData(respectLocalMode: true),
                            child: Text(
                              context.pick('Retry', 'আবার চেষ্টা করুন'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  isWorker
                      ? WorkerDashboardView(
                          topBar: _buildTopBar(embedded: true),
                          workerEarnings: _workerEarnings,
                          workerCompletedJobs: _workerCompletedJobs,
                          workerRating: _workerTotalReviews > 0
                              ? _workerRating
                              : 0.0,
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
                              : (currentUser?.email ??
                                    currentUser?.phoneNumber),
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
                          onBookTechnician: (tech) => _showQuickBookingSheet(
                            tech.trade,
                            CategoryResolver.categorySlugFromTrade(tech.trade),
                            tech.startingRate,
                            workerProfileId: tech.id,
                          ),
                          activeTechCount: _activeTechCount,
                          onLocationSelected: (selectedAddress) {
                            final trimmed = selectedAddress.trim();
                            if (trimmed.isEmpty) return;
                            final shortZone = trimmed.split(',').first.trim();
                            setState(() {
                              _currentLocationZone = shortZone.isNotEmpty
                                  ? shortZone
                                  : trimmed;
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
                  : ProjectDashboardScreen(
                      key: ValueKey(
                        'tab3_projects_${isWorker ? 'worker' : 'owner'}',
                      ),
                      isTab: true,
                      isWorkerMode: isWorker,
                      isActive: _navIndex == 3,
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
}

/// A brand-colored strip behind the status bar, above the scrolling home page.
class _StatusBarCover extends StatelessWidget {
  final Widget child;

  const _StatusBarCover({required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: MediaQuery.paddingOf(context).top,
          child: const IgnorePointer(
            child: BrandSurface(
              borderRadius: BorderRadius.zero,
              child: SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }
}
