import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';

/// Reusable pill switch toggle across Email Password, Email OTP, and Phone OTP login modes.
class LoginMethodToggle extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onMethodSelected;

  const LoginMethodToggle({
    super.key,
    required this.selectedIndex,
    required this.onMethodSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isBn = context.isBengali;

    final tabs = [
      (0, isBn ? 'পাসওয়ার্ড' : 'Password'),
      (1, isBn ? 'ইমেইল ওটিপি' : 'Email OTP'),
      (2, isBn ? 'ফোন ওটিপি' : 'Phone OTP'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerHighest
            : const Color(0xFFF1F5F9),
        borderRadius: AppDimensions.roundedPill,
      ),
      child: Row(
        children: tabs.map((tab) {
          final isSelected = selectedIndex == tab.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () => onMethodSelected(tab.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? colorScheme.surface : Colors.white)
                      : Colors.transparent,
                  borderRadius: AppDimensions.roundedPill,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.25 : 0.06,
                            ),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tab.$2,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
