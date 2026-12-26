import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Trust, Turnkey Hub Banner, and Verified Safety widgets for Dashboard
class DashboardTrustSafetySection extends StatelessWidget {
  final String? userIdentifier;
  final VoidCallback onCallHelpline;

  const DashboardTrustSafetySection({
    super.key,
    required this.userIdentifier,
    required this.onCallHelpline,
  });

  void _showTrustDialog(BuildContext context, String title, String body) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Text(
          body,
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              pickText('Understood', 'বুঝেছি'),
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final tokens = context.skavia;
    return Material(
      color: tokens.cardBg,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: tokens.brandAccent, size: 24),
              const SizedBox(height: 6),
              Text(
                title,
                style: context.textTheme.labelMedium?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // One team for a whole fit-out
        BrandSurface(
          borderRadius: BorderRadius.circular(24),
          ribbonWidth: 190,
          ribbonTop: -34,
          ribbonRight: -40,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.projectDashboard),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 72, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppLanguageService.tr('turnkey_title'),
                      style: context.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppLanguageService.tr('turnkey_desc'),
                      style: context.textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Trust Safety Strip
        Row(
          children: [
            Expanded(
              child: _buildTrustItem(
                context,
                icon: Icons.shield_rounded,
                title: AppLanguageService.tr('nid_verified'),
                onTap: () => _showTrustDialog(
                  context,
                  context.pick(
                    'How we check specialists',
                    'আমরা যেভাবে কর্মী যাচাই করি',
                  ),
                  context.pick(
                    'A Verified badge means our team has reviewed the national ID this person sent us. Look for it before you book.',
                    'ভেরিফায়েড ব্যাজ মানে আমরা তাঁর জাতীয় পরিচয়পত্র যাচাই করেছি। বুক করার আগে প্রোফাইলে ব্যাজটি দেখে নিন।',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTrustItem(
                context,
                icon: Icons.lock_outline_rounded,
                title: AppLanguageService.tr('escrow_protected'),
                onTap: () => _showTrustDialog(
                  context,
                  context.pick(
                    'We hold your payment',
                    'আপনার টাকা আমরা ধরে রাখি',
                  ),
                  context.pick(
                    'We hold your payment while the work is done. Check the work first, then share your completion code. That code releases the money to the specialist.',
                    'কাজ চলার সময় আপনার টাকা আমাদের কাছে থাকে। আগে কাজ দেখে নিন, তারপর কাজ শেষের কোড দিন। ওই কোড দিলেই কর্মী টাকা পান।',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTrustItem(
                context,
                icon: Icons.support_agent_rounded,
                title: AppLanguageService.tr('helpline'),
                onTap: onCallHelpline,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// City Bank-Style KYC Trust Card (Default when no active job)
class KycTrustCard extends StatelessWidget {
  final String? userIdentifier;

  const KycTrustCard({super.key, required this.userIdentifier});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerHighest
            : AppColors.sheetSurfaceSubtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.verified_user_rounded,
              color: isDark ? colorScheme.primary : AppColors.primaryRoyal,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        AppLanguageService.tr('verified_shield'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.successGreen,
                      size: 14,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  context.pick(
                    'Connected as ${userIdentifier ?? 'Active User'} • ${AppLanguageService.tr('escrow_active')}',
                    '${userIdentifier ?? 'Active User'} হিসেবে যুক্ত • ${AppLanguageService.tr('escrow_active')}',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
