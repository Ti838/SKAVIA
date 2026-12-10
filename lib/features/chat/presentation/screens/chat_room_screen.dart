import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/error_states/error_view.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../data/datasources/chat_remote_datasource.dart';
import '../../data/models/chat_message_model.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/chat_message_bubble.dart';

class ChatRoomScreen extends StatefulWidget {
  final String conversationId;
  final String otherParticipantName;
  final String? otherParticipantAvatar;
  final String otherParticipantId;

  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    required this.otherParticipantName,
    this.otherParticipantAvatar,
    required this.otherParticipantId,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatRemoteDataSource _chatDataSource = ChatRemoteDataSource();
  final AuthController _authController = AuthController();
  final RemoteStorageDataSource _storageDataSource = RemoteStorageDataSource();

  bool _isSending = false;
  bool _isUploadingAttachment = false;
  bool _isResolvingConversation = false;
  bool _hasLoadedInitialMessages = false;
  int _lastMessageCount = 0;
  late final String _currentUserId;
  late String _conversationId;
  Stream<List<ChatMessageModel>>? _messagesStream;

  @override
  void initState() {
    super.initState();
    _currentUserId = _authController.user?.uid ?? '';
    _conversationId = widget.conversationId.trim();
    if (UuidUtil.isValidUuid(_conversationId)) {
      _messagesStream = _chatDataSource.getMessagesStream(_conversationId);
      _markRead();
    } else if (_currentUserId.isNotEmpty &&
        widget.otherParticipantId.trim().isNotEmpty) {
      _isResolvingConversation = true;
      unawaited(_resolveConversation());
    }
  }

  Future<void> _resolveConversation() async {
    try {
      final conv = await _chatDataSource.getOrCreateConversation(
        currentUserId: _currentUserId,
        otherUserId: widget.otherParticipantId.trim(),
      );
      if (!mounted) return;
      setState(() {
        _conversationId = conv.conversationId;
        _messagesStream = _chatDataSource.getMessagesStream(_conversationId);
        _isResolvingConversation = false;
      });
      _markRead();
    } catch (_) {
      if (mounted) {
        setState(() => _isResolvingConversation = false);
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _authController.dispose();
    super.dispose();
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
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || _isUploadingAttachment) return;
    if (_currentUserId.isEmpty) {
      UiFeedbackHelper.showError(context, 'Please sign in to send messages.');
      return;
    }
    if (!UuidUtil.isValidUuid(_conversationId)) {
      UiFeedbackHelper.showError(
        context,
        'Conversation is still initializing. Please try again in a moment.',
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
          'Could not send message. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendAttachment() async {
    if (_isSending || _isUploadingAttachment) return;
    if (_currentUserId.isEmpty) {
      UiFeedbackHelper.showError(context, 'Please sign in to send files.');
      return;
    }

    if (!UuidUtil.isValidUuid(_conversationId)) {
      UiFeedbackHelper.showError(
        context,
        'Conversation is still initializing. Please try again in a moment.',
      );
      return;
    }

    final hasPhotosAccess =
        await NotificationService.instance.requestPhotosPermission();
    if (!hasPhotosAccess && mounted) {
      UiFeedbackHelper.showInfo(
        context,
        'Gallery permission is needed to attach images. Opening picker...',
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
          uploadRes.errorMessage ?? 'Attachment upload failed.',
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
        UiFeedbackHelper.showError(context, 'Could not upload chat attachment.');
      }
    } finally {
      if (mounted) setState(() => _isUploadingAttachment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeFormat = DateFormat('hh:mm a');
    final tokens = context.skavia;
    final colorScheme = theme.colorScheme;
    final roomTitle = widget.otherParticipantName.isNotEmpty
        ? widget.otherParticipantName
        : 'SKAVIA Chat';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Row(
          children: [
            UserAvatar(
              imageUrl: widget.otherParticipantAvatar,
              name: roomTitle,
              radius: 17,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                roomTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: colorScheme.onSurface),
            color: tokens.cardBg,
            onSelected: (value) {
              if (value == 'report') {
                Navigator.pushNamed(context, AppRoutes.submitComplaint);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(
                      Icons.report_problem_outlined,
                      size: 18,
                      color: colorScheme.error,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Report Conversation',
                      style: TextStyle(color: colorScheme.onSurface),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isResolvingConversation
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : _messagesStream == null
                  ? ErrorView(
                      title: 'Conversation Unavailable',
                      message: 'Unable to initialize this chat room.',
                      onRetry: _resubscribe,
                    )
                  : StreamBuilder<List<ChatMessageModel>>(
                stream: _messagesStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(
                      title: 'Connection Interrupted',
                      message: 'Unable to load messages for this conversation.',
                      onRetry: _resubscribe,
                    );
                  }

                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    );
                  }

                  final messages = snapshot.data ?? [];

                  if (messages.isEmpty) {
                    return EmptyDataView(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Start the Conversation',
                      message:
                          'Send a message to coordinate service details with $roomTitle.',
                    );
                  }

                  if (messages.length > _lastMessageCount) {
                    final hadPrior = _hasLoadedInitialMessages;
                    _hasLoadedInitialMessages = true;
                    _lastMessageCount = messages.length;
                    final hasUnreadIncoming = messages.any(
                      (m) => m.senderId != _currentUserId && !m.isRead,
                    );
                    final latestIncoming =
                        hadPrior &&
                        messages.isNotEmpty &&
                        messages.last.senderId != _currentUserId;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (hasUnreadIncoming) {
                        _markRead();
                      }
                      if (latestIncoming) {
                        unawaited(
                          NotificationService.instance
                              .playInAppNotificationSound(
                                soundType: NotificationSoundType.message,
                              ),
                        );
                      }
                      if (mounted && _scrollController.hasClients) {
                        _scrollController.animateTo(
                          _scrollController.position.maxScrollExtent,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        );
                      }
                    });
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final isMe = msg.senderId == _currentUserId;

                      return ChatMessageBubble(
                        message: msg,
                        isMe: isMe,
                        timeFormat: timeFormat,
                      );
                    },
                  );
                },
              ),
            ),
            ChatInputBar(
              controller: _messageController,
              isSending: _isSending,
              isUploadingAttachment: _isUploadingAttachment,
              onSend: _sendMessage,
              onAttach: _sendAttachment,
            ),
          ],
        ),
      ),
    );
  }
}
