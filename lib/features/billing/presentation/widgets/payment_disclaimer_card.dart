import 'package:flutter/material.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';

/// Transparent banner separating SSLCommerz online payment verification from Cash on Completion.
class PaymentDisclaimerCard extends StatelessWidget {
  final String selectedMethod;

  const PaymentDisclaimerCard({super.key, required this.selectedMethod});

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    if (selectedMethod != 'Cash') {
      final isSandbox = AppConfig.sslCommerzIsSandbox;
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tokens.softBlueBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tokens.brandAccent.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(
              isSandbox ? Icons.science_rounded : Icons.lock_outline_rounded,
              color: tokens.brandAccent,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isSandbox
                    ? 'SSLCommerz Sandbox Checkout: Verified via backend IPN webhook. No real funds are charged during sandbox testing.'
                    : 'SSLCommerz Verified Payment: Gateway transactions are verified server-side and job completion is confirmed by your 4-digit Job OTP.',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.brandAccent,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.softMintBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.successGreen.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.handshake_rounded,
            color: AppColors.successGreen,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Cash on Service Delivery: Pay the verified technician directly in cash only after physical inspection and full satisfaction.',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
