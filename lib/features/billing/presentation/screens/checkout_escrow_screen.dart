import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../controllers/payment_controller.dart';
import '../widgets/order_summary_card.dart';
import '../widgets/payment_disclaimer_card.dart';
import '../widgets/payment_method_selector.dart';
import '../../../chat/data/datasources/booking_quote_remote_datasource.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../chat/data/models/booking_quote_model.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import 'gateway_webview_screen.dart';
import 'invoice_screen.dart';
import 'payment_success_screen.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Checkout & Escrow Screen for SKAVIA services and turnkey project milestones.
/// Initiates authoritative SSLCommerz v4 sessions on the backend (`bKash`, `Nagad`, `Card`, `SSLCommerz`),
/// opens `GatewayWebViewScreen`, and confirms settlement strictly via backend verification.
class CheckoutEscrowScreen extends StatefulWidget {
  final String title;
  final double amount;
  final String? serviceRequestId;
  final String? projectId;
  final String? milestoneId;
  final String? workerProfileId;
  final String specialistName;
  final String location;
  final String? initialPaymentMethod;

  const CheckoutEscrowScreen({
    super.key,
    required this.title,
    required this.amount,
    this.serviceRequestId,
    this.projectId,
    this.milestoneId,
    this.workerProfileId,
    this.specialistName = 'SKAVIA Verified Specialist',
    this.location = 'Dhaka, Bangladesh',
    this.initialPaymentMethod,
  });

  @override
  State<CheckoutEscrowScreen> createState() => _CheckoutEscrowScreenState();
}

class _CheckoutEscrowScreenState extends State<CheckoutEscrowScreen> {
  final PaymentController _paymentController = PaymentController();
  late String _selectedMethod;
  bool _isProcessing = false;
  String? _pendingPaymentId;
  bool _isCheckingAgreement = false;
  bool _agreementFailed = false;
  BookingNegotiationSummary? _negotiationSummary;
  late String _idempotencyKey;

  static const List<Map<String, dynamic>> _methods = [
    {
      'id': 'bKash',
      'name': 'bKash',
      'subtitle': 'Pay from your bKash account',
      'color': Color(0xFFD12053),
      'icon': Icons.account_balance_wallet_rounded,
    },
    {
      'id': 'Nagad',
      'name': 'Nagad',
      'subtitle': 'Pay from your Nagad account',
      'color': Color(0xFFF7941D),
      'icon': Icons.wallet_rounded,
    },
    {
      'id': 'Card',
      'name': 'Credit / Debit Card',
      'subtitle': 'Visa, Mastercard, AMEX',
      'color': Color(0xFF1E293B),
      'icon': Icons.credit_card_rounded,
    },
    {
      'id': 'SSLCommerz',
      'name': 'Other bank options',
      'subtitle': 'Internet banking and more',
      'color': Color(0xFF2563EB),
      'icon': Icons.payment_rounded,
    },
    {
      'id': 'Cash',
      'name': 'Cash on Completion',
      'subtitle': 'Pay after you check the work',
      'color': Color(0xFF059669),
      'icon': Icons.money_rounded,
    },
  ];

  bool get _supportsCashOnDelivery =>
      UuidUtil.isValidUuid(widget.serviceRequestId) &&
      !UuidUtil.isValidUuid(widget.projectId) &&
      !UuidUtil.isValidUuid(widget.milestoneId);

  List<Map<String, dynamic>> get _availableMethods => _supportsCashOnDelivery
      ? _methods
      : _methods.where((m) => m['id'] != 'Cash').toList();

  @override
  void initState() {
    super.initState();
    if (UuidUtil.isValidUuid(widget.serviceRequestId)) {
      _loadServerAgreement();
    }
    _selectedMethod = _normalizeInitialMethod(widget.initialPaymentMethod);
    if (!_supportsCashOnDelivery && _selectedMethod == 'Cash') {
      _selectedMethod = 'bKash';
    }
    _idempotencyKey =
        'chk-${widget.serviceRequestId ?? widget.projectId ?? 'adhoc'}-${DateTime.now().millisecondsSinceEpoch}';
  }

  String _normalizeInitialMethod(String? method) {
    if (method == null || method.trim().isEmpty) return 'bKash';
    if (method == 'Bank Transfer') return 'SSLCommerz';
    const validIds = {'bKash', 'Nagad', 'Card', 'SSLCommerz', 'Cash'};
    return validIds.contains(method) ? method : 'bKash';
  }

  @override
  void dispose() {
    _paymentController.dispose();
    super.dispose();
  }

  // The client pays the agreed amount (0% surcharge). The local 15% is only a
  // preview; the server returns the approved rate for this booking before checkout.
  Future<void> _loadServerAgreement() async {
    setState(() {
      _isCheckingAgreement = true;
      _agreementFailed = false;
    });
    try {
      final summary = await BookingQuoteRemoteDataSource()
          .getBookingSummary(widget.serviceRequestId!);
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
          : widget.amount > 0 ? widget.amount : 0.0;
  double get _platformFee =>
      _agreedTotal * _paymentController.platformFeePercentage;
  double get _workerAmount => _agreedTotal - _platformFee;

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
        pickText('Authentication required. Please sign in to proceed with checkout.', 'পেমেন্ট করতে আগে সাইন ইন করুন।'),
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
        pickText('A valid payable amount greater than zero is required before checkout.', 'পেমেন্টের আগে শূন্যের বেশি সঠিক টাকার পরিমাণ থাকতে হবে।'),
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
        pickText('A booking reference or project milestone is required before initiating online payment.', 'অনলাইন পেমেন্টের আগে একটি বুকিং বা প্রজেক্ট মাইলস্টোন থাকতে হবে।'),
      );
      return;
    }

    if (!_canPayBooking) {
      UiFeedbackHelper.showError(
        context,
        pickText('Price agreement is required in booking chat before payment.', 'পেমেন্টের আগে বুকিং চ্যাটে দাম চূড়ান্ত করতে হবে।'),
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
              pickText('Unable to start SSLCommerz checkout session.', 'SSLCommerz পেমেন্ট শুরু করা যায়নি।'),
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
          pickText('Gateway URL was not returned by server.', 'সার্ভার থেকে পেমেন্ট পেজের ঠিকানা পাওয়া যায়নি।'),
        );
        return;
      }

      final quotedTotal = session.totalAmount;
      final quotedWorker = session.workerAmount;
      final quotedPlatform = session.skaviaFee;
      final quotedRate = session.commissionPercent ??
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
          pickText('The server did not return a valid payment breakdown. Payment was not opened.', 'সার্ভার থেকে পেমেন্টের সঠিক হিসাব পাওয়া যায়নি। তাই পেমেন্ট খোলা হয়নি।'),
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
                title: pickText('Pay via $_selectedMethod', '$_selectedMethod দিয়ে পেমেন্ট'),
              ),
            ),
          );

      if (!mounted) return;

      if (gatewayResult == null || gatewayResult.isCancelled) {
        UiFeedbackHelper.showInfo(
          context,
          pickText('Checkout paused. Tap "Re-check Status" if you already completed payment.', 'পেমেন্ট থেমে আছে। টাকা দিয়ে থাকলে "পেমেন্ট স্ট্যাটাস পুনরায় যাচাই করুন" চাপুন।'),
        );
        return;
      }

      if (gatewayResult.status.toLowerCase() == 'fail') {
        UiFeedbackHelper.showError(
          context,
          pickText('Payment failed or was declined at SSLCommerz. Please retry.', 'SSLCommerz-এ পেমেন্ট হয়নি বা বাতিল হয়েছে। আবার চেষ্টা করুন।'),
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
              pickText('Server confirmation pending. Tap "Re-check Status" shortly.', 'সার্ভারের নিশ্চিতকরণ বাকি আছে। একটু পরে "পেমেন্ট স্ট্যাটাস পুনরায় যাচাই করুন" চাপুন।'),
        );
      }
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(context, pickText('Unable to complete payment. ${userErrorText(e)}', 'পেমেন্ট শেষ করা যায়নি। ${userErrorText(e)}'));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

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
            title: Text(pickText('Confirm booking payment', 'বুকিংয়ের পেমেন্ট নিশ্চিত করুন')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pickText('Specialist share (${workerPercent.toStringAsFixed(1)}%): ${Formatters.formatCurrency(workerAmount)}', 'বিশেষজ্ঞের অংশ (${Formatters.toBengaliDigits(workerPercent.toStringAsFixed(1))}%): ${Formatters.formatCurrency(workerAmount)}')),
                const SizedBox(height: 8),
                Text(pickText('SKAVIA platform fee (${platformPercent.toStringAsFixed(1)}%): ${Formatters.formatCurrency(platformFee)}', 'SKAVIA প্ল্যাটফর্ম ফি (${Formatters.toBengaliDigits(platformPercent.toStringAsFixed(1))}%): ${Formatters.formatCurrency(platformFee)}')),
                const SizedBox(height: 8),
                Text(pickText('Customer surcharge: 0%', 'গ্রাহকের অতিরিক্ত চার্জ: ০%')),
                const Divider(height: 24),
                Text(pickText('Total payable: ${Formatters.formatCurrency(totalAmount)}', 'মোট পরিশোধযোগ্য: ${Formatters.formatCurrency(totalAmount)}')),
                const SizedBox(height: 8),
                Text(pickText('This breakdown is confirmed by SKAVIA’s server for this booking.', 'এই বুকিংয়ের হিসাবটি SKAVIA-র সার্ভার নিশ্চিত করেছে।')),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(pickText('Review later', 'পরে দেখব')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(pickText('Continue to secure payment', 'নিরাপদ পেমেন্টে যান')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _recheckPendingSettlement() async {
    final paymentId = _pendingPaymentId;
    final user = _safeCurrentUser();
    if (paymentId == null || user == null || _isProcessing) return;

    if (!_canPayBooking) {
      UiFeedbackHelper.showError(
        context,
        pickText('Price agreement is required in booking chat before payment.', 'পেমেন্টের আগে বুকিং চ্যাটে দাম চূড়ান্ত করতে হবে।'),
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
          _paymentController.errorMessage ?? pickText('Payment has not settled yet.', 'পেমেন্ট এখনও সম্পন্ন হয়নি।'),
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
        pickText('Cash on Completion requires an active service booking. Please use online escrow for projects.', 'কাজ শেষে নগদ দিতে হলে একটি সক্রিয় সার্ভিস বুকিং লাগবে। প্রজেক্টের জন্য অনলাইন এসক্রো ব্যবহার করুন।'),
      );
      return;
    }
    if (!_canPayBooking) {
      UiFeedbackHelper.showError(
        context,
        pickText('Price agreement is required in booking chat before payment.', 'পেমেন্টের আগে বুকিং চ্যাটে দাম চূড়ান্ত করতে হবে।'),
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      final client = tryGetSupabaseClient();
      if (client == null) {
        throw StateError(pickText('Active database connection required.', 'ইন্টারনেট সংযোগ লাগবে।'));
      }
      final cashRes = await client.rpc(
        'confirm_cash_on_completion_booking',
        params: {'p_service_request_id': widget.serviceRequestId!},
      );
      if (cashRes is Map && cashRes['success'] == false) {
        throw StateError(
          localizedOrNull(cashRes['error']) ?? pickText('Could not confirm Cash on Completion.', '"কাজ শেষে নগদ পরিশোধ" নিশ্চিত করা যায়নি।'),
        );
      }

      if (!mounted) return;
      final shortRef = UuidUtil.isValidUuid(widget.serviceRequestId)
          ? widget.serviceRequestId!.substring(0, 8).toUpperCase()
          : '${DateTime.now().millisecondsSinceEpoch}'.substring(5);
      final cashRef = 'COD-$shortRef';

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PaymentSuccessScreen(
            amount: _agreedTotal,
            transactionId: cashRef,
            paymentMethod: 'Cash',
            jobTitle: widget.title,
            specialistName: widget.specialistName,
            serviceRequestId: widget.serviceRequestId,
            projectId: widget.projectId,
            onViewInvoice: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => InvoiceScreen(
                    invoiceNumber: 'ORDER-$cashRef',
                    serviceTitle: widget.title,
                    clientName: customerName,
                    clientPhone: customerPhone,
                    specialistName: widget.specialistName,
                    baseAmount: _workerAmount,
                    platformFee: _platformFee,
                    totalAmount: _agreedTotal,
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
          pickText('Could not switch booking to Cash on Completion. ${userErrorText(e)}', 'বুকিংটি "কাজ শেষে নগদ পরিশোধ"-এ বদলানো যায়নি। ${userErrorText(e)}'),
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

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PaymentSuccessScreen(
          amount: verifiedTotal,
          transactionId: txRef,
          paymentMethod: _selectedMethod,
          jobTitle: widget.title,
          specialistName: widget.specialistName,
          serviceRequestId: widget.serviceRequestId,
          projectId: widget.projectId,
          onViewInvoice: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => InvoiceScreen(
                  invoiceNumber: invoiceNum,
                  serviceTitle: widget.title,
                  clientName: invoice?.clientName ?? customerName,
                  clientPhone: customerPhone,
                  specialistName: widget.specialistName,
                  baseAmount: invoice?.workerAmount ?? verifiedWorker,
                  platformFee: invoice?.skaviaFee ?? verifiedFee,
                  totalAmount: invoice?.totalAmount ?? verifiedTotal,
                  paymentMethod: tx?.gatewayName ?? _selectedMethod,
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

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isBn = context.isBengali;
    final isSandbox = AppConfig.sslCommerzIsSandbox;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: isBn ? 'চেকআউট ও পেমেন্ট' : 'Checkout & Payment',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OrderSummaryCard(
              title: widget.title,
              specialistName: widget.specialistName,
              baseAmount: _workerAmount,
              platformFee: _platformFee,
              totalPayable: _agreedTotal,
              serverConfirmed:
                  _paymentController.lastSessionResult?.commissionPercent != null,
            ),
            const SizedBox(height: AppDimensions.paddingLarge),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: tokens.softMintBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                border: Border.all(
                  color: tokens.success.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    color: tokens.success,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isBn
                          ? 'কাজ শেষ হয়েছে কি না দেখে নেওয়ার পরই আপনার কোডটি দিন। কোড দিলে বিশেষজ্ঞের পেমেন্ট ছাড় হয়।'
                          : 'Share your completion code only after you have checked the finished work. It releases the payment to your specialist.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.paddingLarge),

            Text(
              isBn ? 'পেমেন্ট মাধ্যম বেছে নিন' : 'How would you like to pay?',
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppDimensions.paddingMedium),

            PaymentMethodSelector(
              methods: _availableMethods,
              selectedMethod: _selectedMethod,
              onMethodSelected: (methodId) => setState(() {
                _selectedMethod = methodId;
                _idempotencyKey =
                    'chk-${widget.serviceRequestId ?? widget.projectId ?? 'adhoc'}-$methodId-${DateTime.now().millisecondsSinceEpoch}';
              }),
            ),

            PaymentDisclaimerCard(selectedMethod: _selectedMethod),

            // Without this the pay button was disabled with no explanation.
            if (_agreementFailed) ...[
              Text(
                isBn
                    ? 'বুকিংয়ের মূল্য লোড করা যায়নি, তাই এখন পেমেন্ট করা যাচ্ছে না।'
                    : "We couldn't load the price for this booking, so you can't pay yet.",
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.error,
                ),
              ),
              TextButton.icon(
                onPressed: _loadServerAgreement,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(isBn ? 'আবার চেষ্টা করুন' : 'Try again'),
              ),
              const SizedBox(height: 8),
            ],

            if (UuidUtil.isValidUuid(widget.serviceRequestId) &&
                !_isCheckingAgreement &&
                _negotiationSummary != null &&
                !_negotiationSummary!.canActivatePayment) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colorScheme.error.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn
                          ? 'চূড়ান্ত মূল্য সম্মতি প্রয়োজন'
                          : 'Price Agreement Required',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.error,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _negotiationSummary!.isPaid
                          ? (isBn
                                ? 'এই বুকিংয়ের পেমেন্ট ইতিমধ্যে সম্পন্ন হয়েছে।'
                                : 'This booking has already been paid.')
                          : (isBn
                                ? 'পেমেন্ট শুরু করার আগে বুকিং চ্যাটে বিশেষজ্ঞের প্রস্তাবিত মূল্য গ্রহণ করুন।'
                                : 'Accept the specialist\'s quote in booking chat before payment is activated.'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (!_negotiationSummary!.isPaid) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final uid =
                                FirebaseAuth.instance.currentUser?.uid ?? '';
                            final workerUid =
                                _negotiationSummary?.workerUserId ?? '';
                            String convId = '';
                            if (uid.isNotEmpty && workerUid.isNotEmpty) {
                              try {
                                final conv = await ChatRemoteDataSource()
                                    .getOrCreateConversation(
                                  currentUserId: uid,
                                  otherUserId: workerUid,
                                  serviceRequestId: widget.serviceRequestId,
                                );
                                convId = conv.conversationId;
                              } catch (_) {}
                            }
                            if (!context.mounted) return;
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => ChatRoomScreen(
                                  conversationId: convId,
                                  otherParticipantName: widget.specialistName,
                                  otherParticipantId: workerUid,
                                  serviceRequestId: widget.serviceRequestId,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                          label: Text(
                            isBn
                                ? 'চ্যাটে মূল্য নির্ধারণ করুন'
                                : 'Open Booking Chat to Agree on Price',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else
            AppButton(
              text: _isProcessing
                  ? (_selectedMethod == 'Cash'
                        ? (isBn
                              ? 'বুকিং নিশ্চিত করা হচ্ছে...'
                              : 'Confirming Booking...')
                        : (isBn
                              ? 'সার্ভারের সাথে যাচাই করা হচ্ছে...'
                              : 'Verifying Payment...'))
                  : (_selectedMethod == 'Cash'
                        ? (isBn
                              ? 'নগদ পরিশোধে নিশ্চিত করুন (${Formatters.formatCurrency(_agreedTotal, useBnDigits: isBn)})'
                              : 'Confirm Cash on Completion (${Formatters.formatCurrency(_agreedTotal)})')
                        : (isBn
                              ? 'নিরাপদ পেমেন্ট সম্পন্ন করুন (${Formatters.formatCurrency(_agreedTotal, useBnDigits: isBn)})'
                              : isSandbox
                              ? 'Pay via $_selectedMethod (Sandbox • ${Formatters.formatCurrency(_agreedTotal)})'
                              : 'Pay Securely (${Formatters.formatCurrency(_agreedTotal)})')),
              isLoading: _isProcessing,
              onPressed: (_isProcessing || _agreedTotal <= 0 || !_canPayBooking)
                  ? null
                  : _processPayment,
            ),

            if (_pendingPaymentId != null && !_isProcessing) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _recheckPendingSettlement,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  isBn
                      ? 'পেমেন্ট স্ট্যাটাস পুনরায় যাচাই করুন'
                      : 'Re-check Payment Status',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
