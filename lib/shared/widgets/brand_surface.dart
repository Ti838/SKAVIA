import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/app_assets.dart';

/// Fills that follow the logo's ribbon from royal to teal.
const List<LinearGradient> ribbonGradients = [
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0245D9), Color(0xFF0134AB)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0176DA), Color(0xFF0150C8)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0597C4), Color(0xFF016FB8)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0BB5AB), Color(0xFF057F9C)],
  ),
];

/// Royal surface with the logo's ribbon running off its right side.
/// Everything placed on it should be white.
class BrandSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  /// Width of the ribbon artwork and how far it hangs over the edges.
  final double ribbonWidth;
  final double ribbonTop;
  final double ribbonRight;

  /// When set, the surface fills the width and pads its child.
  final EdgeInsetsGeometry? padding;

  const BrandSurface({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.ribbonWidth = 300,
    this.ribbonTop = -70,
    this.ribbonRight = -70,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    return ClipRRect(
      borderRadius: borderRadius,
      child: ColoredBox(
        color: AppColors.primaryRoyal,
        child: Stack(
          children: [
            Positioned(
              top: ribbonTop,
              right: ribbonRight,
              width: ribbonWidth,
              child: ExcludeSemantics(
                child: Image.asset(
                  AppAssets.brandRibbon,
                  width: ribbonWidth,
                  cacheWidth: (ribbonWidth * dpr).round().clamp(64, 1200),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            // Keeps text on the left readable where the ribbon passes under it.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    stops: [0.35, 0.65, 1],
                    colors: [
                      AppColors.primaryRoyal,
                      Color(0xB30134AB),
                      Color(0x000134AB),
                    ],
                  ),
                ),
              ),
            ),
            if (padding == null)
              child
            else
              Container(width: double.infinity, padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// A branded header whose last element hangs half over its lower edge.
/// It sizes itself to its content, so large text never leaves the surface.
class BrandOverlapHeader extends StatelessWidget {
  final Widget header;
  final Widget overlapping;
  final double overlap;

  const BrandOverlapHeader({
    super.key,
    required this.header,
    required this.overlapping,
    this.overlap = 26,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          bottom: overlap,
          child: const BrandSurface(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ribbonWidth: 330,
            ribbonTop: -40,
            ribbonRight: -90,
            child: SizedBox.expand(),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Same width as the page below, so both start on one line.
            ReadableWidth(
              child: SizedBox(width: double.infinity, child: header),
            ),
            ReadableWidth(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: overlapping,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Keeps cards and buttons a comfortable width on tablets and computers.
class ReadableWidth extends StatelessWidget {
  final Widget child;

  const ReadableWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 880),
      child: child,
    ),
  );
}

/// White icon on a circle in one of the ribbon's colours.
class RibbonIcon extends StatelessWidget {
  final IconData icon;
  final int tone;
  final double size;

  const RibbonIcon(this.icon, {super.key, this.tone = 0, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: ribbonGradients[tone % ribbonGradients.length],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.48),
    );
  }
}

/// A job's progress drawn as the logo: three people on one ribbon, ending in
/// the arrow. [step] runs from 0 (requested) to 3 (finished).
class RibbonProgress extends StatelessWidget {
  final int step;

  const RibbonProgress({super.key, required this.step});

  @override
  Widget build(BuildContext context) {
    final current = step.clamp(0, 3);
    const colors = [Color(0xFF7FB2FF), Color(0xFF35C6E8), AppColors.mint];
    final rest = Colors.white.withValues(alpha: 0.28);
    return ExcludeSemantics(
      child: SizedBox(
        height: 24,
        child: Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                width: i == current ? 20 : 14,
                height: i == current ? 20 : 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= current ? colors[i] : rest,
                  border: i == current
                      ? Border.all(color: Colors.white, width: 4)
                      : null,
                ),
              ),
              Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: i < current ? null : rest,
                    gradient: i < current
                        ? LinearGradient(
                            colors: [
                              colors[i],
                              i < 2 ? colors[i + 1] : colors[i],
                            ],
                          )
                        : null,
                  ),
                ),
              ),
            ],
            Icon(
              Icons.north_east_rounded,
              size: 24,
              color: current == 3 ? AppColors.mint : rest,
            ),
          ],
        ),
      ),
    );
  }
}
