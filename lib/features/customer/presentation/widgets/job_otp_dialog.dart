import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Modal dialog displaying 4-digit job security OTP for Escrow release.
class JobOtpDialog extends StatelessWidget {
  final String bookingId;
  final String otpCode;

  const JobOtpDialog({
    super.key,
    required this.bookingId,
    required this.otpCode,
  });

  static void show(
    BuildContext context, {
    required String bookingId,
    required String otpCode,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => JobOtpDialog(bookingId: bookingId, otpCode: otpCode),
    );
  }

  /// Loads the code from the server and shows it. If it can't be loaded, says so
  /// and offers a retry instead of showing a code that would not work.
  static Future<void> loadAndShow(
    BuildContext context, {
    required String bookingId,
  }) async {
    var otp = '';
    final client = tryGetSupabaseClient();
    if (client != null && UuidUtil.isValidUuid(bookingId)) {
      try {
        final raw = await client.rpc(
          'get_client_job_otp',
          params: {'p_service_request_id': bookingId},
        );
        if (raw is Map && raw['success'] == true) {
          otp = raw['otp']?.toString().trim() ?? '';
        }
      } catch (_) {}
    }
    if (!context.mounted) return;
    if (otp.isEmpty) {
      final isBn = context.isBengali;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBn
                ? 'কোডটি লোড করা যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।'
                : "Couldn't load your code. Check your connection and try again.",
          ),
          action: SnackBarAction(
            label: isBn ? 'আবার' : 'Retry',
            onPressed: () {
              if (context.mounted) loadAndShow(context, bookingId: bookingId);
            },
          ),
        ),
      );
      return;
    }
    show(context, bookingId: bookingId, otpCode: otp);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;

    return AlertDialog(
      backgroundColor: tokens.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.shield_rounded, color: tokens.brandAccent, size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.pick('Job Security OTP', 'কাজ শেষের কোড'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.isBengali
                  ? 'কাজ শেষ হয়েছে কি না দেখে নেওয়ার পরই কোডটি দিন। কোড দিলে বিশেষজ্ঞের পেমেন্ট ছাড় হয়ে যাবে।'
                  : 'Share this code only after you have checked the finished work. Sharing it releases the payment to your specialist.',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: tokens.softPeachBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.accentPeach.withValues(alpha: 0.65),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  otpCode,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 10,
                    color: tokens.brandAccent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              context.pick(
                'Protects your Escrow deposit until work is verified.',
                'কাজ যাচাই না হওয়া পর্যন্ত আপনার এসক্রোর টাকা সুরক্ষিত রাখে।',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.successGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            context.pick('Dismiss', 'বন্ধ করুন'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
