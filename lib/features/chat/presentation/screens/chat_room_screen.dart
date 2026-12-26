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

class ChatRoomScreen extends StatefulWidget {
  final String conversationId;
  final String otherParticipantName;
  final String? otherParticipantAvatar;
  final String otherParticipantId;
  final String? serviceRequestId;

  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    required this.otherParticipantName,
    this.otherParticipantAvatar,
    required this.otherParticipantId,
    this.serviceRequestId,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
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

  @override
  void initState() {
    super.initState();
    _currentUserId = _authController.user?.uid ?? '';
    _conversationId = widget.conversationId.trim();
    _serviceRequestId = UuidUtil.isValidUuid(widget.serviceRequestId)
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
      unawaited(_resolveLinkedBookingContext());
    } else if (_currentUserId.isNotEmpty &&
        widget.otherParticipantId.trim().isNotEmpty) {
      _isResolvingConversation = true;
      unawaited(_resolveConversation());
    }

    if (_serviceRequestId != null) {
      _quotesStream = _quoteDataSource.watchQuotesForBooking(_serviceRequestId!);
      unawaited(_refreshBookingSummary());
    }
  }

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
    if (_serviceRequestId != null) return;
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
        if (_serviceRequestId == null &&
            UuidUtil.isValidUuid(conv.serviceRequestId)) {
          _serviceRequestId = conv.serviceRequestId;
          _quotesStream =
              _quoteDataSource.watchQuotesForBooking(_serviceRequestId!);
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
        _quotesStream = _quoteDataSource.watchQuotesForBooking(_serviceRequestId!);
      }
    });
    unawaited(_refreshBookingSummary());
  }

  Future<void> _openQuoteSheet({
    required bool isCounterOffer,
    double? initialAmount,
  }) async {
    final srId = _serviceRequestId;
    if (srId == null || _isQuoteBusy) return;

    final result = await QuoteProposalSheet.show(
      context,
      isCounterOffer: isCounterOffer,
      initialAmount: initialAmount,
    );
    if (result == null || !mounted) return;

    setState(() => _isQuoteBusy = true);
    try {
      await _quoteDataSource.submitQuote(
        serviceRequestId: srId,
        amountBdt: result.amountBdt,
        breakdown: result.breakdown,
        terms: result.terms,
        conversationId: _conversationId,
        idempotencyKey:
            'q-${DateTime.now().millisecondsSinceEpoch}-${_currentUserId.hashCode}',
      );
      await _refreshBookingSummary();
      if (mounted) {
        UiFeedbackHelper.showSuccess(
          context,
          isCounterOffer
              ? pickText('Counter-offer sent to specialist.', 'বিশেষজ্ঞকে পাল্টা দাম পাঠানো হয়েছে।')
              : pickText('Price proposal sent to customer.', 'গ্রাহককে দামের প্রস্তাব পাঠানো হয়েছে।'),
        );
      }
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          e.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isQuoteBusy = false);
    }
  }

  Future<void> _handleQuoteResponse(
    BookingQuoteModel quote,
    String decision,
  ) async {
    if (_isQuoteBusy) return;
    setState(() => _isQuoteBusy = true);
    try {
      await _quoteDataSource.respondToQuote(
        quoteId: quote.quoteId,
        decision: decision,
      );
      await _refreshBookingSummary();
      if (!mounted) return;
      if (decision == 'accept') {
        UiFeedbackHelper.showSuccess(
          context,
          pickText('Price agreement confirmed! You can now proceed to payment.', 'দাম চূড়ান্ত হয়েছে! এখন পেমেন্ট করতে পারেন।'),
        );
      } else {
        UiFeedbackHelper.showInfo(context, pickText('Quote proposal declined.', 'দামের প্রস্তাব ফিরিয়ে দেওয়া হয়েছে।'));
      }
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          e.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isQuoteBusy = false);
    }
  }

  void _openCheckoutFromAgreement() {
    final summary = _bookingSummary;
    if (summary == null || !summary.canActivatePayment) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutEscrowScreen(
          title: 'SKAVIA Service Booking',
          amount: summary.agreedPrice,
          serviceRequestId: summary.serviceRequestId,
          workerProfileId: summary.workerProfileId,
          specialistName: widget.otherParticipantName,
          location: summary.branchName ?? 'Dhaka, Bangladesh',
        ),
      ),
    ).then((_) => _refreshBookingSummary());
  }

  /// Also the way back to a finished booking, for example to leave a review.
  void _openBookingStatus() {
    final summary = _bookingSummary;
    if (summary == null) return;
    final scheduled = summary.scheduledAt?.toLocal();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingTimelineScreen(
          requestId: summary.serviceRequestId,
          jobTitle: 'SKAVIA booking',
          workerName: widget.otherParticipantName,
          tradeTitle: summary.branchName ?? 'Specialist',
          scheduledSlot: scheduled == null
              ? ''
              : Formatters.localizeDate(DateFormat('EEE, d MMM, h:mm a').format(scheduled)),
          totalPrice: summary.agreedPrice,
          jobOtp: '',
          address: '',
          workerProfileId: summary.workerProfileId,
        ),
      ),
    ).then((_) => _refreshBookingSummary());
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || _isUploadingAttachment) return;
    if (_currentUserId.isEmpty) {
      UiFeedbackHelper.showError(context, pickText('Please sign in to send messages.', 'বার্তা পাঠাতে সাইন ইন করুন।'));
      return;
    }
    if (!UuidUtil.isValidUuid(_conversationId)) {
      UiFeedbackHelper.showError(
        context,
        pickText('Conversation is still initializing. Please try again in a moment.', 'কথোপকথন এখনও চালু হচ্ছে। একটু পরে আবার চেষ্টা করুন।'),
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
          pickText('Could not send message. Please try again.', 'বার্তা পাঠানো যায়নি। আবার চেষ্টা করুন।'),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendAttachment() async {
    if (_isSending || _isUploadingAttachment) return;
    if (_currentUserId.isEmpty) {
      UiFeedbackHelper.showError(context, pickText('Please sign in to send files.', 'ফাইল পাঠাতে সাইন ইন করুন।'));
      return;
    }

    if (!UuidUtil.isValidUuid(_conversationId)) {
      UiFeedbackHelper.showError(
        context,
        pickText('Conversation is still initializing. Please try again in a moment.', 'কথোপকথন এখনও চালু হচ্ছে। একটু পরে আবার চেষ্টা করুন।'),
      );
      return;
    }

    final hasPhotosAccess =
        await NotificationService.instance.requestPhotosPermission();
    if (!hasPhotosAccess && mounted) {
      UiFeedbackHelper.showInfo(
        context,
        pickText('Gallery permission is needed to attach images. Opening picker...', 'ছবি যোগ করতে গ্যালারির অনুমতি লাগবে। ছবি বাছাই খোলা হচ্ছে...'),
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
          uploadRes.errorMessage ?? pickText('Attachment upload failed.', 'ফাইল আপলোড করা যায়নি।'),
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
        UiFeedbackHelper.showError(context, pickText('Could not upload chat attachment.', 'চ্যাটের ফাইল আপলোড করা যায়নি।'));
      }
    } finally {
      if (mounted) setState(() => _isUploadingAttachment = false);
    }
  }

  Widget _buildNegotiationBanner(BuildContext context) {
    final summary = _bookingSummary;
    if (summary == null) return const SizedBox.shrink();

    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isBn = context.isBengali;
    final isCustomer = summary.clientId == _currentUserId;

    String statusLabel;
    Color accentColor;
    if (summary.isPaid) {
      statusLabel = isBn
          ? 'পেমেন্ট সম্পন্ন (${Formatters.formatCurrency(summary.agreedPrice, useBnDigits: isBn)})'
          : 'Payment Confirmed (${Formatters.formatCurrency(summary.agreedPrice)})';
      accentColor = AppColors.success;
    } else if (summary.isPriceAgreed) {
      statusLabel = isBn
          ? 'চূড়ান্ত মূল্য নির্ধারিত: ${Formatters.formatCurrency(summary.agreedPrice, useBnDigits: isBn)}'
          : 'Agreed Price: ${Formatters.formatCurrency(summary.agreedPrice)}';
      accentColor = AppColors.success;
    } else if (summary.negotiationStatus == 'AwaitingCustomerAcceptance') {
      statusLabel = isBn
          ? 'বিশেষজ্ঞের প্রস্তাব পর্যালোচনার অপেক্ষায়'
          : 'Price proposal awaiting customer acceptance';
      accentColor = AppColors.warning;
    } else if (summary.negotiationStatus == 'CounteredByCustomer') {
      statusLabel = isBn
          ? 'গ্রাহক পাল্টা প্রস্তাব পাঠিয়েছেন'
          : 'Customer sent a counter-offer';
      accentColor = AppColors.secondaryViolet;
    } else {
      statusLabel = isBn
          ? 'মূল্য নির্ধারণের জন্য চ্যাটে আলোচনা করুন'
          : 'Discuss scope & agree on price before payment';
      accentColor = tokens.brandAccent;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.handshake_outlined, size: 18, color: accentColor),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (summary.branchName != null &&
                        summary.branchName!.isNotEmpty)
                      Text(
                        '${isBn ? 'শাখা' : 'Branch'}: ${summary.branchName!}',
                        style: TextStyle(
                          fontSize: 11,
                          color: tokens.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (isCustomer)
            TextButton(
              onPressed: _openBookingStatus,
              child: Text(isBn ? 'বুকিং দেখুন' : 'View booking'),
            ),
          if (isCustomer && summary.canActivatePayment)
            ElevatedButton.icon(
              onPressed: _openCheckoutFromAgreement,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.lock_outline_rounded, size: 15),
              label: Text(
                isBn
                    ? 'পেমেন্ট করুন (${Formatters.formatCurrency(summary.agreedPrice, useBnDigits: isBn)})'
                    : 'Pay ${Formatters.formatCurrency(summary.agreedPrice)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            )
          else if (!isCustomer && summary.canNegotiate)
            ElevatedButton.icon(
              onPressed: _isQuoteBusy
                  ? null
                  : () => _openQuoteSheet(
                      isCounterOffer: false,
                      initialAmount: summary.estimatedPrice,
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.request_quote_rounded, size: 15),
              label: Text(
                isBn ? 'মূল্য প্রস্তাব দিন' : 'Propose Price',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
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
                Navigator.pushNamed(context, AppRoutes.submitComplaint);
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
                      context.pick('Report Conversation', 'কথোপকথন রিপোর্ট করুন'),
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
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : _messagesStream == null
                  ? ErrorView(
                      title: context.pick('Conversation Unavailable', 'কথোপকথন পাওয়া যাচ্ছে না'),
                      message: context.pick('Unable to initialize this chat room.', 'এই চ্যাটটি চালু করা যায়নি।'),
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
                                title: context.pick('Connection Interrupted', 'সংযোগ বিচ্ছিন্ন হয়েছে'),
                                message:
                                    context.pick('Unable to load messages for this conversation.', 'এই কথোপকথনের বার্তা লোড করা যায়নি।'),
                                onRetry: _resubscribe,
                              );
                            }

                            if (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                !snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(strokeWidth: 2),
                              );
                            }

                            final messages = snapshot.data ?? [];

                            if (messages.isEmpty) {
                              return EmptyDataView(
                                icon: Icons.chat_bubble_outline_rounded,
                                title: context.pick('Start the Conversation', 'কথোপকথন শুরু করুন'),
                                message:
                                    context.pick('Send a message to coordinate service details with $roomTitle.', 'সার্ভিসের বিস্তারিত ঠিক করতে $roomTitle-কে বার্তা পাঠান।'),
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
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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