import 'package:flutter/material.dart';

import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Itemized breakdown rows, total amount, and escrow compliance note for InvoiceScreen.
class InvoiceBreakdownSection extends StatelessWidget {
  final String serviceTitle;
  final String specialistName;
  final double baseAmount;
  final double platformFee;
  final double totalAmount;
  final String paymentMethod;
  final bool isEstimate;

  const InvoiceBreakdownSection({
    super.key,
    required this.serviceTitle,
    required this.specialistName,
    required this.baseAmount,
    required this.platformFee,
    required this.totalAmount,
    required this.paymentMethod,
    this.isEstimate = false,
  });

  Widget _buildItem(
    BuildContext context,
    String title,
    String subtitle,
    String amount,
  ) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: tokens.mutedText),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          amount,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final platformPercent = totalAmount > 0
        ? (platformFee / totalAmount * 100)
        : 0.0;
    final specialistPercent = 100 - platformPercent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick('Itemized Breakdown', 'বিস্তারিত হিসাব'),
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),

        _buildItem(
          context,
          serviceTitle,
          context.pick(
            '${isEstimate ? 'Estimated ' : ''}Specialist net payout (${specialistPercent.toStringAsFixed(1)}%) by $specialistName',
            '${isEstimate ? 'আনুমানিক ' : ''}$specialistName পাবেন (${Formatters.toBengaliDigits(specialistPercent.toStringAsFixed(1))}%)',
          ),
          Formatters.formatCurrency(baseAmount),
        ),
        Divider(height: 20, color: tokens.border),
        _buildItem(
          context,
          context.pick(
            '${isEstimate ? 'Estimated ' : ''}SKAVIA Platform & Trust Escrow (${platformPercent.toStringAsFixed(1)}%)',
            '${isEstimate ? 'আনুমানিক ' : ''}SKAVIA প্ল্যাটফর্ম ও এসক্রো ফি (${Formatters.toBengaliDigits(platformPercent.toStringAsFixed(1))}%)',
          ),
          isEstimate
              ? context.pick(
                  'Preliminary at the default rate; the booking uses its approved commission rule.',
                  'সাধারণ হারে প্রাথমিক হিসাব; বুকিংয়ে অনুমোদিত কমিশনের হার প্রযোজ্য হবে।',
                )
              : context.pick(
                  '0% client surcharge • Escrow and job OTP verification',
                  'গ্রাহকের অতিরিক্ত চার্জ ০% • এসক্রো ও কাজ শেষের কোড দিয়ে যাচাই',
                ),
          Formatters.formatCurrency(platformFee),
        ),
        Divider(height: 24, color: tokens.border),

        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                context.pick(
                  'Total Paid ($paymentMethod)',
                  'মোট পরিশোধ (${localizedText(paymentMethod)})',
                ),
                style: TextStyle(
                  fontFamily: AppTypography.headingFont,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: colorScheme.onSurface,
                ),
              ),
              Text(
                Formatters.formatCurrency(totalAmount),
                style: TextStyle(
                  fontFamily: AppTypography.headingFont,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  color: tokens.brandAccent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tokens.softBlueBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, color: tokens.brandAccent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.pick(
                    'SKAVIA created this summary for your booking. Payment is released after you share your completion code.',
                    'আপনার বুকিংয়ের জন্য SKAVIA এই সারাংশ তৈরি করেছে। আপনি কাজ শেষের কোড দেওয়ার পর পেমেন্ট ছাড় হয়।',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: tokens.secondaryText,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
