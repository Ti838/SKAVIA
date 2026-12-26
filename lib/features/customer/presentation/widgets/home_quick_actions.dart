import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../shared/widgets/brand_surface.dart';

class HomeAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const HomeAction(this.icon, this.label, this.onTap);
}

/// Grid of round shortcuts, four in a row on a normal phone.
class HomeActionGrid extends StatelessWidget {
  final List<HomeAction> actions;

  /// Solid ribbon colours for services, pale circles for account shortcuts.
  final bool filled;

  const HomeActionGrid({super.key, required this.actions, this.filled = true});

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(24),
        boxShadow: context.isDarkMode ? null : brandCardShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final columns = scale > 1.6
              ? 2
              : (scale > 1.25 || constraints.maxWidth < 280
                    ? 3
                    : (constraints.maxWidth >= 620 && actions.length >= 7
                          ? actions.length
                          : 4));
          return Wrap(
            runSpacing: 6,
            children: [
              for (final (index, action) in actions.indexed)
                SizedBox(
                  width: constraints.maxWidth / columns,
                  child: InkWell(
                    onTap: action.onTap,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 7,
                        horizontal: 3,
                      ),
                      child: Column(
                        children: [
                          if (filled)
                            RibbonIcon(action.icon, tone: index % 4)
                          else
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.softBlueBg,
                              ),
                              child: Icon(
                                action.icon,
                                size: 23,
                                color: tokens.brandAccent,
                              ),
                            ),
                          const SizedBox(height: 7),
                          Text(
                            action.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: context.textTheme.labelMedium?.copyWith(
                              fontSize: 12.5,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: context.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Soft shadow tinted with the brand's royal instead of grey.
const List<BoxShadow> brandCardShadow = [
  BoxShadow(color: Color(0x140134AB), blurRadius: 24, offset: Offset(0, 8)),
];

/// The jobs people ask for most. Each one opens a request that is already
/// about that job, so it works before any fixed-price service is published.
List<HomeAction> homeServiceActions(
  BuildContext context, {
  required VoidCallback onSeeAll,
}) {
  HomeAction service(
    IconData icon,
    String en,
    String bn, {
    String? categoryId,
  }) {
    final label = context.pick(en, bn);
    return HomeAction(
      icon,
      label,
      () => Navigator.pushNamed(
        context,
        AppRoutes.postRequirement,
        arguments: {'categoryId': categoryId, 'initialTitle': label},
      ),
    );
  }

  return [
    service(
      Icons.bolt_rounded,
      'Electrical',
      'ইলেকট্রিক',
      categoryId: 'cat_electrical',
    ),
    service(
      Icons.ac_unit_rounded,
      'AC service',
      'এসি সার্ভিস',
      categoryId: 'cat_ac_hvac',
    ),
    service(
      Icons.water_drop_rounded,
      'Plumbing',
      'প্লাম্বিং',
      categoryId: 'cat_plumbing',
    ),
    service(
      Icons.carpenter_rounded,
      'Carpentry',
      'কাঠের কাজ',
      categoryId: 'cat_civil_carpentry',
    ),
    service(Icons.cleaning_services_rounded, 'Cleaning', 'পরিষ্কার'),
    service(
      Icons.videocam_rounded,
      'CCTV',
      'সিসিটিভি',
      categoryId: 'cat_it_creative',
    ),
    service(Icons.local_shipping_rounded, 'Moving', 'বাসা বদল'),
    HomeAction(
      Icons.grid_view_rounded,
      context.pick('See all', 'সব দেখুন'),
      onSeeAll,
    ),
  ];
}

class _Banner {
  final IconData icon;
  final String title;
  final String text;
  final Color background;
  final Color ink;
  final VoidCallback onTap;

  const _Banner(
    this.icon,
    this.title,
    this.text,
    this.background,
    this.ink,
    this.onTap,
  );
}

/// Swipeable banners about how SKAVIA works.
class HomeBanners extends StatefulWidget {
  const HomeBanners({super.key});

  @override
  State<HomeBanners> createState() => _HomeBannersState();
}

class _HomeBannersState extends State<HomeBanners> {
  final _controller = PageController(viewportFraction: 0.92);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void open(String route, [Object? arguments]) =>
        Navigator.pushNamed(context, route, arguments: arguments);
    final banners = [
      _Banner(
        Icons.lock_rounded,
        context.pick('Pay when it is right', 'কাজ ঠিক হলে তবেই টাকা'),
        context.pick(
          'We hold your payment until you have checked the work.',
          'কাজ দেখে নেওয়া পর্যন্ত আপনার টাকা আমরা ধরে রাখি।',
        ),
        AppColors.mint,
        AppColors.ink,
        () => open(AppRoutes.supportFaq),
      ),
      _Banner(
        Icons.groups_rounded,
        context.pick('A bigger job?', 'বড় কাজ আছে?'),
        context.pick(
          'Find a team for your shop, office or site.',
          'দোকান, অফিস বা সাইটের জন্য টিম খুঁজুন।',
        ),
        const Color(0xFF0150C8),
        Colors.white,
        () => open(AppRoutes.teamDiscovery),
      ),
      _Banner(
        Icons.handyman_rounded,
        context.pick('Have a skill?', 'কোনো কাজ জানেন?'),
        context.pick(
          'Take jobs near you and keep 85% of each one.',
          'কাছের কাজ নিন, প্রতিটির ৮৫% আপনার।',
        ),
        AppColors.ink,
        Colors.white,
        () => open(AppRoutes.workerProfile, {'isEdit': true}),
      ),
    ];
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

    return Column(
      children: [
        SizedBox(
          height: 34 + 82 * scale,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (page) => setState(() => _page = page),
            itemCount: banners.length,
            itemBuilder: (context, index) {
              final banner = banners[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Material(
                  color: banner.background,
                  borderRadius: BorderRadius.circular(24),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: banner.onTap,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  banner.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.textTheme.titleMedium
                                      ?.copyWith(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: banner.ink,
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Flexible(
                                  child: Text(
                                    banner.text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.textTheme.bodySmall
                                        ?.copyWith(
                                          fontSize: 13,
                                          height: 1.35,
                                          color: banner.ink,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(banner.icon, size: 52, color: banner.ink),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < banners.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i == _page
                        ? context.skavia.brandAccent
                        : context.skavia.border,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
