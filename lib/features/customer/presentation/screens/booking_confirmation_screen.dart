import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/motion/sakuga_vfx_overlay.dart';
import '../../../billing/presentation/screens/checkout_escrow_screen.dart';
import '../widgets/booking_action_button.dart';
import '../widgets/booking_address_notes_card.dart';
import '../widgets/booking_payment_details_card.dart';
import '../widgets/booking_payment_method_list.dart';
import 'booking_timeline_screen.dart';

/// Payment & Escrow Booking Confirmation Screen matching Screen 14 of SKAVIA reference design.
/// Dispatches service request to Supabase while offering bKash, Nagad, Bank Transfer, Card, and Cash options.
class BookingConfirmationScreen extends StatefulWidget {
  final String? requirementId;
  final String workerProfileId;
  final String workerName;
  final String tradeTitle;
  final double hourlyRate;
  final String jobTitle;
  final String location;

  const BookingConfirmationScreen({
    super.key,
    this.requirementId,
    required this.workerProfileId,
    required this.workerName,
    required this.tradeTitle,
    required this.hourlyRate,
    required this.jobTitle,
    required this.location,
  });

  @override
  State<BookingConfirmationScreen> createState() =>
      _BookingConfirmationScreenState();
}

class _BookingConfirmationScreenState extends State<BookingConfirmationScreen> {
  final DateTime _selectedDate = DateTime.now().add(const Duration(hours: 2));
  String _selectedPaymentMethod = 'bKash';
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  bool _isSubmitting = false;

  final List<Map<String, dynamic>> _paymentOptions = [
    {
      'id': 'bKash',
      'name': 'bKash',
      'color': Color(0xFFD12053),
      'icon': Icons.account_balance_wallet_rounded,
    },
    {
      'id': 'Nagad',
      'name': 'Nagad',
      'color': Color(0xFFF7941D),
      'icon': Icons.wallet_rounded,
    },
    {
      'id': 'Bank Transfer',
      'name': 'Bank Transfer',
      'color': Color(0xFF2563EB),
      'icon': Icons.account_balance_rounded,
    },
    {
      'id': 'Card',
      'name': 'Card',
      'color': Color(0xFF475569),
      'icon': Icons.credit_card_rounded,
    },
    {
      'id': 'Cash',
      'name': 'Cash on Completion',
      'color': Color(0xFF059669),
      'icon': Icons.money_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();
    _addressController.text = widget.location;
  }

  @override
  void dispose() {
    _notesController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  // Option A pricing: agreed quote has 0% client surcharge;
  // 15% platform commission is included and deducted from specialist payout.
  double get _basePrice => widget.hourlyRate > 0 ? widget.hourlyRate : 0.0;
  bool get _hasAgreedPrice => _basePrice > 0;
  double get _platformFee => _basePrice * AppConfig.skaviaPlatformFeePercent;
  double get _workerShare => _basePrice - _platformFee;
  double get _totalPrice => _basePrice;

  User? _safeCurrentUser() {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<void> _submitBooking() async {
    if (_isSubmitting) return;
    if (!_hasAgreedPrice) {
      UiFeedbackHelper.showError(
        context,
        'A real quote must be agreed before confirming a booking or payment.',
      );
      return;
    }
    final user = _safeCurrentUser();
    if (user == null) {
      UiFeedbackHelper.showError(
        context,
        'Authentication required. Please sign in to book a service.',
      );
      return;
    }

    final address = _addressController.text.trim();
    if (address.isEmpty) {
      UiFeedbackHelper.showError(
        context,
        'A valid delivery address is required for doorstep technician dispatch.',
      );
      return;
    }

    final client = tryGetSupabaseClient();
    if (client == null) {
      UiFeedbackHelper.showError(
        context,
        'Offline mode: booking confirmation requires an active backend connection.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final clientId = user.uid;
    final extraNotes = _notesController.text.trim();
    final isCash = _selectedPaymentMethod == 'Cash';

    try {
      final effectiveWorkerProfileId =
          UuidUtil.isValidUuid(widget.workerProfileId)
          ? widget.workerProfileId.trim()
          : null;

      if (effectiveWorkerProfileId == null) {
        if (mounted) {
          UiFeedbackHelper.showError(
            context,
            'Please choose a verified specialist or post a requirement for algorithmic matching before confirming checkout.',
          );
        }
        return;
      }

      final inserted = await client
          .from(DatabaseTables.serviceRequests)
          .insert({
            if (UuidUtil.isValidUuid(widget.requirementId))
              'requirement_id': widget.requirementId,
            'client_id': clientId,
            'worker_profile_id': effectiveWorkerProfileId,
            'status': isCash ? 'Requested' : 'AwaitingPayment',
            'payment_status': isCash ? 'CashPending' : 'Unpaid',
            'escrow_status': 'None',
            'scheduled_at': _selectedDate.toIso8601String(),
            'agreed_price': _totalPrice,
            // Never write plaintext Job OTP in shared service_notes.
            'service_notes':
                'Method:$_selectedPaymentMethod | Addr:$address${extraNotes.isNotEmpty ? ' | Notes:$extraNotes' : ''}',
          })
          .select('service_request_id')
          .single();

      final requestId = inserted['service_request_id']?.toString() ?? '';
      if (requestId.isEmpty) {
        throw StateError('Database did not return a service_request_id.');
      }

      if (mounted) {
        SakugaFx.celebrate(context, radius: 52);
        final effectiveTitle = widget.jobTitle.isNotEmpty
            ? widget.jobTitle
            : 'Certified Trade Service';

        if (!isCash) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => CheckoutEscrowScreen(
                title: effectiveTitle,
                amount: _totalPrice,
                serviceRequestId: requestId,
                workerProfileId: effectiveWorkerProfileId,
                specialistName: widget.workerName,
                location: address.isNotEmpty ? address : 'Dhaka, Bangladesh',
                initialPaymentMethod: _selectedPaymentMethod,
              ),
            ),
          );
        } else {
          // Retrieve server-generated client-only OTP via SECURITY DEFINER RPC (when migrated).
          var displayOtp = '----';
          try {
            final otpRes = await client.rpc(
              'get_client_job_otp',
              params: {'p_service_request_id': requestId},
            );
            if (otpRes is String && otpRes.isNotEmpty) {
              displayOtp = otpRes;
            } else if (otpRes is Map && otpRes['otp'] != null) {
              displayOtp = otpRes['otp'].toString();
            }
          } catch (_) {}

          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingTimelineScreen(
                requestId: requestId,
                workerProfileId: effectiveWorkerProfileId,
                jobTitle: effectiveTitle,
                workerName: widget.workerName,
                tradeTitle: widget.tradeTitle.isNotEmpty
                    ? widget.tradeTitle
                    : 'Certified Specialist',
                scheduledSlot: 'Today',
                totalPrice: _totalPrice,
                jobOtp: displayOtp,
                address: address.isNotEmpty ? address : 'Dhaka, Bangladesh',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(context, 'Failed to confirm booking: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;
    final displayServiceTitle = widget.jobTitle.isNotEmpty
        ? widget.jobTitle
        : (isBn ? 'যাচাইকৃত কারিগরি সেবা' : 'Certified Trade Service');
    final displayAmount = _hasAgreedPrice
        ? Formatters.formatCurrency(_totalPrice, useBnDigits: isBn)
        : (isBn ? 'কোট প্রয়োজন' : 'Quote required');

    return Scaffold(
      backgroundColor: tokens.sheetBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: colorScheme.onSurface,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isBn ? 'বুকিং ও পেমেন্ট' : 'Booking & Payment',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: colorScheme.onSurface,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_hasAgreedPrice) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: tokens.subtleCardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isBn
                            ? 'চূড়ান্ত মূল্য এখনো নিশ্চিত হয়নি'
                            : 'The final price is not confirmed yet',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isBn
                            ? 'কোনো অনুমানভিত্তিক মূল্য দেখানো বা চার্জ করা হবে না। কাজের বিবরণ ও আপনার প্রকৃত বাজেট দিয়ে রিকোয়েস্ট পাঠান, তারপর কোট নিশ্চিত করুন।'
                            : 'No estimated price will be shown or charged. Submit the work details and your actual budget, then confirm a quote before booking.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: tokens.secondaryText),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed(
                          AppRoutes.postRequirement,
                          arguments: {'initialTitle': displayServiceTitle},
                        ),
                        icon: const Icon(Icons.request_quote_outlined),
                        label: Text(
                          isBn
                              ? 'কোটের জন্য রিকোয়েস্ট করুন'
                              : 'Request a quote',
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                BookingPaymentDetailsCard(
                  serviceTitle: displayServiceTitle,
                  displayAmount: displayAmount,
                  baseAmount: _workerShare,
                  platformFee: _platformFee,
                  totalAmount: _totalPrice,
                ),
                const SizedBox(height: 24),
                BookingPaymentMethodList(
                  paymentOptions: _paymentOptions,
                  selectedPaymentMethod: _selectedPaymentMethod,
                  onMethodSelected: (id) =>
                      setState(() => _selectedPaymentMethod = id),
                ),
                const SizedBox(height: 12),
                BookingAddressNotesCard(
                  addressController: _addressController,
                  notesController: _notesController,
                ),
                const SizedBox(height: 28),
                BookingActionButton(
                  isSubmitting: _isSubmitting,
                  selectedPaymentMethod: _selectedPaymentMethod,
                  displayAmount: displayAmount,
                  onPressed: _submitBooking,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
