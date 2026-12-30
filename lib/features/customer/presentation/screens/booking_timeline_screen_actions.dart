part of 'booking_timeline_screen.dart';

/// Loading the booking, cancelling it, refunds and moving it on.
mixin _BookingTimelineScreenStateActions on _BookingTimelineScreenStateBase {
  Future<void> _loadInitialRequestState() async {
    if (!UuidUtil.isValidUuid(widget.requestId)) return;
    final client = tryGetSupabaseClient();
    if (client == null) return;
    try {
      final row = await client
          .from(DatabaseTables.serviceRequests)
          .select('status, worker_profile_id, cancellation_reason, en_route_at')
          .eq('service_request_id', widget.requestId)
          .maybeSingle();
      String? fetchedOtp;
      if (_displayOtp.trim().isEmpty || _displayOtp.trim() == '----') {
        try {
          final otpRes = await client.rpc(
            'get_client_job_otp',
            params: {'p_service_request_id': widget.requestId},
          );
          if (otpRes is Map &&
              otpRes['success'] == true &&
              otpRes['otp'] != null) {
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
        final summary = await BookingQuoteRemoteDataSource().getBookingSummary(
          widget.requestId,
        );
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
          _isOnTheWay = row['en_route_at'] != null;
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
    final hasRefund =
        result['refund_id'] != null || _refundInfo?['refund_id'] != null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasRefund
              ? pickText(
                  'Booking cancelled & refund request queued for review.',
                  'বুকিং বাতিল হয়েছে এবং রিফান্ডের অনুরোধ পর্যালোচনায় আছে।',
                )
              : pickText(
                  'Booking cancelled successfully.',
                  'বুকিং বাতিল হয়েছে।',
                ),
        ),
      ),
    );
  }

  Future<void> _submitRefundRequest() async {
    setState(() => _isUpdating = true);
    final res = await _customerRemote.requestBookingRefund(
      serviceRequestId: widget.requestId,
      reason:
          _cancellationReason ?? 'Customer requested refund after cancellation',
    );
    if (!mounted) return;
    setState(() => _isUpdating = false);
    if (res['success'] == true) {
      await _loadInitialRequestState();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Refund request submitted successfully.',
              'রিফান্ডের অনুরোধ জমা হয়েছে।',
            ),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedOrNull(res['error']) ??
                pickText(
                  'Could not submit refund request.',
                  'রিফান্ডের অনুরোধ জমা দেওয়া যায়নি।',
                ),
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
            ? pickText(
                'Share the 4-digit OTP with your specialist when the work is finished.',
                'কাজ শেষ হয়েছে কি না দেখে নেওয়ার পরই ৪-সংখ্যার কোডটি বিশেষজ্ঞকে দিন।',
              )
            : pickText(
                'Live status synced. Your specialist will update progress upon arrival.',
                'সর্বশেষ অবস্থা আনা হয়েছে। বিশেষজ্ঞ পৌঁছালে অগ্রগতি আপডেট করবেন।',
              );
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
}
