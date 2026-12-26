import 'package:flutter/material.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/motion/sakuga_physics.dart';
import '../../../../shared/motion/sakuga_vfx_overlay.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen displayed upon verified payment and escrow authorization.
class PaymentSuccessScreen extends StatefulWidget {
  final double amount;
  final String transactionId;
  final String paymentMethod;
  final String jobTitle;
  final String specialistName;
  final String? serviceRequestId;
  final String? projectId;
  final VoidCallback onViewInvoice;

  const PaymentSuccessScreen({
    super.key,
    required this.amount,
    required this.transactionId,
    required this.paymentMethod,
    required this.jobTitle,
    required this.specialistName,
    this.serviceRequestId,
    this.projectId,
    required this.onViewInvoice,
  });

  @override
  State<PaymentSuccessScreen> createState() => _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends State<PaymentSuccessScreen> {
  final GlobalKey _badgeKey = GlobalKey();
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _entered = true);
      final badgeCtx = _badgeKey.currentContext;
      final origin = badgeCtx != null
          ? SakugaFx.globalCenterOf(badgeCtx)
          : null;
      if (origin != null) {
        SakugaFx.celebrate(
          context,
          origin: origin,
          radius: 56,
          accentColor: AppColors.successGreen,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isCash = widget.paymentMethod.toLowerCase() == 'cash';
    final reduced = SakugaMotion.isReduced(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.paddingLarge),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 16),

              AnimatedScale(
                key: _badgeKey,
                scale: (_entered || reduced) ? 1.0 : 0.72,
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 360),
                curve: Curves.easeOutBack,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: tokens.softMintBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.successGreen,
                      size: 64,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              Text(
                isCash
                    ? context.pick(
                        'Booking Confirmed — Cash on Completion',
                        'বুকিং নিশ্চিত — কাজ শেষে নগদ পরিশোধ',
                      )
                    : (AppConfig.sslCommerzIsSandbox
                          ? context.pick(
                              'Sandbox Payment Verified',
                              'স্যান্ডবক্স পেমেন্ট যাচাই হয়েছে',
                            )
                          : context.pick(
                              'Payment Verified & Escrow Locked',
                              'পেমেন্ট যাচাই হয়েছে ও এসক্রোতে জমা আছে',
                            )),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTypography.headingFont,
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),

              Text(
                isCash
                    ? context.pick(
                        'Your booking is confirmed with ${widget.specialistName}. Pay ${Formatters.formatCurrency(widget.amount)} directly in cash upon inspection.',
                        '${widget.specialistName}-এর সঙ্গে আপনার বুকিং নিশ্চিত হয়েছে। কাজ দেখে নেওয়ার পর সরাসরি ${Formatters.formatCurrency(widget.amount)} নগদ দিন।',
                      )
                    : (AppConfig.sslCommerzIsSandbox
                          ? context.pick(
                              'Your SSLCommerz sandbox transaction of ${Formatters.formatCurrency(widget.amount)} via ${widget.paymentMethod} has been verified by the backend.',
                              '${widget.paymentMethod} দিয়ে আপনার ${Formatters.formatCurrency(widget.amount)} SSLCommerz স্যান্ডবক্স লেনদেন সার্ভারে যাচাই হয়েছে।',
                            )
                          : context.pick(
                              'Your payment of ${Formatters.formatCurrency(widget.amount)} via ${widget.paymentMethod} is verified and protected in SKAVIA Escrow until Job OTP delivery.',
                              '${widget.paymentMethod} দিয়ে আপনার ${Formatters.formatCurrency(widget.amount)} পেমেন্ট যাচাই হয়েছে। আপনি কাজ শেষের কোড না দেওয়া পর্যন্ত টাকা SKAVIA এসক্রোতে সুরক্ষিত থাকবে।',
                            )),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: tokens.mutedText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppDimensions.paddingLarge),
                decoration: BoxDecoration(
                  color: tokens.subtleCardBg,
                  borderRadius: BorderRadius.circular(
                    AppDimensions.radiusLarge,
                  ),
                  border: Border.all(color: tokens.border),
                ),
                child: Column(
                  children: [
                    _buildRow(
                      isCash
                          ? context.pick('Booking Reference', 'বুকিং রেফারেন্স')
                          : context.pick('Transaction Ref', 'লেনদেন রেফারেন্স'),
                      widget.transactionId,
                      context,
                    ),
                    Divider(height: 20, color: tokens.border),
                    _buildRow(
                      context.pick('Service / Work', 'সার্ভিস / কাজ'),
                      widget.jobTitle,
                      context,
                    ),
                    Divider(height: 20, color: tokens.border),
                    _buildRow(
                      context.pick('Assigned Specialist', 'নির্ধারিত বিশেষজ্ঞ'),
                      widget.specialistName,
                      context,
                    ),
                    Divider(height: 20, color: tokens.border),
                    _buildRow(
                      context.pick('Paid with', 'পেমেন্টের মাধ্যম'),
                      isCash
                          ? context.pick(
                              'Cash on Completion',
                              'কাজ শেষে নগদ পরিশোধ',
                            )
                          : (AppConfig.sslCommerzIsSandbox
                                ? context.pick(
                                    '${widget.paymentMethod} (Sandbox Verified)',
                                    '${widget.paymentMethod} (স্যান্ডবক্সে যাচাইকৃত)',
                                  )
                                : widget.paymentMethod),
                      context,
                      isHighlight: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.softPeachBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.shield_rounded,
                      color: AppColors.accent,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isCash
                            ? context.pick(
                                'Consumer Protection: Inspect the completed work carefully before handing over cash to the technician.',
                                'গ্রাহক সুরক্ষা: কাজ ভালো করে দেখে নেওয়ার পরই টেকনিশিয়ানকে নগদ টাকা দিন।',
                              )
                            : (AppConfig.sslCommerzIsSandbox
                                  ? context.pick(
                                      'Developer Sandbox Notice: Backend verification succeeded without deducting real funds.',
                                      'স্যান্ডবক্স নোটিশ: আসল টাকা না কেটেই সার্ভারে যাচাই সম্পন্ন হয়েছে।',
                                    )
                                  : context.pick(
                                      'Escrow Protection Active: Share your Job OTP only after verifying the completed work.',
                                      'এসক্রো সুরক্ষা সক্রিয়: কাজ শেষ হয়েছে কি না দেখে নেওয়ার পরই কাজ শেষের কোড দিন।',
                                    )),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              OutlinedButton(
                onPressed: widget.onViewInvoice,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: tokens.brandAccent, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  ),
                ),
                child: Text(
                  context.pick('View Official Invoice', 'ইনভয়েস দেখুন'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tokens.brandAccent,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              AppButton(
                text: context.pick('Return to Dashboard', 'ড্যাশবোর্ডে ফিরুন'),
                onPressed: () {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(
    String label,
    String value,
    BuildContext context, {
    bool isHighlight = false,
  }) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: tokens.mutedText),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isHighlight ? AppColors.accent : colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
