part of 'main_scaffold_screen.dart';

/// What the buttons of the home tab and header open.
mixin _MainScaffoldScreenStateActions
    on
        _MainScaffoldScreenStateBase,
        _MainScaffoldScreenStateAccount,
        _MainScaffoldScreenStateData {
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
    double startingRate, {
    String? workerProfileId,
  }) {
    QuickBookingSheet.show(
      context,
      serviceName: serviceName,
      categoryId: categoryId,
      startingRate: startingRate,
      currentLocationZone: _currentLocationZone,
      currentFormattedLocation: _currentFormattedLocation,
      currentUserId: _safeCurrentUserId(),
      onBookingSuccess: () => _loadDashboardData(respectLocalMode: true),
      workerProfileId: workerProfileId,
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
                ? pickText(
                    'Helpline: ${AppConstants.supportHelpline}',
                    'হেল্পলাইন: ${AppConstants.supportHelpline}',
                  )
                : pickText(
                    'Support Email: ${AppConstants.supportEmail}',
                    'সাপোর্ট ইমেইল: ${AppConstants.supportEmail}',
                  ),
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
              : Formatters.localizeDate(
                  DateFormat('EEE, d MMM, h:mm a').format(scheduled),
                ),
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
}
