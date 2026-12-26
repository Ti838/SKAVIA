import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../data/repositories/booking_history_repository.dart';

/// One booking in the bookings list.
class BookingSummaryCard extends StatelessWidget {
  final BookingSummary booking;
  final String slotText;
  final VoidCallback onOpen;
  final VoidCallback? onBookAgain;
  final VoidCallback? onReview;

  const BookingSummaryCard({
    super.key,
    required this.booking,
    required this.slotText,
    required this.onOpen,
    this.onBookAgain,
    this.onReview,
  });

  SkaviaBadgeTone get _tone => switch (booking.status) {
    'Completed' => SkaviaBadgeTone.success,
    'Cancelled' || 'Canceled' || 'Rejected' => SkaviaBadgeTone.error,
    'Requested' || 'AwaitingPayment' => SkaviaBadgeTone.warning,
    _ => SkaviaBadgeTone.primary,
  };

  Widget _line(BuildContext context, IconData icon, String text) {
    final color = context.skavia.secondaryText;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final name = context.localized(booking.otherPartyName);
    final title = booking.title.isEmpty
        ? context.pick('Booking', 'বুকিং')
        : booking.title;

    return Material(
      color: tokens.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        side: BorderSide(color: tokens.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatar(
                    imageUrl: booking.otherPartyAvatar,
                    name: name,
                    radius: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: tokens.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: tokens.mutedText),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SkaviaBadge(
                    label: context.statusLabel(booking.status),
                    tone: _tone,
                    compact: true,
                  ),
                  Text(
                    booking.agreedPrice > 0
                        ? Formatters.formatCurrency(booking.agreedPrice)
                        : context.pick('Price not agreed', 'দাম ঠিক হয়নি'),
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: booking.agreedPrice > 0
                          ? null
                          : tokens.secondaryText,
                    ),
                  ),
                ],
              ),
              if (slotText.isNotEmpty)
                _line(context, Icons.schedule_rounded, slotText),
              if (booking.location.isNotEmpty)
                _line(context, Icons.location_on_outlined, booking.location),
              if (onBookAgain != null || onReview != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (onReview != null)
                      OutlinedButton(
                        onPressed: onReview,
                        child: Text(context.pick('Rate', 'রেটিং দিন')),
                      ),
                    if (onBookAgain != null)
                      OutlinedButton(
                        onPressed: onBookAgain,
                        child: Text(
                          context.pick('Book again', 'আবার বুক করুন'),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
