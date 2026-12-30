import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/presence_service.dart';
import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/error_states/error_view.dart';
import '../../../../shared/widgets/presence_status_badge.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../../billing/presentation/screens/checkout_escrow_screen.dart';
import '../../data/datasources/booking_quote_remote_datasource.dart';
import '../../data/datasources/chat_remote_datasource.dart';
import '../../data/models/booking_quote_model.dart';
import '../../data/models/chat_message_model.dart';
import '../widgets/booking_quote_card.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/chat_message_bubble.dart';
import '../widgets/quote_proposal_sheet.dart';
import '../../../customer/presentation/screens/booking_timeline_screen.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../data/datasources/user_blocks_datasource.dart';
import '../../../../shared/dialogs/confirmation_dialog.dart';
import '../../../../core/utils/user_error_text.dart';

part 'chat_room_screen_conversation.dart';
part 'chat_room_screen_quotes.dart';
part 'chat_room_screen_sending.dart';

class ChatRoomScreen extends StatefulWidget {
  final String conversationId;
  final String otherParticipantName;
  final String? otherParticipantAvatar;
  final String otherParticipantId;
  final String? serviceRequestId;
  final bool isCompanyDesk;

  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    required this.otherParticipantName,
    this.otherParticipantAvatar,
    required this.otherParticipantId,
    this.serviceRequestId,
    this.isCompanyDesk = false,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

/// What the parts of this screen share.
abstract class _ChatRoomScreenStateBase extends State<ChatRoomScreen> {
  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  final ChatRemoteDataSource _chatDataSource = ChatRemoteDataSource();

  final BookingQuoteRemoteDataSource _quoteDataSource =
      BookingQuoteRemoteDataSource();

  final AuthController _authController = AuthController();

  final RemoteStorageDataSource _storageDataSource = RemoteStorageDataSource();

  final _blocks = const UserBlocksDataSource();

  bool _isBlocked = false;

  bool _isSending = false;

  bool _isUploadingAttachment = false;

  bool _isResolvingConversation = false;

  bool _isQuoteBusy = false;

  bool _hasLoadedInitialMessages = false;

  int _lastMessageCount = 0;

  late final String _currentUserId;

  late String _conversationId;

  String? _serviceRequestId;

  BookingNegotiationSummary? _bookingSummary;

  UserPresenceSnapshot? _otherPresence;

  StreamSubscription<UserPresenceSnapshot?>? _presenceSub;

  Stream<List<ChatMessageModel>>? _messagesStream;

  Stream<List<BookingQuoteModel>>? _quotesStream;
}

class _ChatRoomScreenState extends _ChatRoomScreenStateBase
    with
        _ChatRoomScreenStateConversation,
        _ChatRoomScreenStateQuotes,
        _ChatRoomScreenStateSending {
  @override
  void initState() {
    super.initState();
    _currentUserId = _authController.user?.uid ?? '';
    _conversationId = widget.conversationId.trim();
    _serviceRequestId =
        !widget.isCompanyDesk && UuidUtil.isValidUuid(widget.serviceRequestId)
        ? widget.serviceRequestId!.trim()
        : null;

    unawaited(_loadBlocked());
    if (widget.otherParticipantId.trim().isNotEmpty) {
      _presenceSub = PresenceService.instance
          .watchUserPresence(widget.otherParticipantId)
          .listen((snap) {
            if (mounted && snap != null) {
              setState(() => _otherPresence = snap);
            }
          });
    }
    if (UuidUtil.isValidUuid(_conversationId)) {
      _messagesStream = _chatDataSource.getMessagesStream(_conversationId);
      _markRead();
      if (!widget.isCompanyDesk) {
        unawaited(_resolveLinkedBookingContext());
      }
    } else if (_currentUserId.isNotEmpty &&
        widget.otherParticipantId.trim().isNotEmpty) {
      _isResolvingConversation = true;
      unawaited(_resolveConversation());
    }

    if (_serviceRequestId != null) {
      _quotesStream = _quoteDataSource.watchQuotesForBooking(
        _serviceRequestId!,
      );
      unawaited(_refreshBookingSummary());
    }
  }

  @override
  void dispose() {
    _presenceSub?.cancel();
    if (widget.otherParticipantId.trim().isNotEmpty) {
      PresenceService.instance.unwatchUserPresence(widget.otherParticipantId);
    }
    _messageController.dispose();
    _scrollController.dispose();
    _authController.dispose();
    super.dispose();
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
    final isCustomer = _bookingSummary?.clientId == _currentUserId;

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    roomTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (_otherPresence != null)
                    PresenceStatusBadge(
                      snapshot: _otherPresence,
                      isBengali: context.isBengali,
                      compact: true,
                    ),
                ],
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
                Navigator.pushNamed(
                  context,
                  AppRoutes.submitComplaint,
                  arguments: {
                    'serviceRequestId': ?widget.serviceRequestId,
                    'initialCategory': 'Behavior',
                    'initialDescription': context.pick(
                      'Reporting my conversation with $roomTitle.\nConversation: ${widget.conversationId}\n\nWhat happened: ',
                      '$roomTitle এর সাথে আমার কথোপকথন নিয়ে অভিযোগ।\nকথোপকথন: ${widget.conversationId}\n\nকী হয়েছিল: ',
                    ),
                  },
                );
              } else if (value == 'block') {
                _setBlocked(!_isBlocked);
              }
            },
            itemBuilder: (_) => [
              if (widget.otherParticipantId.trim().isNotEmpty)
                PopupMenuItem(
                  value: 'block',
                  child: Row(
                    children: [
                      Icon(
                        Icons.block_rounded,
                        size: 18,
                        color: colorScheme.onSurface,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _isBlocked
                            ? context.pick('Unblock', 'ব্লক খুলুন')
                            : context.pick('Block', 'ব্লক করুন'),
                        style: TextStyle(color: colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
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
                      context.pick(
                        'Report Conversation',
                        'কথোপকথন রিপোর্ট করুন',
                      ),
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
            _buildNegotiationBanner(context),
            Expanded(
              child: _isResolvingConversation
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : _messagesStream == null
                  ? ErrorView(
                      title: context.pick(
                        'Conversation Unavailable',
                        'কথোপকথন পাওয়া যাচ্ছে না',
                      ),
                      message: context.pick(
                        'Unable to initialize this chat room.',
                        'এই চ্যাটটি চালু করা যায়নি।',
                      ),
                      onRetry: _resubscribe,
                    )
                  : StreamBuilder<List<BookingQuoteModel>>(
                      stream: _quotesStream ?? Stream.value(const []),
                      builder: (context, quoteSnap) {
                        final quotesList = quoteSnap.data ?? const [];
                        final quotesById = {
                          for (final q in quotesList) q.quoteId: q,
                        };

                        return StreamBuilder<List<ChatMessageModel>>(
                          stream: _messagesStream,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return ErrorView(
                                title: context.pick(
                                  'Connection Interrupted',
                                  'সংযোগ বিচ্ছিন্ন হয়েছে',
                                ),
                                message: context.pick(
                                  'Unable to load messages for this conversation.',
                                  'এই কথোপকথনের বার্তা লোড করা যায়নি।',
                                ),
                                onRetry: _resubscribe,
                              );
                            }

                            if (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                !snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              );
                            }

                            final messages = snapshot.data ?? [];

                            if (messages.isEmpty) {
                              return EmptyDataView(
                                icon: Icons.chat_bubble_outline_rounded,
                                title: context.pick(
                                  'Start the Conversation',
                                  'কথোপকথন শুরু করুন',
                                ),
                                message: context.pick(
                                  'Send a message to coordinate service details with $roomTitle.',
                                  'সার্ভিসের বিস্তারিত ঠিক করতে $roomTitle-কে বার্তা পাঠান।',
                                ),
                              );
                            }

                            if (messages.length > _lastMessageCount) {
                              final hadPrior = _hasLoadedInitialMessages;
                              _hasLoadedInitialMessages = true;
                              _lastMessageCount = messages.length;
                              final hasUnreadIncoming = messages.any(
                                (m) =>
                                    m.senderId != _currentUserId && !m.isRead,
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
                                          soundType:
                                              NotificationSoundType.message,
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
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              itemCount: messages.length,
                              itemBuilder: (context, index) {
                                final msg = messages[index];
                                final isMe = msg.senderId == _currentUserId;
                                final linkedQuote = msg.quoteId != null
                                    ? quotesById[msg.quoteId]
                                    : null;

                                if (linkedQuote != null) {
                                  return Align(
                                    alignment: isMe
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: BookingQuoteCard(
                                      quote: linkedQuote,
                                      isCurrentUserCustomer: isCustomer,
                                      isBusy: _isQuoteBusy,
                                      onAccept: () => _handleQuoteResponse(
                                        linkedQuote,
                                        'accept',
                                      ),
                                      onReject: () => _handleQuoteResponse(
                                        linkedQuote,
                                        'reject',
                                      ),
                                      onCounterOrRevise: () => _openQuoteSheet(
                                        isCounterOffer: isCustomer,
                                        initialAmount: linkedQuote.amountBdt,
                                      ),
                                    ),
                                  );
                                }

                                return ChatMessageBubble(
                                  message: msg,
                                  isMe: isMe,
                                  timeFormat: timeFormat,
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
            ),
            if (_isBlocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.pick(
                        'You blocked this person.',
                        'আপনি এই ব্যক্তিকে ব্লক করেছেন।',
                      ),
                    ),
                    TextButton(
                      onPressed: () => _setBlocked(false),
                      child: Text(context.pick('Unblock', 'ব্লক খুলুন')),
                    ),
                  ],
                ),
              )
            else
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
