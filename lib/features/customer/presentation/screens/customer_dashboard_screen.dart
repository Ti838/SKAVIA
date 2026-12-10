import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/utils/job_otp_util.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/dialogs/notification_permission_sheet.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../data/models/requirement_model.dart';
import '../widgets/customer_dashboard_view.dart';
import '../widgets/job_otp_dialog.dart';
import '../widgets/quick_booking_sheet.dart';

/// Full screen wrapper for Customer Dashboard when accessed directly or via deep link.
class CustomerDashboardScreen extends StatefulWidget {
  const CustomerDashboardScreen({super.key});

  @override
  State<CustomerDashboardScreen> createState() =>
      _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState extends State<CustomerDashboardScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final AuthController _authController = AuthController();
  final DashboardRepository _dashboardRepository = DashboardRepository();

  Timer? _permissionTimer;
  Timer? _refreshTimer;
  RealtimeChannel? _bookingChannel;
  String _currentZone = 'Dhanmondi';
  Map<String, dynamic>? _activeClientBooking;
  List<JobRequirementItem> _liveRequirements = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocation();
    _loadDashboard();
    _subscribeToBookingUpdates();
    _startDashboardRefresh();
    _scheduleNotificationPermissionCheck();
  }

  void _startDashboardRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _loadDashboard();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadDashboard();
      _startDashboardRefresh();
    } else {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  void _subscribeToBookingUpdates() {
    final client = tryGetSupabaseClient();
    final userId = _safeCurrentUser()?.uid?.toString() ?? '';
    if (client == null || userId.isEmpty) return;
    _bookingChannel = client
        .channel('customer_dashboard_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'service_requests',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'client_id',
            value: userId,
          ),
          callback: (_) => _loadDashboard(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'payments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'client_id',
            value: userId,
          ),
          callback: (_) => _loadDashboard(),
        )
        .subscribe();
  }

  void _scheduleNotificationPermissionCheck() {
    _permissionTimer?.cancel();
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _bookingChannel?.unsubscribe();
    _permissionTimer = Timer(const Duration(milliseconds: 1500), () async {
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
  void dispose() {
    _permissionTimer?.cancel();
    _authController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  dynamic _safeCurrentUser() {
    try {
      return _authController.user;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadLocation() async {
    try {
      final loc = await LocationService.getRealTimeLocation();
      if (mounted) {
        setState(() => _currentZone = loc.zone);
      }
    } catch (_) {}
  }

  Future<void> _loadDashboard() async {
    final user = _safeCurrentUser();
    try {
      final liveReqs = await _dashboardRepository.getOpenRequirements();
      Map<String, dynamic>? booking;
      if (user != null) {
        booking = await _dashboardRepository.getActiveClientBooking(user.uid);
      }
      if (mounted) {
        setState(() {
          _liveRequirements = liveReqs;
          _activeClientBooking = booking;
        });
      }
    } catch (_) {}
  }

  Future<void> _callHelpline() async {
    final hasPhone = AppConstants.supportHelpline.trim().isNotEmpty;
    final uri = hasPhone
        ? Uri(scheme: 'tel', path: AppConstants.supportHelpline.trim())
        : Uri(
            scheme: 'mailto',
            path: AppConstants.supportEmail,
            queryParameters: {'subject': 'SKAVIA Urgent Dispatch Help'},
          );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hasPhone
                ? 'Helpline: ${AppConstants.supportHelpline}'
                : 'Support Desk: ${AppConstants.supportEmail}',
          ),
        ),
      );
    }
  }

  Future<void> _handleViewOtp() async {
    final booking = _activeClientBooking;
    if (booking == null) return;
    final id = booking['service_request_id']?.toString() ?? 'REQ';
    var otp = JobOtpUtil.extractOtp(
      booking['service_notes']?.toString(),
      fallbackRequestId: id,
    );
    final client = tryGetSupabaseClient();
    if (client != null && UuidUtil.isValidUuid(id)) {
      try {
        final raw = await client.rpc(
          'get_client_job_otp',
          params: {'p_service_request_id': id},
        );
        if (raw is Map && raw['success'] == true && raw['otp'] != null) {
          otp = raw['otp'].toString();
        }
      } catch (_) {}
    }
    if (!mounted) return;
    JobOtpDialog.show(context, bookingId: id, otpCode: otp);
  }

  @override
  Widget build(BuildContext context) {
    final user = _safeCurrentUser();
    final identifier =
        user?.email ??
        user?.phoneNumber ??
        user?.displayName ??
        'Valued Client';

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text(
          'SKAVIA Discovery',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.post_add_rounded),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.postRequirement),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: CustomerDashboardView(
          searchController: _searchController,
          currentLocationZone: _currentZone,
          userIdentifier: identifier,
          activeClientBooking: _activeClientBooking,
          onSelectServicesTab: () =>
              Navigator.pushNamed(context, AppRoutes.categoryCatalog),
          onOpenChat: () => Navigator.pushNamed(context, AppRoutes.chatList),
          onViewOtp: _handleViewOtp,
          onCallHelpline: _callHelpline,
          onQuickBookService: (serviceName, categoryId, startingRate) {
            QuickBookingSheet.show(
              context,
              serviceName: serviceName,
              categoryId: categoryId,
              startingRate: startingRate,
              currentLocationZone: _currentZone,
              currentFormattedLocation: '$_currentZone, Dhaka',
              currentUserId: user?.uid,
              onBookingSuccess: _loadDashboard,
            );
          },
          liveRequirements: _liveRequirements,
        ),
      ),
    );
  }
}
