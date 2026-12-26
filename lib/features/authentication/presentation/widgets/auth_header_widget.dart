import 'package:flutter/material.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../shared/widgets/brand_surface.dart';

/// Branded heading of the sign-in and sign-up screens.
class AuthHeaderWidget extends StatelessWidget {
  final String title;
  final String subtitle;

  const AuthHeaderWidget({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    // The brand is already beside the form there.
    if (AuthSplitLayout.isWide(context)) {
      return SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: context.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(subtitle, style: context.textTheme.bodyLarge),
          ],
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: BrandSurface(
        borderRadius: BorderRadius.circular(28),
        ribbonWidth: 260,
        ribbonTop: -30,
        ribbonRight: -60,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandLockup(),
              const SizedBox(height: 28),
              Text(
                title,
                style: context.textTheme.headlineSmall?.copyWith(
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On tablets held sideways and computers, puts the brand beside the form
/// instead of stretching a phone page. Phones get [child] alone.
class AuthSplitLayout extends StatelessWidget {
  final Widget child;

  const AuthSplitLayout({super.key, required this.child});

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 900;

  @override
  Widget build(BuildContext context) {
    if (!isWide(context)) return child;
    return Row(
      children: [
        Expanded(
          child: BrandSurface(
            ribbonWidth: 720,
            ribbonTop: -60,
            ribbonRight: -160,
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsets.all(48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const BrandLockup(),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Text(
                        context.pick(
                          'Skilled help for your home and business.',
                          'ঘর ও ব্যবসার কাজে দক্ষ মানুষ।',
                        ),
                        style: context.textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// The emblem on a white tile with the name beside it, for royal surfaces.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Hero(
            tag: 'app_logo',
            child: Image.asset(
              AppAssets.emblem,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(Icons.engineering_rounded),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            AppStrings.appName,
            style: context.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
