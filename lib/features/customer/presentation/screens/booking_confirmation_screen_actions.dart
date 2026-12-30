part of 'booking_confirmation_screen.dart';

/// Choosing a time and sending the booking.
mixin _BookingConfirmationScreenStateActions
    on _BookingConfirmationScreenStateBase {
  Future<void> _resolveWorkerBranch() async {
    if (!UuidUtil.isValidUuid(widget.workerProfileId)) return;
    final client = tryGetSupabaseClient();
    if (client == null) return;
    try {
      final wp = await client
          .from('worker_profiles')
          .select('user_id, branch_id, expected_rate, branches(name)')
          .eq('worker_profile_id', widget.workerProfileId)
          .maybeSingle();
      if (!mounted || wp == null) return;
      final branch = wp['branches'] as Map<String, dynamic>?;
      final dbRate = (wp['expected_rate'] as num?)?.toDouble() ?? 0.0;
      setState(() {
        _resolvedWorkerUserId = wp['user_id']?.toString();
        _resolvedBranchId = wp['branch_id']?.toString();
        _resolvedBranchName = branch?['name']?.toString();
        if (_estimatedRate <= 0 && dbRate > 0) {
          _estimatedRate = dbRate;
        }
      });
    } catch (e) {
      debugPrint('Branch resolution lookup failed: $e');
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime.isBefore(now) ? now : _selectedDateTime,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submitBooking() async {
    if (_isSubmitting) return;
    final user = FirebaseAuth.instance.currentUser;
    final client = tryGetSupabaseClient();

    if (user == null || client == null) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please sign in to create a booking request.',
          'বুকিং করতে সাইন ইন করুন।',
        ),
      );
      return;
    }

    if (_resolvedWorkerUserId != null && _resolvedWorkerUserId == user.uid) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'You cannot book your own specialist profile.',
          'আপনি নিজের বিশেষজ্ঞ প্রোফাইল বুক করতে পারবেন না।',
        ),
      );
      return;
    }

    if (!UuidUtil.isValidUuid(widget.workerProfileId)) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Invalid specialist profile selected.',
          'বাছাই করা বিশেষজ্ঞের প্রোফাইল সঠিক নয়।',
        ),
      );
      return;
    }

    final address = _addressController.text.trim();
    if (address.isEmpty) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please enter the service address.',
          'সার্ভিসের ঠিকানা লিখুন।',
        ),
      );
      return;
    }

    if (_selectedDateTime.isBefore(
      DateTime.now().subtract(const Duration(minutes: 5)),
    )) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please select a future date and time.',
          'সামনের কোনো তারিখ ও সময় বেছে নিন।',
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final notes = _notesController.text.trim();
      final res = await client.rpc(
        'create_booking_request',
        params: {
          'p_worker_profile_id': widget.workerProfileId,
          'p_scheduled_at': _selectedDateTime.toUtc().toIso8601String(),
          'p_address': address,
          'p_notes': notes.isEmpty ? null : notes,
          'p_requirement_id': UuidUtil.isValidUuid(widget.requirementId)
              ? widget.requirementId
              : null,
          'p_branch_id': UuidUtil.isValidUuid(_resolvedBranchId)
              ? _resolvedBranchId
              : null,
          'p_estimated_price': _estimatedRate > 0 ? _estimatedRate : null,
          'p_idempotency_key': _idempotencyKey,
        },
      );

      final payload = res is Map<String, dynamic>
          ? res
          : Map<String, dynamic>.from(res as Map);
      final requestId = payload['service_request_id']?.toString() ?? '';
      final workerUserId =
          payload['worker_user_id']?.toString() ?? _resolvedWorkerUserId ?? '';
      String conversationId = payload['conversation_id']?.toString() ?? '';

      if (requestId.isEmpty) {
        throw Exception('Booking request ID was not returned by the server.');
      }

      if (!UuidUtil.isValidUuid(conversationId) && workerUserId.isNotEmpty) {
        try {
          final conv = await ChatRemoteDataSource().getOrCreateConversation(
            currentUserId: user.uid,
            otherUserId: workerUserId,
            serviceRequestId: requestId,
          );
          conversationId = conv.conversationId;
        } catch (e) {
          // The booking is already saved; only its chat is missing.
          debugPrint('Booking chat could not be opened: $e');
        }
      }

      if (!mounted) return;
      if (!UuidUtil.isValidUuid(conversationId)) {
        UiFeedbackHelper.showSuccess(
          context,
          pickText(
            'Booking request sent. Chat could not open yet; you can open it from My Bookings.',
            'বুকিংয়ের অনুরোধ পাঠানো হয়েছে। চ্যাট এখন খোলা যায়নি; আমার বুকিং থেকে খুলতে পারবেন।',
          ),
        );
        Navigator.of(context).pushReplacementNamed(AppRoutes.myBookings);
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: conversationId,
            otherParticipantName: widget.workerName,
            otherParticipantId: workerUserId,
            serviceRequestId: requestId,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Could not submit booking request. ${userErrorText(e)}',
          'বুকিংয়ের অনুরোধ পাঠানো যায়নি। ${userErrorText(e)}',
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
