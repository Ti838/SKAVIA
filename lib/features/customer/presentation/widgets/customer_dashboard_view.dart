import '../controllers/catalog_controller.dart';
import '../screens/category_catalog_screen.dart';

import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/radar_map_artwork_widget.dart';
import '../../../../shared/widgets/radar_map_sheet.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../../../shared/widgets/skavia_search_field.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../data/models/requirement_model.dart';
import 'active_booking_card.dart';
import 'business_dashboard_view.dart';
import 'dashboard_trust_safety_section.dart';
import 'featured_workers_section.dart';
import 'job_requirement_feed_card.dart';
import 'my_requirements_sheet.dart';
import 'popular_services_section.dart';
import '../../../../app/theme/skavia_surface_tokens.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../shared/widgets/brand_surface.dart';
import 'home_quick_actions.dart';

/// Role-aware Customer & Business/Organization Home Dashboard.
/// Strictly database-driven with zero fabricated counts, demo banners, or duplicate CTAs.
class CustomerDashboardView extends StatelessWidget {
  /// Shown at the top of the branded area.
  final Widget? topBar;
  final TextEditingController searchController;
  final String currentLocationZone;
  final String? userId;
  final String? userIdentifier;
  final String? userAvatarUrl;
  final bool isEnterpriseMode;
  final DashboardBusinessStats? businessStats;
  final Map<String, dynamic>? activeClientBooking;
  final VoidCallback onSelectServicesTab;
  final VoidCallback onOpenChat;
  final VoidCallback? onOpenProjectsTab;
  final VoidCallback onViewOtp;
  final VoidCallback? onOpenBooking;
  final VoidCallback onCallHelpline;
  final void Function(
    String serviceName,
    String categoryId,
    double startingRate,
  )
  onQuickBookService;

  /// Books the specialist picked on the radar map, not just their trade.
  final ValueChanged<RadarTechnician>? onBookTechnician;
  final int activeTechCount;
  final ValueChanged<String>? onLocationSelected;
  final List<JobRequirementItem> liveRequirements;

  const CustomerDashboardView({
    super.key,
    this.topBar,
    required this.searchController,
    required this.currentLocationZone,
    this.userId,
    required this.userIdentifier,
    this.userAvatarUrl,
    this.isEnterpriseMode = false,
    this.businessStats,
    required this.activeClientBooking,
    required this.onSelectServicesTab,
    required this.onOpenChat,
    this.onOpenProjectsTab,
    required this.onViewOtp,
    this.onOpenBooking,
    required this.onCallHelpline,
    required this.onQuickBookService,
    this.onBookTechnician,
    this.activeTechCount = 0,
    this.onLocationSelected,
    this.liveRequirements = const [],
  });

  Widget _searchField(
    BuildContext context,
    bool isBn,
    SkaviaSurfaceTokens tokens,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        boxShadow: brandCardShadow,
      ),
      child: SkaviaSearchField(
        controller: searchController,
        hintText: AppLanguageService.tr('search_hint'),
        onSubmitted: (query) {
          if (query.trim().isNotEmpty) {
            Navigator.pushNamed(
              context,
              AppRoutes.categoryCatalog,
              arguments: {'searchQuery': query.trim()},
            );
          }
        },
        trailing: IconButton(
          tooltip: isBn ? 'সার্ভিস ফিল্টার' : 'Browse services',
          icon: Icon(Icons.tune_rounded, color: tokens.secondaryText, size: 20),
          onPressed: onSelectServicesTab,
        ),
      ),
    );
  }

  /// Branded header with the search field over its edge, then the page.
  Widget _framed(
    BuildContext context, {
    required String title,
    required Widget overlapping,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrandOverlapHeader(
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?topBar,
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  topBar == null ? 20 : 8,
                  16,
                  18,
                ),
                child: Text(
                  title,
                  style: context.textTheme.headlineSmall?.copyWith(
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          overlapping: overlapping,
        ),
        ReadableWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;
    final l10n = context.l10n;
    final isBn = context.isBengali;

    // Business Client & Organization get their dedicated operational dashboard
    if (isEnterpriseMode) {
      return _framed(
        context,
        title: context.pick(
          'Your business, in one place',
          'আপনার ব্যবসা, এক জায়গায়',
        ),
        overlapping: _searchField(context, isBn, tokens),
        children: [
          BusinessDashboardView(
            stats: businessStats ?? const DashboardBusinessStats(),
            currentLocationZone: currentLocationZone,
            onSelectServicesTab: onSelectServicesTab,
            onOpenProjectsTab:
                onOpenProjectsTab ??
                () => Navigator.pushNamed(context, AppRoutes.projectDashboard),
          ),
          const SizedBox(height: 20),
          DashboardTrustSafetySection(
            userIdentifier: userIdentifier,
            onCallHelpline: onCallHelpline,
          ),
        ],
      );
    }

    final feedItems = liveRequirements.take(3).toList();

    return _framed(
      context,
      title: context.pick('What needs fixing?', 'কী ঠিক করতে হবে?'),
      overlapping: _searchField(context, isBn, tokens),
      children: [
        // 2. Active Booking Overview (only if a genuine booking exists)
        if (activeClientBooking != null) ...[
          ActiveBookingCard(
            booking: activeClientBooking!,
            locationZone: currentLocationZone,
            onViewOtp: onViewOtp,
            onOpenChat: onOpenChat,
            onOpenBooking: onOpenBooking,
          ),
          const SizedBox(height: 16),
        ],

        // 3. Services people ask for most
        HomeActionGrid(
          actions: homeServiceActions(context, onSeeAll: onSelectServicesTab),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            text: context.pick('Describe your job', 'আপনার কাজের কথা লিখুন'),
            icon: const Icon(Icons.edit_note_rounded, size: 22),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.postRequirement),
          ),
        ),
        const SizedBox(height: 18),
        const HomeBanners(),
        const SizedBox(height: 18),
        HomeActionGrid(
          filled: false,
          actions: [
            HomeAction(
              Icons.event_note_rounded,
              context.pick('My bookings', 'আমার বুকিং'),
              () => Navigator.pushNamed(context, AppRoutes.myBookings),
            ),
            if (userId != null && userId!.isNotEmpty)
              HomeAction(
                Icons.assignment_rounded,
                context.pick('My requests', 'আমার অনুরোধ'),
                () => MyRequirementsSheet.show(context, clientId: userId!),
              ),
            HomeAction(
              Icons.receipt_long_rounded,
              context.pick('Payments', 'পেমেন্ট'),
              () => Navigator.pushNamed(context, AppRoutes.transactionHistory),
            ),
            HomeAction(
              Icons.bookmark_rounded,
              context.pick('Saved', 'সেভ করা'),
              () => Navigator.pushNamed(context, AppRoutes.savedWorkers),
            ),
            HomeAction(
              Icons.auto_awesome_rounded,
              context.pick('Ask AI', 'AI-কে বলুন'),
              () => Navigator.pushNamed(
                context,
                AppRoutes.skaviaAi,
                arguments: {
                  'appContext': 'customer',
                  'workflowHint': 'customer_discovery',
                },
              ),
            ),
            HomeAction(
              Icons.groups_rounded,
              context.pick('Find a team', 'টিম খুঁজুন'),
              () => Navigator.pushNamed(context, AppRoutes.teamDiscovery),
            ),
            HomeAction(
              Icons.support_agent_rounded,
              context.pick('Get help', 'সাহায্য'),
              () => Navigator.pushNamed(context, AppRoutes.supportFaq),
            ),
            HomeAction(
              Icons.chat_bubble_rounded,
              context.pick('Messages', 'মেসেজ'),
              onOpenChat,
            ),
          ],
        ),
        const SizedBox(height: 24),

        // 4. Service Categories Grid
        PopularServicesSection(onSeeAll: onSelectServicesTab),
        const SizedBox(height: 20),

        // 5. Available Verified Specialists (Live Supabase Query)
        FeaturedWorkersSection(
          onSeeAll: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const CategoryCatalogScreen(
                initialViewMode: CatalogViewMode.specialists,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // 6. Live Dhaka Service Area Map Card
        RadarMapArtworkWidget(
          locationZone: currentLocationZone,
          activeTechCount: activeTechCount,
          onExpand: () => RadarMapSheet.show(
            context,
            locationZone: currentLocationZone,
            onLocationSelected: onLocationSelected,
            onSelectTechnician: onBookTechnician,
          ),
        ),
        const SizedBox(height: 20),

        // 7. Recent Marketplace Feed (Honest count only — zero fake "18+ Open")
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      l10n.homeRecentOpportunities,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (liveRequirements.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    SkaviaBadge(
                      label: '${liveRequirements.length}',
                      tone: SkaviaBadgeTone.primary,
                      compact: true,
                    ),
                  ],
                ],
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.liveJobFeed),
              child: Text(l10n.commonSeeAll),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (feedItems.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: tokens.cardBg,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.campaign_outlined,
                  size: 28,
                  color: tokens.mutedText,
                ),
                const SizedBox(height: 8),
                Text(
                  isBn ? 'এখনও কোনো পোস্ট নেই' : 'No posts yet',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isBn
                      ? 'প্রথম সার্ভিস রিকোয়েস্ট বা জব পোস্ট করুন।'
                      : 'Jobs that people post will show here.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.secondaryText,
                  ),
                ),
              ],
            ),
          )
        else
          ...feedItems.map(
            (job) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: JobRequirementFeedCard(job: job, onMessage: onOpenChat),
            ),
          ),
        const SizedBox(height: 16),

        // 8. Trust & Safety Support Section
        DashboardTrustSafetySection(
          userIdentifier: userIdentifier,
          onCallHelpline: onCallHelpline,
        ),
      ],
    );
  }
}
