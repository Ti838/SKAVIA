import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';

/// Rotating introduction to capabilities users can encounter in SKAVIA.
class AnimatedServiceShowcase extends StatefulWidget {
  final double height;

  const AnimatedServiceShowcase({super.key, this.height = 180});

  @override
  State<AnimatedServiceShowcase> createState() =>
      _AnimatedServiceShowcaseState();
}

class _AnimatedServiceShowcaseState extends State<AnimatedServiceShowcase> {
  late final PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  static const List<_ShowcaseItem> _items = [
    _ShowcaseItem(
      title: 'Browse Service Specialists',
      subtitle: 'Review real profiles and availability before requesting help',
      badge: 'Profile details',
      secondaryBadge: 'Availability varies',
      icon: Icons.engineering_rounded,
      primaryColor: Color(0xFF003399),
      accentColor: Color(0xFF3898EC),
    ),
    _ShowcaseItem(
      title: 'Booking Arrival Confirmation',
      subtitle: 'Follow the confirmation steps shown for your service request',
      badge: 'When provided for a booking',
      secondaryBadge: 'Check request details',
      icon: Icons.pin_rounded,
      primaryColor: Color(0xFF4F46E5),
      accentColor: Color(0xFF818CF8),
    ),
    _ShowcaseItem(
      title: 'Clear Payment Breakdown',
      subtitle: 'Supported payments use the backend-calculated 85 / 15 model',
      badge: '85% specialist · 15% platform',
      secondaryBadge: 'Gateway availability varies',
      icon: Icons.shield_rounded,
      primaryColor: Color(0xFF0D9488),
      accentColor: Color(0xFF14B8A6),
    ),
    _ShowcaseItem(
      title: 'Service Area Map',
      subtitle: 'Browse approximate areas from specialist profiles',
      badge: 'Area-level locations',
      secondaryBadge: 'Not live GPS tracking',
      icon: Icons.radar_rounded,
      primaryColor: Color(0xFFD97706),
      accentColor: Color(0xFFFBBF24),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoCycle();
  }

  void _startAutoCycle() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 3800), (timer) {
      if (!mounted) return;
      final nextPage = (_currentPage + 1) % _items.length;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;
    final shadowColor = tokens.brandAccent.withValues(
      alpha: isDark ? 0.24 : 0.08,
    );

    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.2);
    return Container(
      width: double.infinity,
      height: widget.height * (textScale <= 1.0 ? 1.0 : (textScale + 0.12)),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tokens.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            // Top Status Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: tokens.subtleCardBg,
                border: Border(bottom: BorderSide(color: tokens.border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: tokens.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'SKAVIA Service Marketplace',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tokens.brandAccent,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.subtleCardBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Local availability',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: tokens.secondaryText,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // PageView Spotlight Content
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Left Icon Orb
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [item.primaryColor, item.accentColor],
                            ),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: [
                              BoxShadow(
                                color: item.primaryColor.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(item.icon, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 14),

                        // Right Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.onSurface,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: tokens.secondaryText,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item.accentColor.withValues(
                                        alpha: isDark ? 0.18 : 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: item.accentColor.withValues(
                                          alpha: 0.35,
                                        ),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      item.badge,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? item.accentColor
                                            : item.primaryColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '• ${item.secondaryBadge}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Bottom Page Indicators
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_items.length, (index) {
                  final isActive = _currentPage == index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: isActive ? 18 : 6,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isActive ? tokens.brandAccent : tokens.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShowcaseItem {
  final String title;
  final String subtitle;
  final String badge;
  final String secondaryBadge;
  final IconData icon;
  final Color primaryColor;
  final Color accentColor;

  const _ShowcaseItem({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.secondaryBadge,
    required this.icon,
    required this.primaryColor,
    required this.accentColor,
  });
}
