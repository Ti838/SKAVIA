part of 'chat_room_screen.dart';

/// Sending messages and pictures.
mixin _ChatRoomScreenStateSending on _ChatRoomScreenStateBase {
  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || _isUploadingAttachment) return;
    if (_currentUserId.isEmpty) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please sign in to send messages.',
          'বার্তা পাঠাতে সাইন ইন করুন।',
        ),
      );
      return;
    }
    if (!UuidUtil.isValidUuid(_conversationId)) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Conversation is still initializing. Please try again in a moment.',
          'কথোপকথন এখনও চালু হচ্ছে। একটু পরে আবার চেষ্টা করুন।',
        ),
      );
      return;
    }

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      await _chatDataSource.sendMessage(
        conversationId: _conversationId,
        senderId: _currentUserId,
        text: text,
      );

      Future.delayed(const Duration(milliseconds: 120), () {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (_) {
      if (mounted) {
        _messageController.text = text;
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Could not send message. Please try again.',
            'বার্তা পাঠানো যায়নি। আবার চেষ্টা করুন।',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendAttachment() async {
    if (_isSending || _isUploadingAttachment) return;
    if (_currentUserId.isEmpty) {
      UiFeedbackHelper.showError(
        context,
        pickText('Please sign in to send files.', 'ফাইল পাঠাতে সাইন ইন করুন।'),
      );
      return;
    }

    if (!UuidUtil.isValidUuid(_conversationId)) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Conversation is still initializing. Please try again in a moment.',
          'কথোপকথন এখনও চালু হচ্ছে। একটু পরে আবার চেষ্টা করুন।',
        ),
      );
      return;
    }

    final hasPhotosAccess = await NotificationService.instance
        .requestPhotosPermission();
    if (!hasPhotosAccess && mounted) {
      UiFeedbackHelper.showInfo(
        context,
        pickText(
          'Gallery permission is needed to attach images. Opening picker...',
          'ছবি যোগ করতে গ্যালারির অনুমতি লাগবে। ছবি বাছাই খোলা হচ্ছে...',
        ),
      );
    }
    final picked = await MediaPickerService.pickImage();
    if (picked == null || !mounted) return;

    setState(() => _isUploadingAttachment = true);
    try {
      final compressed = await MediaPickerService.compressToJpeg(picked);
      final fileName =
          'chat_${DateTime.now().millisecondsSinceEpoch}_${compressed.uri.pathSegments.last}';
      final uploadRes = await _storageDataSource.uploadFileDetailed(
        file: compressed,
        path: '$_conversationId/attachments/$fileName',
        bucket: StorageBuckets.messageAttachments,
      );
      if (!mounted) return;
      if (!uploadRes.isSuccess) {
        UiFeedbackHelper.showError(
          context,
          uploadRes.errorMessage ??
              pickText('Attachment upload failed.', 'ফাইল আপলোড করা যায়নি।'),
        );
        return;
      }

      final caption = _messageController.text.trim();
      _messageController.clear();
      await _chatDataSource.sendMessage(
        conversationId: _conversationId,
        senderId: _currentUserId,
        text: caption.isNotEmpty ? caption : 'Shared a photo attachment',
        attachmentUrl: uploadRes.url,
      );
    } catch (_) {
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Could not upload chat attachment.',
            'চ্যাটের ফাইল আপলোড করা যায়নি।',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAttachment = false);
    }
  }
}
