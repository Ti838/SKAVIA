import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

class IncomingRequestCard extends StatelessWidget {
  final Map<String, dynamic> request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback? onChat;

  /// Gives up a booking the customer has not paid for yet.
  final VoidCallback? onCancel;

  const IncomingRequestCard({
    super.key,
    required this.request,
    required this.onAccept,
    required this.onDecline,
    this.onChat,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final price = (request['agreed_price'] as num?)?.toDouble();
    final rawScheduled = request['scheduled_at']?.toString().trim() ?? '';
    final parsedScheduled = DateTime.tryParse(rawScheduled);
    final scheduledLabel = parsedScheduled != null
        ? Formatters.formatDateTime(parsedScheduled.toLocal())
        : (rawScheduled.isNotEmpty
              ? rawScheduled
              : context.pick('Schedule not set', 'সময় ঠিক হয়নি'));
    final cleanNotes = (request['service_notes']?.toString() ?? '')
        .replaceFirst(RegExp(r'^\s*Addr:\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\|\s*Notes:\s*', caseSensitive: false), ' · ')
        .trim();
    // The server allows neither Accept nor Decline until the customer pays.
    final awaitingPayment = request['status'] == 'AwaitingPayment';

    return Container(
      margin: const EdgeInsets.only(bottom: AppDimensions.paddingMedium),
      padding: const EdgeInsets.all(AppDimensions.paddingMedium),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLarge),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: tokens.softBlueBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  request['category']?.toString() ??
                      context.pick('Service', 'সার্ভিস'),
                  style: AppTypography.caption.copyWith(
                    color: tokens.brandAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                price == null || price <= 0
                    ? context.pick('Quote pending', 'দাম ঠিক হয়নি')
                    : '৳ ${Formatters.localizeDigits(price.toStringAsFixed(0))}',
                style: AppTypography.titleLarge.copyWith(
                  fontWeight: FontWeight.w900,
                  color: tokens.brandAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.paddingMedium),

          Text(
            request['job_title']?.toString() ??
                context.pick('Service request', 'সার্ভিস অনুরোধ'),
            style: AppTypography.titleMedium.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.pick(
              'Client: ${request['client_name'] ?? "Customer"}',
              'গ্রাহক: ${request['client_name'] ?? "Customer"}',
            ),
            style: AppTypography.bodySmall.copyWith(
              color: tokens.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),

          Row(
            children: [
              Icon(
                Icons.location_on_rounded,
                size: 16,
                color: tokens.brandAccent,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  request['location']?.toString() ??
                      context.pick(
                        'Location not provided',
                        'ঠিকানা দেওয়া হয়নি',
                      ),
                  style: AppTypography.caption.copyWith(
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 16, color: tokens.brandAccent),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  scheduledLabel,
                  style: AppTypography.caption.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.paddingMedium),

          if (cleanNotes.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.subtleCardBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                border: Border.all(color: tokens.subtleBorder),
              ),
              child: Text(
                context.pick('Note: $cleanNotes', 'নোট: $cleanNotes'),
                style: AppTypography.bodySmall.copyWith(
                  fontStyle: FontStyle.italic,
                  color: tokens.secondaryText,
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.paddingMedium),
          ],

          if (onChat != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onChat,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(
                  awaitingPayment
                      ? context.pick('Open Booking Chat', 'বুকিং চ্যাট খুলুন')
                      : context.pick(
                          'Chat & Propose Quote',
                          'চ্যাট করে দামের প্রস্তাব দিন',
                        ),
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.brandAccent,
                  side: BorderSide(
                    color: tokens.brandAccent.withValues(alpha: 0.75),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (awaitingPayment && onCancel != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(
                  context.pick('Cancel this job', 'কাজটি বাতিল করুন'),
                ),
              ),
            ),
          if (awaitingPayment)
            Row(
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 18,
                  color: tokens.brandAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.pick(
                      'Waiting for customer payment',
                      'গ্রাহকের পেমেন্টের অপেক্ষায়',
                    ),
                    style: AppTypography.bodySmall.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final stackButtons =
                    constraints.maxWidth < 290 || textScale > 1.3;

                final declineBtn = OutlinedButton(
                  onPressed: onDecline,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.radiusMd,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    context.pick('Decline', 'ফিরিয়ে দিন'),
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                );

                final acceptBtn = AppButton(
                  text: context.pick('Accept Job', 'কাজ গ্রহণ করুন'),
                  onPressed: onAccept,
                );

                if (stackButtons) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      acceptBtn,
                      const SizedBox(height: 8),
                      declineBtn,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: declineBtn),
                    const SizedBox(width: AppDimensions.paddingMedium),
                    Expanded(flex: 2, child: acceptBtn),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
