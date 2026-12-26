import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/datasources/customer_remote_datasource.dart';
import '../widgets/booking_timeline_step.dart';
import '../widgets/booking_schedule_card.dart';
import '../widgets/cancel_booking_sheet.dart';
import '../widgets/job_otp_banner_card.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/utils/formatters.dart';
import '../../../billing/presentation/screens/checkout_escrow_screen.dart';
import '../../../chat/data/datasources/booking_quote_remote_datasource.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../chat/data/models/booking_quote_model.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../widgets/timeline_worker_card.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Live booking timeline screen showing real-time service lifecycle and anti-fraud Job OTP.
/// Aligned with SRS Section 3.1.E (FR-H03 - FR-H05) and Section 3.1.Q.
class BookingTimelineScreen extends StatefulWidget {
  final String requestId;
  final String jobTitle;
  final String workerName;
  final String tradeTitle;
  final String scheduledSlot;
  final double totalPrice;
  final String jobOtp;
  final String address;
  final String? workerPhone;
  final String? workerProfileId;

  const BookingTimelineScreen({
    super.key,
    required this.requestId,
    required this.jobTitle,
    required this.workerName,
    required this.tradeTitle,
    required this.scheduledSlot,
    required this.totalPrice,
    required this.jobOtp,
    required this.address,
    this.workerPhone,
    this.workerProfileId,
  });

  @override
  State<BookingTimelineScreen> createState() => _BookingTimelineScreenState();
}

class _BookingTimelineScreenState extends State<BookingTimelineScreen> {
  // Current active step in lifecycle: 0 = Requested, 1 = Accepted, 2 = In Progress, 3 = Completed
  // A real booking starts at 0 until its status loads, so it is never shown as
  // accepted before the specialist accepts it.
  late int _currentStep = UuidUtil.isValidUuid(widget.requestId) ? 0 : 1;
  String? _resolvedWorkerProfileId;
  String? _workerUserId;
  String? _conversationId;
  BookingNegotiationSummary? _negotiationSummary;
  late String _displayOtp;
  bool _isUpdating = false;
  bool _isCancelled = false;
  bool _isRejected = false;
  String? _cancellationReason;
  Map<String, dynamic>? _refundInfo;
  final _customerRemote = CustomerRemoteDataSource();
  late String _slot = widget.scheduledSlot;

  @override
  void initState() {
    super.initState();
    _resolvedWorkerProfileId = widget.workerProfileId;
    _displayOtp = widget.jobOtp;
    _loadInitialRequestState();
  }

  Future<void> _loadInitialRequestState() async {
    if (!UuidUtil.isValidUuid(widget.requestId)) return;
    final client = tryGetSupabaseClient();
    if (client == null) return;
    try {
      final row = await client
          .from(DatabaseTables.serviceRequests)
          .select('status, worker_profile_id, cancellation_reason')
          .eq('service_request_id', widget.requestId)
          .maybeSingle();
      String? fetchedOtp;
      if (_displayOtp.trim().isEmpty || _displayOtp.trim() == '----') {
        try {
          final otpRes = await client.rpc(
            'get_client_job_otp',
            params: {'p_service_request_id': widget.requestId},
          );
          if (otpRes is Map && otpRes['success'] == true && otpRes['otp'] != null) {
            fetchedOtp = otpRes['otp'].toString();
          }
        } catch (_) {}
      }
      final refund = await _customerRemote.getRefundStatusForBooking(
        widget.requestId,
      );
      if (row != null && mounted) {
        final statusStr = (row['status']?.toString() ?? '').toLowerCase();
        final wpId = row['worker_profile_id']?.toString();
      final summary = await BookingQuoteRemoteDataSource().getBookingSummary(widget.requestId);
      String? resolvedWorkerUid = summary?.workerUserId;
      if ((resolvedWorkerUid == null || resolvedWorkerUid.isEmpty) &&
          UuidUtil.isValidUuid(wpId)) {
        final wp = await client
            .from('worker_profiles')
            .select('user_id')
            .eq('worker_profile_id', wpId!)
            .maybeSingle();
        resolvedWorkerUid = wp?['user_id']?.toString();
      }
      final convRow = await client
          .from('conversations')
          .select('conversation_id')
          .eq('service_request_id', widget.requestId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      final resolvedConvId = convRow?['conversation_id']?.toString();
      if (mounted) {
        setState(() {
          _negotiationSummary = summary;
          _workerUserId = resolvedWorkerUid;
          _conversationId = resolvedConvId;
        });
      }
        setState(() {
          if (fetchedOtp != null && fetchedOtp.isNotEmpty) {
            _displayOtp = fetchedOtp;
          }
          if (wpId != null && wpId.isNotEmpty) {
            _resolvedWorkerProfileId = wpId;
          }
          _refundInfo = refund;
          _cancellationReason = row['cancellation_reason']?.toString();
          _isCancelled = statusStr == 'cancelled' || statusStr == 'canceled';
          _isRejected = statusStr == 'rejected';
          if (statusStr == 'completed') {
            _currentStep = 3;
          } else if (statusStr == 'in progress') {
            _currentStep = 2;
          } else if (statusStr == 'accepted') {
            _currentStep = 1;
          } else if (statusStr == 'requested') {
            _currentStep = 0;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _openCancellationSheet() async {
    final result = await CancelBookingSheet.show(
      context,
      serviceRequestId: widget.requestId,
    );
    if (!mounted || result == null) return;

    setState(() {
      _isCancelled = true;
      _cancellationReason = result['reason']?.toString();
      if (result['refund_id'] != null) {
        _refundInfo = {
          'refund_id': result['refund_id'],
          'status': 'Requested',
          'refund_amount': widget.totalPrice,
        };
      }
    });
    await _loadInitialRequestState();
    if (!mounted) return;
    final hasRefund = result['refund_id'] != null || _refundInfo?['refund_id'] != null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasRefund
              ? pickText('Booking cancelled & refund request queued for review.', 'বুকিং বাতিল হয়েছে এবং রিফান্ডের অনুরোধ পর্যালোচনায় আছে।')
              : pickText('Booking cancelled successfully.', 'বুকিং বাতিল হয়েছে।'),
        ),
      ),
    );
  }

  Future<void> _submitRefundRequest() async {
    setState(() => _isUpdating = true);
    final res = await _customerRemote.requestBookingRefund(
      serviceRequestId: widget.requestId,
      reason: _cancellationReason ?? 'Customer requested refund after cancellation',
    );
    if (!mounted) return;
    setState(() => _isUpdating = false);
    if (res['success'] == true) {
      await _loadInitialRequestState();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pickText('Refund request submitted successfully.', 'রিফান্ডের অনুরোধ জমা হয়েছে।'))),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedOrNull(res['error']) ?? pickText('Could not submit refund request.', 'রিফান্ডের অনুরোধ জমা দেওয়া যায়নি।'),
          ),
        ),
      );
    }
  }

  Future<void> _advanceStep() async {
    if (_currentStep >= 3 || _isUpdating) return;

    // For live Supabase requests, lifecycle transitions (Accepted, In Progress,
    // Completed with 4-digit OTP) are controlled by the assigned specialist and
    // server state. Customers refresh live status rather than mutating worker states.
    if (UuidUtil.isValidUuid(widget.requestId)) {
      setState(() => _isUpdating = true);
      await _loadInitialRequestState();
      if (mounted) {
        setState(() => _isUpdating = false);
        final message = _currentStep >= 2
            ? pickText('Share the 4-digit OTP with your specialist when the work is finished.', 'কাজ শেষ হয়েছে কি না দেখে নেওয়ার পরই ৪-সংখ্যার কোডটি বিশেষজ্ঞকে দিন।')
            : pickText('Live status synced. Your specialist will update progress upon arrival.', 'সর্বশেষ অবস্থা আনা হয়েছে। বিশেষজ্ঞ পৌঁছালে অগ্রগতি আপডেট করবেন।');
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }

    final nextStep = _currentStep + 1;
    if (mounted) {
      setState(() {
        _currentStep = nextStep;
        _isUpdating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, size: 24),
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
        ),
        title: Text(
          isBn ? 'বুকিংয়ের অবস্থা' : 'Booking status',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          // Header Job OTP Security Card
          JobOtpBannerCard(jobOtp: _displayOtp),
          const SizedBox(height: AppDimensions.paddingSmall),

          // Main 32dp Curved Content Sheet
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
                    // Worker Summary Card
                    TimelineWorkerCard(
                      workerName: widget.workerName,
                      tradeTitle: widget.tradeTitle,
                      requestId: widget.requestId,
                      workerPhone: widget.workerPhone,
                    ),
                    const SizedBox(height: 12),
                    if (!_isCancelled && !_isRejected) ...[
                      BookingScheduleCard(
                        bookingId: widget.requestId,
                        onTimeText: (text) => setState(() => _slot = text),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!_isCancelled && !_isRejected && UuidUtil.isValidUuid(widget.requestId)) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
                                final wUid = _workerUserId ?? '';
                                var convId = _conversationId ?? '';
                                if (!UuidUtil.isValidUuid(convId) &&
                                    uid.isNotEmpty &&
                                    wUid.isNotEmpty) {
                                  try {
                                    final conv = await ChatRemoteDataSource()
                                        .getOrCreateConversation(
                                      currentUserId: uid,
                                      otherUserId: wUid,
                                      serviceRequestId: widget.requestId,
                                    );
                                    convId = conv.conversationId;
                                  } catch (_) {}
                                }
                                if (!context.mounted) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ChatRoomScreen(
                                      conversationId: convId,
                                      otherParticipantName: widget.workerName,
                                      otherParticipantId: wUid,
                                      serviceRequestId: widget.requestId,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                              label: Text(isBn ? 'চ্যাট খুলুন' : 'Open Booking Chat'),
                            ),
                          ),
                          if (_negotiationSummary?.canActivatePayment == true) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final agreed = _negotiationSummary!.agreedPrice;
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => CheckoutEscrowScreen(
                                        title: widget.tradeTitle,
                                        amount: agreed,
                                        serviceRequestId: widget.requestId,
                                        workerProfileId: _resolvedWorkerProfileId,
                                        specialistName: widget.workerName,
                                        location: widget.address,
                                      ),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.success,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                                label: Text(
                                  context.pick('Pay ${Formatters.formatCurrency(_negotiationSummary!.agreedPrice)}', '${Formatters.formatCurrency(_negotiationSummary!.agreedPrice)} পরিশোধ করুন'),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Tracking Stepper
                    Text(
                      isBn ? 'অগ্রগতি' : 'Progress',
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.paddingMedium),

                    BookingTimelineStep(
                      stepIndex: 0,
                      currentStep: _currentStep,
                      title: isBn ? 'অনুরোধ পাঠানো হয়েছে' : 'Request sent',
                      subtitle: _slot.isEmpty
                          ? (isBn ? 'সময় চ্যাটে ঠিক করুন' : 'Agree a time in chat')
                          : (isBn
                                ? 'সময়: $_slot'
                                : 'Scheduled for $_slot'),
                      icon: Icons.send_rounded,
                    ),
                    BookingTimelineStep(
                      stepIndex: 1,
                      currentStep: _currentStep,
                      title: isBn ? 'গৃহীত হয়েছে' : 'Accepted',
                      subtitle: isBn
                          ? '${widget.workerName} আপনার বুকিং নিয়েছেন'
                          : '${widget.workerName} accepted your booking',
                      icon: Icons.check_circle_rounded,
                    ),
                    BookingTimelineStep(
                      stepIndex: 2,
                      currentStep: _currentStep,
                      title: isBn ? 'কাজ চলছে' : 'Work in progress',
                      subtitle: widget.address.isEmpty
                          ? (isBn ? 'আপনার ঠিকানায়' : 'At your address')
                          : (isBn
                                ? 'ঠিকানা: ${widget.address}'
                                : 'At ${widget.address}'),
                      icon: Icons.handyman_rounded,
                    ),
                    BookingTimelineStep(
                      stepIndex: 3,
                      currentStep: _currentStep,
                      title: isBn ? 'কাজ শেষ' : 'Completed',
                      subtitle: isBn ? 'কোড নিশ্চিত, পেমেন্ট ছাড় হয়েছে' : 'Code confirmed and payment released',
                      icon: Icons.task_alt_rounded,
                      isLast: true,
                    ),

                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Security notice
                    Container(
                      padding: const EdgeInsets.all(
                        AppDimensions.paddingMedium,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.softPeachBg,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusMedium,
                        ),
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: AppColors.accentCoral,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isBn ? 'কাজ দেখে নেওয়ার পরই কোডটি দিন। কোড দিলে পেমেন্ট ছাড় হয়।' : 'Share your code only after you have checked the finished work. Sharing it releases the payment.',
                              style: AppTypography.caption.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Cancellation / Refund Status Banner
                    if (_isCancelled || _isRejected || _refundInfo?['refund_id'] != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: colorScheme.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isRejected
                                  ? isBn ? 'বিশেষজ্ঞ বুকিং নেননি' : 'Booking Declined by Specialist'
                                  : isBn ? 'বুকিং বাতিল হয়েছে' : 'Booking Cancelled',
                              style: AppTypography.titleSmall.copyWith(
                                color: colorScheme.error,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if ((_cancellationReason ?? '').isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                context.pick('Reason: $_cancellationReason', 'কারণ: $_cancellationReason'),
                                style: AppTypography.caption.copyWith(
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ],
                            if (_refundInfo?['refund_id'] != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                context.pick('Refund Status: ${_refundInfo!['status']} · ৳${((_refundInfo!['refund_amount'] as num?)?.toDouble() ?? widget.totalPrice).toStringAsFixed(0)}', 'রিফান্ডের অবস্থা: ${localizedText((_refundInfo!['status']).toString())} · ৳${Formatters.toBengaliDigits(((_refundInfo!['refund_amount'] as num?)?.toDouble() ?? widget.totalPrice).toStringAsFixed(0))}'),
                                style: AppTypography.caption.copyWith(
                                  color: tokens.success,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ] else if ((_refundInfo?['payment_status'] == 'EscrowHeld' ||
                                    _refundInfo?['payment_status'] == 'Completed') &&
                                _refundInfo?['gateway_name'] != 'Cash on Completion') ...[
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: _isUpdating
                                    ? null
                                    : _submitRefundRequest,
                                child: Text(isBn ? 'রিফান্ডের অনুরোধ করুন' : 'Submit Refund Request'),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppDimensions.paddingLarge),
                    ],

                    // Real-Time Progression Action (Updates active service lifecycle)
                    if (!_isCancelled && !_isRejected && _currentStep < 3) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _isUpdating ? null : _advanceStep,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: tokens.brandAccent,
                              width: 1.5,
                            ),
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusMd,
                              ),
                            ),
                          ),
                          child: _isUpdating
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: tokens.brandAccent,
                                  ),
                                )
                              : Text(
                                  isBn ? 'আপডেট দেখুন' : 'Refresh status',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.button.copyWith(
                                    color: tokens.brandAccent,
                                  ),
                                ),
                        ),
                      ),
                      if (_currentStep <= 1) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: _isUpdating
                                ? null
                                : _openCancellationSheet,
                            child: Text(
                              isBn ? 'বুকিং বাতিল করুন' : 'Cancel Booking',
                              style: AppTypography.button.copyWith(
                                color: colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],

                    if (_currentStep == 3) ...[
                      SizedBox(
                        width: double.infinity,
                        child: AppButton(
                          text: isBn ? 'রেটিং ও রিভিউ দিন' : 'Rate & Review Specialist',
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              AppRoutes.submitReview,
                              arguments: {
                                'workerProfileId':
                                    _resolvedWorkerProfileId ?? '',
                                'workerName': widget.workerName,
                                'serviceRequestId': widget.requestId,
                              },
                            );
                          },
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.submitComplaint,
                            arguments: {
                              if (UuidUtil.isValidUuid(widget.requestId))
                                'serviceRequestId': widget.requestId,
                            },
                          );
                        },
                        icon: const Icon(
                          Icons.report_problem_outlined,
                          size: 18,
                        ),
                        label: Text(isBn ? 'সমস্যা জানান' : 'Report Issue / File Dispute'),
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
