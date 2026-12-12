import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';

/// Displays the booking's platform/specialist split and amount payable.
class OrderSummaryCard extends StatelessWidget {
  final String title;
  final String specialistName;
  final double baseAmount;
  final double platformFee;
  final double totalPayable;
  final bool serverConfirmed;

  const OrderSummaryCard({
    super.key,
    required this.title,
    required this.specialistName,
    required this.baseAmount,
    required this.platformFee,
    required this.totalPayable,
    this.serverConfirmed = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final platformPercent = totalPayable > 0
        ? (platformFee / totalPayable * 100)
        : 0.0;
    final specialistPercent = 100 - platformPercent;

    return Container(
      padding: const EdgeInsets.all(AppDimensions.paddingLarge),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLarge),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens.softBlueBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.assignment_turned_in_rounded,
                  color: tokens.brandAccent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Specialist: $specialistName',
                      style: TextStyle(fontSize: 12.5, color: tokens.mutedText),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 28, color: tokens.border),
          _buildCostRow(
            context,
            'Specialist Payout (${specialistPercent.toStringAsFixed(1)}%)',
            Formatters.formatCurrency(baseAmount),
            subtitle: serverConfirmed
                ? 'This booking’s server-approved share; released after delivery & OTP confirmation.'
                : 'Estimate at the default rate. The server confirms this booking’s rate before payment.',
          ),
          const SizedBox(height: 8),
          _buildCostRow(
            context,
            'SKAVIA Platform Fee (${platformPercent.toStringAsFixed(1)}%)',
            Formatters.formatCurrency(platformFee),
            subtitle: '0% client surcharge • Escrow & 24/7 protection',
          ),
          Divider(height: 24, color: tokens.border),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Total Payable',
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: colorScheme.onSurface,
                  ),
                ),
                Text(
                  Formatters.formatCurrency(totalPayable),
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                    color: tokens.brandAccent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCostRow(
    BuildContext context,
    String title,
    String amount, {
    String? subtitle,
  }) {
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
                style: TextStyle(fontSize: 13.5, color: tokens.secondaryText),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: tokens.mutedText),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
