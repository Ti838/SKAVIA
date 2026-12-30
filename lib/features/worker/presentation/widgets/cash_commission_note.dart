import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Says how commission owed from cash jobs gets cleared.
class CashCommissionNote extends StatelessWidget {
  final double due;

  const CashCommissionNote({super.key, required this.due});

  @override
  Widget build(BuildContext context) {
    final amount = Formatters.localizeDigits(due.toStringAsFixed(2));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colorScheme.outlineVariant),
      ),
      child: Text(
        context.pick(
          'You owe ৳ $amount commission from cash jobs. Send it to SKAVIA by '
              'bKash or cash (ask SKAVIA support where to send it) and keep the '
              'transaction ID or receipt. It clears once our finance team '
              'records it. Otherwise it is taken from your online earnings at '
              'your next payout.',
          'ক্যাশ কাজের ৳ $amount কমিশন বাকি আছে। বিকাশ বা নগদ টাকায় SKAVIA-কে '
              'পাঠান (কোথায় পাঠাবেন তা SKAVIA সাপোর্ট থেকে জেনে নিন) এবং '
              'ট্রানজ্যাকশন আইডি বা রসিদ রাখুন। আমাদের ফাইন্যান্স টিম রেকর্ড করলে '
              'বাকি মিটে যাবে। না পাঠালে পরের পেআউটের সময় অনলাইন আয় থেকে কেটে '
              'নেওয়া হবে।',
        ),
        style: const TextStyle(fontSize: 12.5, height: 1.4),
      ),
    );
  }
}
