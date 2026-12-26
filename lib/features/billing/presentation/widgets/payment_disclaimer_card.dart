import 'package:flutter/material.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';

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
                    ? context.pick(
                        'SSLCommerz Sandbox Checkout: Verified via backend IPN webhook. No real funds are charged during sandbox testing.',
                        'SSLCommerz স্যান্ডবক্স পেমেন্ট: সার্ভারের মাধ্যমে যাচাই হয়। পরীক্ষার সময় আসল টাকা কাটা হয় না।',
                      )
                    : context.pick(
                        'SSLCommerz Verified Payment: Gateway transactions are verified server-side and job completion is confirmed by your 4-digit Job OTP.',
                        'SSLCommerz যাচাইকৃত পেমেন্ট: লেনদেন সার্ভারে যাচাই হয় এবং আপনার ৪-সংখ্যার কাজ শেষের কোড দিয়ে কাজ শেষ হওয়া নিশ্চিত হয়।',
                      ),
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
        border: Border.all(color: tokens.success.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.handshake_rounded, color: tokens.success, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.pick(
                'Cash on Service Delivery: Pay the verified technician directly in cash only after physical inspection and full satisfaction.',
                'কাজ শেষে নগদ পরিশোধ: কাজ নিজে দেখে সন্তুষ্ট হওয়ার পরই যাচাইকৃত টেকনিশিয়ানকে সরাসরি নগদ টাকা দিন।',
              ),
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
