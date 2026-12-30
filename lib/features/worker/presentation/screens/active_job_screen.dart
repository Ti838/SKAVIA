import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../../../customer/presentation/widgets/booking_schedule_card.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../data/datasources/worker_remote_datasource.dart';
import '../../domain/active_job_state.dart';
import '../widgets/active_job_action_button.dart';
import '../widgets/cancel_job_dialog.dart';
import '../widgets/active_job_client_card.dart';
import '../widgets/active_job_escrow_banner.dart';
import '../widgets/active_job_lifecycle_stepper.dart';
import '../widgets/worker_job_otp_sheet.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Screen for Workers to manage an active job in real-time, progress through phases,
/// and complete the job securely by submitting the Customer's 4-Digit secret OTP.
/// Aligned with SRS Section 3.1.H (FR-H03 - FR-H05) and Section 3.1.R.
class ActiveJobScreen extends StatefulWidget {
  final String requestId;
  final String? clientId;
  final String clientName;
  final String jobTitle;
  final String location;
  final double agreedPrice;
  final String expectedOtp;
  final String scheduledTime;
  final String serviceNotes;
  final String? clientPhone;
  final String initialStatus;

  const ActiveJobScreen({
    super.key,
    required this.requestId,
    this.clientId,
    required this.clientName,
    required this.jobTitle,
    required this.location,
    required this.agreedPrice,
    required this.expectedOtp,
    required this.scheduledTime,
    required this.serviceNotes,
    this.clientPhone,
    this.initialStatus = 'Accepted',
  });

  @override
  State<ActiveJobScreen> createState() => _ActiveJobScreenState();
}

class _ActiveJobScreenState extends State<ActiveJobScreen> {
  // 0: Accepted, 1: On The Way, 2: In Progress, 3: Completed
  int _jobPhase = 0;
  bool _isSharingArrivalGps = false;
  LocationResult? _liveLocation;

  late double _agreedPrice = widget.agreedPrice;
  String? _paymentStatus;

  /// Set when the booking was cancelled or declined while this screen was open.
  bool _isClosed = false;
  RealtimeChannel? _bookingChannel;

  /// Reads the stored booking, so reopening the screen or a change made by the
  /// customer shows the true step, price and payment.
  Future<void> _loadBooking() async {
    if (!UuidUtil.isValidUuid(widget.requestId)) return;
    final client = tryGetSupabaseClient();
    if (client == null) return;
    try {
      final row = await client
          .from('service_requests')
          .select()
          .eq('service_request_id', widget.requestId)
          .maybeSingle();
      if (row == null || !mounted) return;
      final status = row['status']?.toString() ?? '';
      final cached = LocalCacheService.instance.get(
        'active_job_phase_${widget.requestId}',
      );
      setState(() {
        _isClosed = status == 'Cancelled' || status == 'Rejected';
        _paymentStatus = row['payment_status']?.toString();
        final price = (row['agreed_price'] as num?)?.toDouble();
        if (price != null && price > 0) _agreedPrice = price;
        _jobPhase = activeJobPhase(
          status: status,
          onTheWay: row['en_route_at'] != null,
          cachedPhase: cached is int ? cached : null,
        );
      });
    } catch (e) {
      debugPrint('[ActiveJobScreen] booking load notice: $e');
    }
  }

  void _subscribeToBooking() {
    if (!UuidUtil.isValidUuid(widget.requestId)) return;
    final client = tryGetSupabaseClient();
    if (client == null) return;
    _bookingChannel = client
        .channel('active_job_${widget.requestId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'service_requests',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'service_request_id',
            value: widget.requestId,
          ),
          callback: (_) {
            if (mounted) _loadBooking();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _bookingChannel;
    if (channel != null) tryGetSupabaseClient()?.removeChannel(channel);
    LocationService.liveGpsNotifier.removeListener(_onGpsUpdate);
    if (_isSharingArrivalGps) {
      LocationService.stopLiveGpsTracking();
    }
    super.dispose();
  }

  void _onGpsUpdate() {
    final loc = LocationService.liveGpsNotifier.value;
    if (loc == null || !mounted) return;
    setState(() => _liveLocation = loc);
    if (_isSharingArrivalGps && loc.isFromGps) {
      LocationService.syncLocationToSupabase(
        loc.formattedAddress,
        latitude: loc.latitude,
        longitude: loc.longitude,
        isFromGps: true,
      );
    }
  }

  Future<void> _toggleArrivalGpsSharing() async {
    if (_isSharingArrivalGps) {
      await LocationService.stopLiveGpsTracking();
      if (mounted) setState(() => _isSharingArrivalGps = false);
      return;
    }
    final started = await LocationService.startLiveGpsTracking(
      distanceFilterMeters: 15,
    );
    if (!mounted) return;
    if (started) {
      setState(() {
        _isSharingArrivalGps = true;
        _liveLocation = LocationService.liveGpsNotifier.value ?? _liveLocation;
      });
      final initial = await LocationService.getRealTimeLocation();
      if (mounted && initial.isFromGps) {
        setState(() => _liveLocation = initial);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Enable device GPS and location permission to share live arrival.',
              'লাইভ আগমন শেয়ার করতে ডিভাইস জিপিএস ও অনুমতি চালু করুন।',
            ),
          ),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    LocationService.liveGpsNotifier.addListener(_onGpsUpdate);
    final cached = LocalCacheService.instance.get(
      'active_job_phase_${widget.requestId}',
    );
    _jobPhase = activeJobPhase(
      status: widget.initialStatus,
      onTheWay: false,
      cachedPhase: cached is int ? cached : null,
    );
    _loadBooking();
    _subscribeToBooking();
  }

  Future<bool> _persistPhase(int phase, String remoteStatus) async {
    if (UuidUtil.isValidUuid(widget.requestId)) {
      final res = await WorkerRemoteDataSource().transitionBookingStatus(
        serviceRequestId: widget.requestId,
        newStatus: remoteStatus,
      );
      if (res['success'] != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                localizedOrNull(res['error']) ??
                    pickText(
                      'Could not transition booking state.',
                      'বুকিংয়ের অবস্থা বদলানো যায়নি।',
                    ),
              ),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return false;
      }
    }

    LocalCacheService.instance.put(
      'active_job_phase_${widget.requestId}',
      phase,
    );
    return true;
  }

  /// Records that the specialist set out. This does not start the work.
  Future<bool> _markOnTheWay() async {
    if (UuidUtil.isValidUuid(widget.requestId)) {
      final res = await WorkerRemoteDataSource().markOnTheWay(widget.requestId);
      if (res['success'] != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                localizedOrNull(res['error']) ??
                    pickText(
                      'Could not update the booking.',
                      'বুকিং আপডেট করা যায়নি।',
                    ),
              ),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return false;
      }
    }
    LocalCacheService.instance.put('active_job_phase_${widget.requestId}', 1);
    return true;
  }

  Future<void> _nextPhase() async {
    if (_jobPhase == 0) {
      final ok = await _markOnTheWay();
      if (!ok || !mounted) return;
      setState(() => _jobPhase = 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Status updated: Heading to customer location',
              'অবস্থা আপডেট: গ্রাহকের ঠিকানায় যাচ্ছেন',
            ),
          ),
        ),
      );
    } else if (_jobPhase == 1) {
      final ok = await _persistPhase(2, 'In Progress');
      if (!ok || !mounted) return;
      setState(() => _jobPhase = 2);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Status updated: Arrived at site & Work in progress',
              'অবস্থা আপডেট: পৌঁছেছেন ও কাজ চলছে',
            ),
          ),
        ),
      );
    } else if (_jobPhase == 2) {
      _showOtpModal();
    }
  }

  void _showOtpModal() {
    WorkerJobOtpSheet.show(
      context,
      serviceRequestId: widget.requestId,
      expectedOtp: widget.expectedOtp,
      onOtpVerified: () async {
        if (_isSharingArrivalGps) {
          await LocationService.stopLiveGpsTracking();
        }
        setState(() {
          _jobPhase = 3;
          _isSharingArrivalGps = false;
        });
        if (!UuidUtil.isValidUuid(widget.requestId)) {
          await _persistPhase(3, 'Completed');
        } else {
          LocalCacheService.instance.put(
            'active_job_phase_${widget.requestId}',
            3,
          );
        }
        if (mounted) _showSuccessCelebration();
      },
    );
  }

  void _showSuccessCelebration() {
    final share = Formatters.formatCurrency(workerShare(_agreedPrice));
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final successMarkColor = context.isDarkMode
        ? tokens.canvasBg
        : Colors.white;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        backgroundColor: tokens.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: tokens.success.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_rounded,
                color: successMarkColor,
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              pickText('Job Completed Successfully', 'কাজ সফলভাবে শেষ হয়েছে'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              pickText(
                'The job is verified as complete. Your share is $share.',
                'কাজ শেষ হওয়া যাচাই হয়েছে। আপনার অংশ $share।',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: tokens.secondaryText),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.brandAccent,
                  foregroundColor: tokens.onBrandAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(pickText('Back to Dashboard', 'ড্যাশবোর্ডে ফিরুন')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          context.pick('Current job', 'চলমান কাজ'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_jobPhase < 3)
            IconButton(
              icon: const Icon(Icons.report_problem_outlined),
              tooltip: context.pick('Report Issue / Escalate', 'সমস্যা জানান'),
              onPressed: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.submitComplaint,
                  arguments: {
                    if (UuidUtil.isValidUuid(widget.requestId))
                      'serviceRequestId': widget.requestId,
                    'subject': 'Job Dispatch Issue: ${widget.jobTitle}',
                  },
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          ActiveJobEscrowBanner(
            agreedPrice: _agreedPrice,
            paymentStatus: _paymentStatus,
          ),
          const SizedBox(height: AppDimensions.paddingSmall),

          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: tokens.sheetBg,
                borderRadius: AppDimensions.roundedSheetTop,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.paddingLarge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookingScheduleCard(bookingId: widget.requestId),
                    const SizedBox(height: 12),
                    if (_jobPhase == 1 || _jobPhase == 2) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: tokens.cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _isSharingArrivalGps
                                ? tokens.success
                                : tokens.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _isSharingArrivalGps
                                      ? Icons.my_location_rounded
                                      : Icons.gps_fixed_rounded,
                                  size: 18,
                                  color: _isSharingArrivalGps
                                      ? tokens.success
                                      : tokens.brandAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _isSharingArrivalGps
                                        ? context.pick(
                                            'Live Arrival GPS Active',
                                            'লাইভ আগমন জিপিএস চালু',
                                          )
                                        : context.pick(
                                            'Share Live Arrival GPS',
                                            'লাইভ আগমন জিপিএস শেয়ার করুন',
                                          ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Switch.adaptive(
                                  value: _isSharingArrivalGps,
                                  onChanged: (_) => _toggleArrivalGpsSharing(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isSharingArrivalGps
                                  ? LocationService.formatGpsStatusLabel(
                                      _liveLocation,
                                      isBn: context.isBengali,
                                    )
                                  : context.pick(
                                      'Opt-in only. Stops automatically when the job is completed.',
                                      'আপনার সম্মতিতে শেয়ার হবে। কাজ শেষ হলে স্বয়ংক্রিয়ভাবে বন্ধ হবে।',
                                    ),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: tokens.secondaryText),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    ActiveJobClientCard(
                      jobTitle: widget.jobTitle,
                      clientName: widget.clientName,
                      location: widget.location,
                      onCallClient: () async {
                        var phone = widget.clientPhone?.trim() ?? '';
                        if (phone.isEmpty &&
                            UuidUtil.isValidUuid(widget.requestId)) {
                          phone =
                              await DashboardRepository()
                                  .getBookingContactPhone(
                                    widget.requestId,
                                    otherPartyId: widget.clientId,
                                  ) ??
                              '';
                        }
                        if (!context.mounted) return;
                        if (phone.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.pick(
                                  'This client has no phone number. Send a message instead.',
                                  'এই গ্রাহকের ফোন নম্বর নেই। মেসেজ পাঠান।',
                                ),
                              ),
                            ),
                          );
                          return;
                        }
                        final uri = Uri.parse('tel:$phone');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        } else if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.pick(
                                  'Dialer unavailable. Dial $phone directly.',
                                  'ফোন অ্যাপ খোলা যায়নি। সরাসরি $phone নম্বরে কল করুন।',
                                ),
                              ),
                            ),
                          );
                        }
                      },
                      onChatClient: () async {
                        String? currentUid;
                        try {
                          currentUid = FirebaseAuth.instance.currentUser?.uid;
                        } catch (_) {}
                        var resolvedClientId = widget.clientId?.trim();
                        if ((resolvedClientId == null ||
                                resolvedClientId.isEmpty) &&
                            UuidUtil.isValidUuid(widget.requestId)) {
                          final client = tryGetSupabaseClient();
                          if (client != null) {
                            try {
                              final row = await client
                                  .from('service_requests')
                                  .select('client_id')
                                  .eq('service_request_id', widget.requestId)
                                  .maybeSingle();
                              resolvedClientId = row?['client_id']?.toString();
                            } catch (_) {}
                          }
                        }

                        if (!context.mounted) return;
                        if (currentUid != null &&
                            currentUid.isNotEmpty &&
                            resolvedClientId != null &&
                            resolvedClientId.isNotEmpty) {
                          final conv = await ChatRemoteDataSource()
                              .getOrCreateConversation(
                                currentUserId: currentUid,
                                otherUserId: resolvedClientId,
                                serviceRequestId:
                                    UuidUtil.isValidUuid(widget.requestId)
                                    ? widget.requestId
                                    : null,
                              );
                          if (!context.mounted) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatRoomScreen(
                                conversationId: conv.conversationId,
                                otherParticipantName: widget.clientName,
                                otherParticipantId: resolvedClientId!,
                              ),
                            ),
                          );
                          return;
                        }

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.pick(
                                'Client chat requires a verified signed-in session.',
                                'গ্রাহকের সঙ্গে চ্যাট করতে সাইন ইন থাকতে হবে।',
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    ActiveJobLifecycleStepper(currentPhase: _jobPhase),

                    const SizedBox(height: AppDimensions.paddingXLarge),

                    if (_isClosed)
                      Text(
                        context.pick(
                          'This booking was cancelled.',
                          'এই বুকিং বাতিল হয়েছে।',
                        ),
                        style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else
                      ActiveJobActionButton(
                        jobPhase: _jobPhase,
                        onNextPhase: _nextPhase,
                      ),

                    // Work that has started is settled by a complaint instead.
                    if (!_isClosed && _jobPhase < 2)
                      Center(
                        child: TextButton(
                          onPressed: () async {
                            if (await confirmAndCancelJob(
                              context,
                              widget.requestId,
                            )) {
                              await _loadBooking();
                            }
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.error,
                          ),
                          child: Text(
                            context.pick('Cancel this job', 'কাজটি বাতিল করুন'),
                          ),
                        ),
                      ),

                    const SizedBox(height: AppDimensions.paddingLarge),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
