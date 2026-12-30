import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/brand_surface.dart';

/// The customer's current booking, with a way into its full status screen.
class ActiveBookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final String locationZone;
  final VoidCallback onViewOtp;
  final VoidCallback onOpenChat;
  final VoidCallback? onOpenBooking;

  const ActiveBookingCard({
    super.key,
    required this.booking,
    required this.locationZone,
    required this.onViewOtp,
    required this.onOpenChat,
    this.onOpenBooking,
  });

  @override
  Widget build(BuildContext context) {
    final isBn = context.isBengali;
    final status = booking['status']?.toString() ?? 'In Progress';
    final rawNotes =
        booking['service_notes']?.toString() ?? 'Service in Progress';
    final notes = rawNotes
        .replaceFirst(RegExp(r'^\s*Addr:\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\|\s*Notes:\s*', caseSensitive: false), ' · ')
        .trim();
    final canShowOtp = status == 'Accepted' || status == 'In Progress';
    final price = (booking['agreed_price'] as num?)?.toDouble() ?? 0.0;
    final worker = booking['worker_profiles'];
    final techName =
        worker?['users']?['full_name']?.toString() ??
        context.pick('Specialist', 'বিশেষজ্ঞ');
    final techPhone =
        worker?['users']?['phone']?.toString() ??
        worker?['users']?['phone_number']?.toString() ??
        '';

    return BrandSurface(
      borderRadius: BorderRadius.circular(24),
      ribbonWidth: 210,
      ribbonTop: -30,
      ribbonRight: -50,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpenBooking,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                context.statusLabel(status),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      price > 0
                          ? Formatters.formatCurrency(price)
                          : (isBn ? 'দাম ঠিক হয়নি' : 'Price not agreed'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  notes,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  isBn
                      ? '$techName, $locationZone'
                      : '$techName, $locationZone',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 14),
                RibbonProgress(
                  step: switch (status) {
                    'Completed' => 3,
                    'In Progress' => 2,
                    'Accepted' => 1,
                    _ => 0,
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryRoyal,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                        icon: Icon(
                          canShowOtp
                              ? Icons.key_rounded
                              : Icons.chat_bubble_outline_rounded,
                          size: 16,
                        ),
                        label: Text(
                          canShowOtp
                              ? (isBn ? 'কাজ শেষের কোড' : 'Completion code')
                              : (isBn
                                    ? 'দাম ঠিক করতে চ্যাট করুন'
                                    : 'Message to agree price'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: canShowOtp ? onViewOtp : onOpenChat,
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Only offer a call when there is a number to call.
                    if (techPhone.isNotEmpty)
                      IconButton(
                        tooltip: isBn ? 'কল করুন' : 'Call',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(
                          Icons.phone_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        onPressed: () async {
                          final uri = Uri(scheme: 'tel', path: techPhone);
                          if (await canLaunchUrl(uri)) launchUrl(uri);
                        },
                      ),
                    const SizedBox(width: 6),
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      tooltip: isBn ? 'চ্যাট' : 'Chat',
                      onPressed: onOpenChat,
                    ),
                  ],
                ),
                if (onOpenBooking != null)
                  TextButton.icon(
                    onPressed: onOpenBooking,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(
                      isBn ? 'বুকিংয়ের বিস্তারিত দেখুন' : 'View booking',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
