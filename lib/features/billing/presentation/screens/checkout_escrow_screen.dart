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

part 'checkout_escrow_screen_agreement.dart';
part 'checkout_escrow_screen_payment.dart';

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

/// What the parts of this screen share.
abstract class _CheckoutEscrowScreenStateBase
    extends State<CheckoutEscrowScreen> {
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

  String _normalizeInitialMethod(String? method) {
    if (method == null || method.trim().isEmpty) return 'bKash';
    if (method == 'Bank Transfer') return 'SSLCommerz';
    const validIds = {'bKash', 'Nagad', 'Card', 'SSLCommerz', 'Cash'};
    return validIds.contains(method) ? method : 'bKash';
  }
}

class _CheckoutEscrowScreenState extends _CheckoutEscrowScreenStateBase
    with
        _CheckoutEscrowScreenStateAgreement,
        _CheckoutEscrowScreenStatePayment {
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

  @override
  void dispose() {
    _paymentController.dispose();
    super.dispose();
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
                  _paymentController.lastSessionResult?.commissionPercent !=
                  null,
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
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colorScheme.error),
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
                      _negotiationSummary!.isCashPending
                          ? (isBn
                                ? 'কাজ শেষে নগদ পরিশোধ'
                                : 'Cash on Completion selected')
                          : isBn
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
                          : _negotiationSummary!.isCashPending
                          ? (isBn
                                ? 'কাজ দেখে নেওয়ার পর বিশেষজ্ঞকে নগদ টাকা দিন।'
                                : 'Pay your specialist in cash after you check the work.')
                          : (isBn
                                ? 'পেমেন্ট শুরু করার আগে বুকিং চ্যাটে বিশেষজ্ঞের প্রস্তাবিত মূল্য গ্রহণ করুন।'
                                : 'Accept the specialist\'s quote in booking chat before payment is activated.'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (!_negotiationSummary!.isPaid &&
                        !_negotiationSummary!.isCashPending) ...[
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
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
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
                onPressed:
                    (_isProcessing || _agreedTotal <= 0 || !_canPayBooking)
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
