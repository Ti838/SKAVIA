import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/models/booking_quote_model.dart';

class BookingQuoteCard extends StatelessWidget {
  final BookingQuoteModel quote;
  final bool isCurrentUserCustomer;
  final bool isBusy;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onCounterOrRevise;

  const BookingQuoteCard({
    super.key,
    required this.quote,
    required this.isCurrentUserCustomer,
    this.isBusy = false,
    this.onAccept,
    this.onReject,
    this.onCounterOrRevise,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isBn = context.isBengali;

    Color badgeBg;
    Color badgeFg;
    String statusText;
    switch (quote.status) {
      case 'Accepted':
        badgeBg = AppColors.successContainerLight;
        badgeFg = AppColors.onSuccessContainerLight;
        statusText = isBn ? 'গৃহীত' : 'Accepted';
        break;
      case 'Rejected':
        badgeBg = AppColors.errorContainerLight;
        badgeFg = AppColors.error;
        statusText = isBn ? 'প্রত্যাখ্যাত' : 'Rejected';
        break;
      case 'Countered':
        badgeBg = tokens.softVioletBg;
        badgeFg = AppColors.secondaryViolet;
        statusText = isBn ? 'পাল্টা প্রস্তাব' : 'Countered';
        break;
      case 'Expired':
        badgeBg = tokens.subtleCardBg;
        badgeFg = tokens.secondaryText;
        statusText = isBn ? 'মেয়াদোত্তীর্ণ' : 'Expired';
        break;
      default:
        badgeBg = AppColors.warningContainerLight;
        badgeFg = AppColors.onWarningContainerLight;
        statusText = isBn ? 'অপেক্ষমাণ' : 'Pending';
    }

    final headerTitle = quote.isWorkerProposal
        ? (isBn ? 'বিশেষজ্ঞের মূল্য প্রস্তাব' : 'Specialist Price Proposal')
        : (isBn ? 'গ্রাহকের পাল্টা প্রস্তাব' : 'Customer Counter-Offer');

    final canCustomerAct =
        isCurrentUserCustomer && quote.isPending && quote.isWorkerProposal;
    final canWorkerAct =
        !isCurrentUserCustomer && quote.isPending && quote.isCustomerCounter;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      constraints: const BoxConstraints(maxWidth: 320),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: quote.isAccepted
              ? AppColors.success
              : (quote.isPending ? tokens.brandAccent : tokens.border),
          width: quote.isAccepted || quote.isPending ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.request_quote_rounded,
                size: 18,
                color: tokens.brandAccent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  headerTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: tokens.secondaryText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            Formatters.formatCurrency(quote.amountBdt, useBnDigits: isBn),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: colorScheme.onSurface,
            ),
          ),
          if (quote.breakdown != null &&
              quote.breakdown!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              quote.breakdown!,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurface,
                height: 1.35,
              ),
            ),
          ],
          if (quote.terms != null && quote.terms!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${isBn ? 'শর্তাবলী' : 'Terms'}: ${quote.terms!}',
              style: TextStyle(fontSize: 12, color: tokens.secondaryText),
            ),
          ],
          if (canCustomerAct || canWorkerAct) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canCustomerAct && onAccept != null)
                  ElevatedButton.icon(
                    onPressed: isBusy ? null : onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                    ),
                    label: Text(
                      isBn ? 'গ্রহণ করুন' : 'Accept',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (onCounterOrRevise != null)
                  OutlinedButton(
                    onPressed: isBusy ? null : onCounterOrRevise,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      canCustomerAct
                          ? (isBn ? 'পাল্টা প্রস্তাব' : 'Counter')
                          : (isBn ? 'নতুন প্রস্তাব দিন' : 'Revise Quote'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (onReject != null)
                  TextButton(
                    onPressed: isBusy ? null : onReject,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    child: Text(
                      isBn ? 'বাতিল' : 'Reject',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
