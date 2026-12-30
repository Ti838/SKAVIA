part of 'chat_room_screen.dart';

/// Offering and answering prices, up to checkout.
mixin _ChatRoomScreenStateQuotes
    on _ChatRoomScreenStateBase, _ChatRoomScreenStateConversation {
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
              ? pickText(
                  'Counter-offer sent to specialist.',
                  'বিশেষজ্ঞকে পাল্টা দাম পাঠানো হয়েছে।',
                )
              : pickText(
                  'Price proposal sent to customer.',
                  'গ্রাহককে দামের প্রস্তাব পাঠানো হয়েছে।',
                ),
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
          pickText(
            'Price agreement confirmed! You can now proceed to payment.',
            'দাম চূড়ান্ত হয়েছে! এখন পেমেন্ট করতে পারেন।',
          ),
        );
      } else {
        UiFeedbackHelper.showInfo(
          context,
          pickText(
            'Quote proposal declined.',
            'দামের প্রস্তাব ফিরিয়ে দেওয়া হয়েছে।',
          ),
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

  void _openCheckoutFromAgreement() {
    final summary = _bookingSummary;
    if (summary == null || !summary.canActivatePayment) return;
    Navigator.of(context)
        .push(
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
        )
        .then((_) => _refreshBookingSummary());
  }

  /// Also the way back to a finished booking, for example to leave a review.
  void _openBookingStatus() {
    final summary = _bookingSummary;
    if (summary == null) return;
    final scheduled = summary.scheduledAt?.toLocal();
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => BookingTimelineScreen(
              requestId: summary.serviceRequestId,
              jobTitle: 'SKAVIA booking',
              workerName: widget.otherParticipantName,
              tradeTitle: summary.branchName ?? 'Specialist',
              scheduledSlot: scheduled == null
                  ? ''
                  : Formatters.localizeDate(
                      DateFormat('EEE, d MMM, h:mm a').format(scheduled),
                    ),
              totalPrice: summary.agreedPrice,
              jobOtp: '',
              address: '',
              workerProfileId: summary.workerProfileId,
            ),
          ),
        )
        .then((_) => _refreshBookingSummary());
  }

  Widget _buildNegotiationBanner(BuildContext context) {
    if (widget.isCompanyDesk) {
      final tokens = context.skavia;
      final colorScheme = context.colorScheme;
      final isBn = context.isBengali;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: tokens.cardBg,
          border: Border(bottom: BorderSide(color: tokens.border)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.support_agent_rounded,
              size: 18,
              color: tokens.brandAccent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isBn
                    ? 'SKAVIA কোম্পানি ডেস্কের সাথে সরাসরি আলোচনা'
                    : 'Direct negotiation with SKAVIA Company Desk',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );
    }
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
    } else if (summary.isCashPending && summary.isPriceAgreed) {
      statusLabel = isBn
          ? 'কাজ শেষে নগদ পরিশোধ (${Formatters.formatCurrency(summary.agreedPrice, useBnDigits: isBn)})'
          : 'Cash on completion (${Formatters.formatCurrency(summary.agreedPrice)})';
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.lock_outline_rounded, size: 15),
              label: Text(
                isBn
                    ? 'পেমেন্ট করুন (${Formatters.formatCurrency(summary.agreedPrice, useBnDigits: isBn)})'
                    : 'Pay ${Formatters.formatCurrency(summary.agreedPrice)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.request_quote_rounded, size: 15),
              label: Text(
                isBn ? 'মূল্য প্রস্তাব দিন' : 'Propose Price',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
