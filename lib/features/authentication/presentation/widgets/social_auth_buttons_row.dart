import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/extensions/context_extensions.dart';

/// Reusable social authentication button (Google One-Tap / OAuth)
class SocialAuthButtonsRow extends StatelessWidget {
  final VoidCallback? onGoogleSignIn;
  final bool isLoading;

  const SocialAuthButtonsRow({
    super.key,
    required this.onGoogleSignIn,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;

    return Column(
      children: [
        // "or continue with" Divider
        Row(
          children: [
            Expanded(child: Divider(color: colorScheme.outlineVariant)),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  l10n.authOrContinueWith,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Expanded(child: Divider(color: colorScheme.outlineVariant)),
          ],
        ),
        const SizedBox(height: 18),

        // Google Full-Width Pill Button
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: isLoading ? null : onGoogleSignIn,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                backgroundColor: isDark
                    ? colorScheme.surfaceContainerHighest
                    : Colors.white,
                foregroundColor: colorScheme.onSurface,
                side: BorderSide(color: colorScheme.outlineVariant, width: 1.2),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppDimensions.roundedControl,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    AppAssets.googleLogo,
                    height: 20,
                    width: 20,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.g_mobiledata_rounded,
                      color: Color(0xFFEA4335),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      l10n.authContinueWithGoogle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
