import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Segment tab switcher (Direct vs Open Jobs) for IncomingRequestsScreen.
class IncomingRequestsSegmentHeader extends StatelessWidget {
  final int selectedSegment;
  final int directCount;
  final ValueChanged<int> onSegmentChanged;

  const IncomingRequestsSegmentHeader({
    super.key,
    required this.selectedSegment,
    required this.directCount,
    required this.onSegmentChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.paddingLarge,
            vertical: 4,
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: tokens.subtleCardBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => onSegmentChanged(0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selectedSegment == 0
                            ? tokens.cardBg
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        context.pick(
                          'Direct ($directCount)',
                          'সরাসরি (${Formatters.toBengaliDigits(directCount)})',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selectedSegment == 0
                              ? tokens.brandAccent
                              : tokens.secondaryText,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => onSegmentChanged(1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selectedSegment == 1
                            ? tokens.cardBg
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        context.pick('Open jobs', 'খোলা কাজ'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selectedSegment == 1
                              ? tokens.brandAccent
                              : tokens.secondaryText,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}
