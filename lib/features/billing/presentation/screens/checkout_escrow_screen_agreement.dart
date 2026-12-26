part of 'checkout_escrow_screen.dart';

/// The agreed price, as the server confirms it.
mixin _CheckoutEscrowScreenStateAgreement on _CheckoutEscrowScreenStateBase {
  // The client pays the agreed amount (0% surcharge). The local 15% is only a
  // preview; the server returns the approved rate for this booking before checkout.
  Future<void> _loadServerAgreement() async {
    setState(() {
      _isCheckingAgreement = true;
      _agreementFailed = false;
    });
    try {
      final summary = await BookingQuoteRemoteDataSource().getBookingSummary(
        widget.serviceRequestId!,
      );
      if (!mounted) return;
      setState(() {
        _negotiationSummary = summary;
        _isCheckingAgreement = false;
        _agreementFailed = summary == null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isCheckingAgreement = false;
          _agreementFailed = true;
        });
      }
    }
  }

  bool get _canPayBooking {
    if (!UuidUtil.isValidUuid(widget.serviceRequestId)) return true;
    if (_isCheckingAgreement) return false;
    if (_negotiationSummary == null) return false;
    return _negotiationSummary!.canActivatePayment;
  }

  double get _agreedTotal =>
      (_negotiationSummary != null &&
          _negotiationSummary!.isPriceAgreed &&
          _negotiationSummary!.agreedPrice > 0)
      ? _negotiationSummary!.agreedPrice
      : widget.amount > 0
      ? widget.amount
      : 0.0;

  double get _platformFee =>
      _agreedTotal * _paymentController.platformFeePercentage;

  double get _workerAmount => _agreedTotal - _platformFee;

  Future<bool> _confirmServerPaymentSplit({
    required double totalAmount,
    required double workerAmount,
    required double platformFee,
    required double platformPercent,
  }) async {
    final workerPercent = 100 - platformPercent;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              pickText(
                'Confirm booking payment',
                'বুকিংয়ের পেমেন্ট নিশ্চিত করুন',
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pickText(
                    'Specialist share (${workerPercent.toStringAsFixed(1)}%): ${Formatters.formatCurrency(workerAmount)}',
                    'বিশেষজ্ঞের অংশ (${Formatters.toBengaliDigits(workerPercent.toStringAsFixed(1))}%): ${Formatters.formatCurrency(workerAmount)}',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  pickText(
                    'SKAVIA platform fee (${platformPercent.toStringAsFixed(1)}%): ${Formatters.formatCurrency(platformFee)}',
                    'SKAVIA প্ল্যাটফর্ম ফি (${Formatters.toBengaliDigits(platformPercent.toStringAsFixed(1))}%): ${Formatters.formatCurrency(platformFee)}',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  pickText(
                    'Customer surcharge: 0%',
                    'গ্রাহকের অতিরিক্ত চার্জ: ০%',
                  ),
                ),
                const Divider(height: 24),
                Text(
                  pickText(
                    'Total payable: ${Formatters.formatCurrency(totalAmount)}',
                    'মোট পরিশোধযোগ্য: ${Formatters.formatCurrency(totalAmount)}',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  pickText(
                    'This breakdown is confirmed by SKAVIA’s server for this booking.',
                    'এই বুকিংয়ের হিসাবটি SKAVIA-র সার্ভার নিশ্চিত করেছে।',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(pickText('Review later', 'পরে দেখব')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(
                  pickText('Continue to secure payment', 'নিরাপদ পেমেন্টে যান'),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }
}
