part of 'chat_room_screen.dart';

/// Finds the conversation and the booking it belongs to.
mixin _ChatRoomScreenStateConversation on _ChatRoomScreenStateBase {
  Future<void> _loadBlocked() async {
    try {
      final blocked = await _blocks.isBlocked(widget.otherParticipantId.trim());
      if (mounted) setState(() => _isBlocked = blocked);
    } catch (_) {}
  }

  Future<void> _setBlocked(bool blocked) async {
    if (blocked) {
      final confirmed = await ConfirmationDialog.show(
        context,
        title: pickText('Block this person?', 'এই ব্যক্তিকে ব্লক করবেন?'),
        message: pickText(
          'Neither of you can send messages in this chat until you unblock. Your bookings stay as they are.',
          'ব্লক না খোলা পর্যন্ত দুজনের কেউ এই চ্যাটে বার্তা পাঠাতে পারবেন না। আপনার বুকিং আগের মতোই থাকবে।',
        ),
        confirmText: pickText('Block', 'ব্লক করুন'),
        isDestructive: true,
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      await _blocks.setBlocked(widget.otherParticipantId.trim(), blocked);
      if (mounted) setState(() => _isBlocked = blocked);
    } catch (e) {
      if (mounted) UiFeedbackHelper.showError(context, userErrorText(e));
    }
  }

  Future<void> _resolveLinkedBookingContext() async {
    if (widget.isCompanyDesk || _serviceRequestId != null) return;
    final client = tryGetSupabaseClient();
    if (client == null || !UuidUtil.isValidUuid(_conversationId)) return;
    try {
      final row = await client
          .from(DatabaseTables.conversations)
          .select('service_request_id')
          .eq('conversation_id', _conversationId)
          .maybeSingle();
      final srId = row?['service_request_id']?.toString();
      if (mounted && srId != null && UuidUtil.isValidUuid(srId)) {
        setState(() {
          _serviceRequestId = srId;
          _quotesStream = _quoteDataSource.watchQuotesForBooking(srId);
        });
        await _refreshBookingSummary();
      }
    } catch (_) {}
  }

  Future<void> _refreshBookingSummary() async {
    final srId = _serviceRequestId;
    if (srId == null || !UuidUtil.isValidUuid(srId)) return;
    try {
      final summary = await _quoteDataSource.getBookingSummary(srId);
      if (mounted && summary != null) {
        setState(() => _bookingSummary = summary);
      }
    } catch (_) {}
  }

  Future<void> _resolveConversation() async {
    try {
      final conv = await _chatDataSource.getOrCreateConversation(
        currentUserId: _currentUserId,
        otherUserId: widget.otherParticipantId.trim(),
        serviceRequestId: _serviceRequestId,
      );
      if (!mounted) return;
      setState(() {
        _conversationId = conv.conversationId;
        if (!widget.isCompanyDesk &&
            _serviceRequestId == null &&
            UuidUtil.isValidUuid(conv.serviceRequestId)) {
          _serviceRequestId = conv.serviceRequestId;
          _quotesStream = _quoteDataSource.watchQuotesForBooking(
            _serviceRequestId!,
          );
        }
        _messagesStream = _chatDataSource.getMessagesStream(_conversationId);
        _isResolvingConversation = false;
      });
      _markRead();
      await _refreshBookingSummary();
    } catch (_) {
      if (mounted) {
        setState(() => _isResolvingConversation = false);
      }
    }
  }

  void _markRead() {
    if (_currentUserId.isEmpty) return;
    _chatDataSource.markMessagesAsRead(
      conversationId: _conversationId,
      currentUserId: _currentUserId,
    );
  }

  void _resubscribe() {
    if (!UuidUtil.isValidUuid(_conversationId)) {
      if (_currentUserId.isNotEmpty &&
          widget.otherParticipantId.trim().isNotEmpty) {
        setState(() => _isResolvingConversation = true);
        unawaited(_resolveConversation());
      }
      return;
    }
    setState(() {
      _messagesStream = _chatDataSource.getMessagesStream(_conversationId);
      if (_serviceRequestId != null) {
        _quotesStream = _quoteDataSource.watchQuotesForBooking(
          _serviceRequestId!,
        );
      }
    });
    unawaited(_refreshBookingSummary());
  }
}
