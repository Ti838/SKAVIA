part of 'checkout_escrow_screen.dart';

/// Paying online or in cash, and checking that it arrived.
mixin _CheckoutEscrowScreenStatePayment
    on _CheckoutEscrowScreenStateBase, _CheckoutEscrowScreenStateAgreement {
  User? _safeCurrentUser() {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<void> _processPayment() async {
    final user = _safeCurrentUser();
    if (user == null) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Authentication required. Please sign in to proceed with checkout.',
          'পেমেন্ট করতে আগে সাইন ইন করুন।',
        ),
      );
      return;
    }

    final clientId = user.uid;
    final customerName =
        (user.displayName != null && user.displayName!.isNotEmpty)
        ? user.displayName!
        : (ProfileController.shared.profile?.fullName ?? 'Client');
    final profilePhone = ProfileController.shared.profile?.phone?.trim() ?? '';
    final customerPhone = (user.phoneNumber?.trim().isNotEmpty == true)
        ? user.phoneNumber!.trim()
        : profilePhone;

    if (_agreedTotal <= 0) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'A valid payable amount greater than zero is required before checkout.',
          'পেমেন্টের আগে শূন্যের বেশি সঠিক টাকার পরিমাণ থাকতে হবে।',
        ),
      );
      return;
    }

    if (_selectedMethod == 'Cash') {
      await _confirmCashOnDelivery(clientId, customerName, customerPhone);
      return;
    }

    final hasBookingTarget =
        UuidUtil.isValidUuid(widget.serviceRequestId) ||
        UuidUtil.isValidUuid(widget.milestoneId);
    if (!hasBookingTarget) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'A booking reference or project milestone is required before initiating online payment.',
          'অনলাইন পেমেন্টের আগে একটি বুকিং বা প্রজেক্ট মাইলস্টোন থাকতে হবে।',
        ),
      );
      return;
    }

    if (!_canPayBooking) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Price agreement is required in booking chat before payment.',
          'পেমেন্টের আগে বুকিং চ্যাটে দাম চূড়ান্ত করতে হবে।',
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final session = await _paymentController.initiateServerCheckout(
        clientId: clientId,
        serviceRequestId: UuidUtil.isValidUuid(widget.serviceRequestId)
            ? widget.serviceRequestId
            : null,
        projectId: UuidUtil.isValidUuid(widget.projectId)
            ? widget.projectId
            : null,
        milestoneId: UuidUtil.isValidUuid(widget.milestoneId)
            ? widget.milestoneId
            : null,
        preferredChannel: _selectedMethod,
        serviceTitle: widget.title,
        idempotencyKey: _idempotencyKey,
      );

      if (!mounted) return;
      if (session == null || !session.isSuccess) {
        if (session?.paymentId != null) {
          setState(() => _pendingPaymentId = session!.paymentId);
        }
        _idempotencyKey =
            'chk-${widget.serviceRequestId ?? widget.projectId ?? 'adhoc'}-${DateTime.now().millisecondsSinceEpoch}';
        UiFeedbackHelper.showError(
          context,
          _paymentController.errorMessage ??
              session?.errorMessage ??
              pickText(
                'Unable to start SSLCommerz checkout session.',
                'SSLCommerz পেমেন্ট শুরু করা যায়নি।',
              ),
        );
        return;
      }

      if (session.paymentId != null) {
        setState(() => _pendingPaymentId = session.paymentId);
      }

      if (session.alreadyCompleted) {
        _navigateToVerifiedSuccess(
          customerName: customerName,
          customerPhone: customerPhone,
        );
        return;
      }

      final gatewayUrl = session.gatewayUrl;
      final paymentId = session.paymentId;
      final tranId = session.tranId ?? '';
      if (gatewayUrl == null || gatewayUrl.isEmpty || paymentId == null) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Gateway URL was not returned by server.',
            'সার্ভার থেকে পেমেন্ট পেজের ঠিকানা পাওয়া যায়নি।',
          ),
        );
        return;
      }

      final quotedTotal = session.totalAmount;
      final quotedWorker = session.workerAmount;
      final quotedPlatform = session.skaviaFee;
      final quotedRate =
          session.commissionPercent ??
          (quotedTotal != null && quotedTotal > 0 && quotedPlatform != null
              ? quotedPlatform / quotedTotal
              : null);
      if (quotedTotal == null ||
          quotedWorker == null ||
          quotedPlatform == null ||
          quotedRate == null ||
          !quotedRate.isFinite ||
          quotedRate < 0 ||
          quotedRate > 0.5 ||
          (quotedWorker + quotedPlatform - quotedTotal).abs() > 0.02) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'The server did not return a valid payment breakdown. Payment was not opened.',
            'সার্ভার থেকে পেমেন্টের সঠিক হিসাব পাওয়া যায়নি। তাই পেমেন্ট খোলা হয়নি।',
          ),
        );
        return;
      }

      final confirmed = await _confirmServerPaymentSplit(
        totalAmount: quotedTotal,
        workerAmount: quotedWorker,
        platformFee: quotedPlatform,
        platformPercent: quotedPlatform / quotedTotal * 100,
      );
      if (!mounted || !confirmed) return;

      final gatewayResult = await Navigator.of(context)
          .push<GatewayCheckoutResult>(
            MaterialPageRoute(
              builder: (_) => GatewayWebViewScreen(
                gatewayUrl: gatewayUrl,
                paymentId: paymentId,
                tranId: tranId,
                title: pickText(
                  'Pay via $_selectedMethod',
                  '$_selectedMethod দিয়ে পেমেন্ট',
                ),
              ),
            ),
          );

      if (!mounted) return;

      if (gatewayResult == null || gatewayResult.isCancelled) {
        UiFeedbackHelper.showInfo(
          context,
          pickText(
            'Checkout paused. Tap "Re-check Status" if you already completed payment.',
            'পেমেন্ট থেমে আছে। টাকা দিয়ে থাকলে "পেমেন্ট স্ট্যাটাস পুনরায় যাচাই করুন" চাপুন।',
          ),
        );
        return;
      }

      if (gatewayResult.status.toLowerCase() == 'fail') {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Payment failed or was declined at SSLCommerz. Please retry.',
            'SSLCommerz-এ পেমেন্ট হয়নি বা বাতিল হয়েছে। আবার চেষ্টা করুন।',
          ),
        );
        _idempotencyKey =
            'chk-${widget.serviceRequestId ?? widget.projectId ?? 'adhoc'}-${DateTime.now().millisecondsSinceEpoch}';
        return;
      }

      final settled = await _paymentController.verifyGatewayReturn(
        paymentId: paymentId,
      );
      if (!mounted) return;

      if (settled) {
        _navigateToVerifiedSuccess(
          customerName: customerName,
          customerPhone: customerPhone,
        );
      } else {
        UiFeedbackHelper.showError(
          context,
          _paymentController.errorMessage ??
              pickText(
                'Server confirmation pending. Tap "Re-check Status" shortly.',
                'সার্ভারের নিশ্চিতকরণ বাকি আছে। একটু পরে "পেমেন্ট স্ট্যাটাস পুনরায় যাচাই করুন" চাপুন।',
              ),
        );
      }
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Unable to complete payment. ${userErrorText(e)}',
            'পেমেন্ট শেষ করা যায়নি। ${userErrorText(e)}',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _recheckPendingSettlement() async {
    final paymentId = _pendingPaymentId;
    final user = _safeCurrentUser();
    if (paymentId == null || user == null || _isProcessing) return;

    if (!_canPayBooking) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Price agreement is required in booking chat before payment.',
          'পেমেন্টের আগে বুকিং চ্যাটে দাম চূড়ান্ত করতে হবে।',
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      final settled = await _paymentController.verifyGatewayReturn(
        paymentId: paymentId,
        maxAttempts: 4,
        retryInterval: const Duration(seconds: 1),
      );
      if (!mounted) return;
      if (settled) {
        _navigateToVerifiedSuccess(
          customerName:
              (user.displayName != null && user.displayName!.isNotEmpty)
              ? user.displayName!
              : 'Client',
          customerPhone: user.phoneNumber ?? '',
        );
      } else {
        UiFeedbackHelper.showError(
          context,
          _paymentController.errorMessage ??
              pickText(
                'Payment has not settled yet.',
                'পেমেন্ট এখনও সম্পন্ন হয়নি।',
              ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _confirmCashOnDelivery(
    String clientId,
    String customerName,
    String customerPhone,
  ) async {
    if (!UuidUtil.isValidUuid(widget.serviceRequestId)) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Cash on Completion requires an active service booking. Please use online escrow for projects.',
          'কাজ শেষে নগদ দিতে হলে একটি সক্রিয় সার্ভিস বুকিং লাগবে। প্রজেক্টের জন্য অনলাইন এসক্রো ব্যবহার করুন।',
        ),
      );
      return;
    }
    if (!_canPayBooking) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Price agreement is required in booking chat before payment.',
          'পেমেন্টের আগে বুকিং চ্যাটে দাম চূড়ান্ত করতে হবে।',
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      final client = tryGetSupabaseClient();
      if (client == null) {
        throw StateError(
          pickText(
            'Active database connection required.',
            'ইন্টারনেট সংযোগ লাগবে।',
          ),
        );
      }
      final cashRes = await client.rpc(
        'confirm_cash_on_completion_booking',
        params: {'p_service_request_id': widget.serviceRequestId!},
      );
      if (cashRes is Map && cashRes['success'] == false) {
        throw StateError(
          localizedOrNull(cashRes['error']) ??
              pickText(
                'Could not confirm Cash on Completion.',
                '"কাজ শেষে নগদ পরিশোধ" নিশ্চিত করা যায়নি।',
              ),
        );
      }

      if (!mounted) return;
      final shortRef = UuidUtil.isValidUuid(widget.serviceRequestId)
          ? widget.serviceRequestId!.substring(0, 8).toUpperCase()
          : '${DateTime.now().millisecondsSinceEpoch}'.substring(5);
      final cashRef = 'COD-$shortRef';

      // This screen is replaced below, so "View invoice" must not touch its
      // context, widget or state afterwards.
      final navigator = Navigator.of(context);
      final title = widget.title;
      final specialistName = widget.specialistName;
      final total = _agreedTotal;
      final fee = _platformFee;
      final workerShare = _workerAmount;
      final serviceRequestId = widget.serviceRequestId;
      final projectId = widget.projectId;

      navigator.pushReplacement(
        MaterialPageRoute(
          builder: (_) => PaymentSuccessScreen(
            amount: total,
            transactionId: cashRef,
            paymentMethod: 'Cash',
            jobTitle: title,
            specialistName: specialistName,
            serviceRequestId: serviceRequestId,
            projectId: projectId,
            onViewInvoice: () {
              navigator.push(
                MaterialPageRoute(
                  builder: (_) => InvoiceScreen(
                    invoiceNumber: 'ORDER-$cashRef',
                    serviceTitle: title,
                    clientName: customerName,
                    clientPhone: customerPhone,
                    specialistName: specialistName,
                    baseAmount: workerShare,
                    platformFee: fee,
                    totalAmount: total,
                    paymentMethod: 'Cash on Completion',
                    transactionId: cashRef,
                    paidAt: DateTime.now(),
                    status: 'Cash Pending',
                  ),
                ),
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Could not switch booking to Cash on Completion. ${userErrorText(e)}',
            'বুকিংটি "কাজ শেষে নগদ পরিশোধ"-এ বদলানো যায়নি। ${userErrorText(e)}',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _navigateToVerifiedSuccess({
    required String customerName,
    required String customerPhone,
  }) {
    final payment = _paymentController.currentPayment;
    final invoice = _paymentController.currentInvoice;
    final tx = _paymentController.currentTransaction;

    final verifiedTotal = payment?.totalAmount ?? _agreedTotal;
    final verifiedFee = payment?.skaviaFee ?? _platformFee;
    final verifiedWorker = payment?.workerAmount ?? _workerAmount;
    final txRef =
        tx?.gatewayTxId ?? tx?.transactionId ?? _paymentController.tranId ?? '';
    final invoiceNum = invoice?.invoiceNumber ?? 'AWAITING-SETTLEMENT';

    // Same as above: capture everything before this screen is replaced.
    final navigator = Navigator.of(context);
    final title = widget.title;
    final specialistName = widget.specialistName;
    final serviceRequestId = widget.serviceRequestId;
    final projectId = widget.projectId;
    final method = _selectedMethod;

    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => PaymentSuccessScreen(
          amount: verifiedTotal,
          transactionId: txRef,
          paymentMethod: method,
          jobTitle: title,
          specialistName: specialistName,
          serviceRequestId: serviceRequestId,
          projectId: projectId,
          onViewInvoice: () {
            navigator.push(
              MaterialPageRoute(
                builder: (_) => InvoiceScreen(
                  invoiceNumber: invoiceNum,
                  serviceTitle: title,
                  clientName: invoice?.clientName ?? customerName,
                  clientPhone: customerPhone,
                  specialistName: specialistName,
                  baseAmount: invoice?.workerAmount ?? verifiedWorker,
                  platformFee: invoice?.skaviaFee ?? verifiedFee,
                  totalAmount: invoice?.totalAmount ?? verifiedTotal,
                  paymentMethod: tx?.gatewayName ?? method,
                  transactionId: txRef,
                  paidAt:
                      invoice?.issuedAt ?? payment?.paidAt ?? DateTime.now(),
                  status: 'Paid & Escrowed',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
