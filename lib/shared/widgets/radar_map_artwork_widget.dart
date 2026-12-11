import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:latlong2/latlong.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/services/app_language_service.dart';
import '../../../core/services/location_service.dart';
import 'skavia_map_tiles.dart';

/// Interactive-preview map card powered by cached OpenFreeMap vector styles.
/// Tapping anywhere expands the full interactive [RadarMapSheet].
class RadarMapArtworkWidget extends StatefulWidget {
  final String locationZone;
  final int activeTechCount;
  final VoidCallback? onExpand;

  const RadarMapArtworkWidget({
    super.key,
    required this.locationZone,
    this.activeTechCount = 0,
    this.onExpand,
  });

  @override
  State<RadarMapArtworkWidget> createState() => _RadarMapArtworkWidgetState();
}

class _RadarMapArtworkWidgetState extends State<RadarMapArtworkWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  final MapController _mapController = MapController();
  late LatLng _centerCoords;
  bool _hasGpsLock = false;
  bool _mapReady = false;
  SkaviaMapStyle? _requestedStyle;
  SkaviaMapStyle? _loadedStyle;
  String? _requestedLanguage;
  String? _loadedLanguage;
  vt.Style? _vectorStyle;
  bool _isLoadingStyle = false;
  bool _styleLoadFailed = false;
  int _fallbackTileErrorCount = 0;
  int _fallbackTileRevision = 0;

  @override
  void initState() {
    super.initState();
    _centerCoords = SkaviaMapTiles.resolveZoneCoordinates(widget.locationZone);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _syncLiveGps();
  }

  void _moveCamera(LatLng coords, double zoom) {
    if (!mounted || !_mapReady) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) return;
      try {
        _mapController.move(coords, zoom);
      } catch (_) {}
    });
  }

  void _ensureMapStyleLoaded(SkaviaMapStyle style, String language) {
    if (_requestedStyle == style &&
        _requestedLanguage == language &&
        (_isLoadingStyle ||
            (_loadedStyle == style && _loadedLanguage == language) ||
            (_styleLoadFailed && _loadedLanguage == language))) {
      return;
    }
    _requestedStyle = style;
    _requestedLanguage = language;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _requestedStyle != style ||
          _requestedLanguage != language) {
        return;
      }
      _loadMapStyle(style, language);
    });
  }

  Future<void> _loadMapStyle(SkaviaMapStyle style, String language) async {
    if (!mounted ||
        _requestedStyle != style ||
        _requestedLanguage != language) {
      return;
    }
    setState(() {
      _isLoadingStyle = true;
      _styleLoadFailed = false;
    });
    try {
      final styleData = await vt.StyleReader(
        uri: SkaviaMapTiles.styleUri(style),
        language: language,
        headers: kIsWeb
            ? const {}
            : const {
                'User-Agent': 'SKAVIA-Mobile (https://skavia-bd.vercel.app)',
              },
        cache: true,
      ).read();
      if (!mounted ||
          _requestedStyle != style ||
          _requestedLanguage != language) {
        styleData.dispose();
        return;
      }
      final previousStyle = _vectorStyle;
      setState(() {
        _vectorStyle = styleData;
        _loadedStyle = style;
        _loadedLanguage = language;
        _isLoadingStyle = false;
        _styleLoadFailed = false;
        _fallbackTileErrorCount = 0;
      });
      if (previousStyle != null && previousStyle != styleData) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => previousStyle.dispose(),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('[Map Preview] OpenFreeMap load failed: $error\n$stackTrace');
      if (!mounted ||
          _requestedStyle != style ||
          _requestedLanguage != language) {
        return;
      }
      final previousStyle = _vectorStyle;
      setState(() {
        _vectorStyle = null;
        _loadedStyle = style;
        _loadedLanguage = language;
        _isLoadingStyle = false;
        _styleLoadFailed = true;
      });
      if (previousStyle != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => previousStyle.dispose(),
        );
      }
    }
  }

  void _recordFallbackTileError() {
    if (!mounted || _fallbackTileErrorCount >= 3) return;
    setState(() => _fallbackTileErrorCount++);
  }

  void _retryMapStyle() {
    setState(() {
      _fallbackTileErrorCount = 0;
      _fallbackTileRevision++;
      _requestedStyle = null;
      _requestedLanguage = null;
      _styleLoadFailed = false;
    });
  }

  @override
  void didUpdateWidget(covariant RadarMapArtworkWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locationZone != widget.locationZone && !_hasGpsLock) {
      final updated = SkaviaMapTiles.resolveZoneCoordinates(
        widget.locationZone,
      );
      setState(() => _centerCoords = updated);
      _moveCamera(updated, 14.5);
    }
  }

  Future<void> _syncLiveGps() async {
    try {
      final result = await LocationService.getRealTimeLocation();
      if (!mounted) return;
      if (!result.isFromGps &&
          widget.locationZone.trim().toLowerCase() != 'dhaka') {
        return;
      }
      final livePoint = LatLng(result.latitude, result.longitude);
      setState(() {
        _centerCoords = livePoint;
        _hasGpsLock = result.isFromGps;
      });
      _moveCamera(livePoint, 14.8);
    } catch (_) {}
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _mapController.dispose();
    _vectorStyle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isBn = AppLanguageService.isBengali;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final mapHeight = textScale > 1.3 ? 196.0 : 172.0;
    final mapStyle = isDark ? SkaviaMapStyle.dark : SkaviaMapStyle.street;
    final mapLanguage = isBn ? 'bn' : 'en';
    _ensureMapStyleLoaded(mapStyle, mapLanguage);

    return GestureDetector(
      onTap: widget.onExpand,
      child: Container(
        width: double.infinity,
        height: mapHeight,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141B29) : const Color(0xFFE8EEF5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFFD5DFEA),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(
            children: [
              // 1. Real Street Map Canvas (Non-blocking preview; tap opens full map)
              IgnorePointer(
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _centerCoords,
                    initialZoom: 14.5,
                    onMapReady: () {
                      _mapReady = true;
                      _moveCamera(_centerCoords, 14.5);
                    },
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    if (_vectorStyle != null &&
                        _loadedStyle == mapStyle &&
                        _loadedLanguage == mapLanguage)
                      vt.VectorTileLayer(
                        key: ValueKey('openfreemap_preview_${mapStyle.name}'),
                        theme: _vectorStyle!.theme,
                        tileProviders: _vectorStyle!.providers,
                        rasterSources: _vectorStyle!.rasterSources,
                        sprites: _vectorStyle!.sprites,
                        glyphs: _vectorStyle!.glyphs,
                        diskCacheMaximumSizeInBytes: 50 * 1024 * 1024,
                        diskCacheTtl: const Duration(days: 14),
                      )
                    else
                      SkaviaMapTiles.buildFallbackTileLayer(
                        style: mapStyle,
                        revision: _fallbackTileRevision,
                        onTileError: (_, _, _) => _recordFallbackTileError(),
                      ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _centerCoords,
                          width: 64,
                          height: 64,
                          child: AnimatedBuilder(
                            animation: _pulseController,
                            builder: (context, _) {
                              final t = _pulseController.value;
                              final haloSize = 22.0 + (t * 36.0);
                              final haloOpacity = (1.0 - t) * 0.35;
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: haloSize,
                                    height: haloSize,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1A73E8)
                                          .withValues(alpha: haloOpacity),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1A73E8),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 3,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 2. Subtle bottom readability scrim
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 64,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: isDark ? 0.65 : 0.38),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Top-Left Live Location Pill (Google Maps Clean Pill)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F172A).withValues(alpha: 0.92)
                        : Colors.white.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _hasGpsLock
                            ? Icons.my_location_rounded
                            : Icons.location_on_rounded,
                        size: 14,
                        color: const Color(0xFF1A73E8),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.locationZone,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Top-Right Live Specialist Badge (only shown if genuine count > 0)
              if (widget.activeTechCount > 0)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.successGreen,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.engineering_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.activeTechCount} ${isBn ? "জন সক্রিয়" : "Online"}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // 5. Required attribution for the vector/raster map sources.
              Positioned(
                top: widget.activeTechCount > 0 ? 42 : 12,
                right: 12,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '© OpenStreetMap · OpenFreeMap',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),

              if (_styleLoadFailed || _fallbackTileErrorCount >= 3)
                Positioned(
                  top: 42,
                  left: 12,
                  child: Material(
                    color: isDark ? const Color(0xFF0F172A) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    elevation: 2,
                    child: InkWell(
                      onTap: _retryMapStyle,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        child: Text(
                          isBn
                              ? 'ম্যাপ লোড হয়নি · আবার চেষ্টা'
                              : 'Map issue · Retry',
                          style: TextStyle(
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0F172A),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 6. Bottom-Left Title & Bottom-Right "Explore Map" CTA (Responsive, zero overflow)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final textScale = MediaQuery.textScalerOf(context)
                        .scale(1.0);
                    final compact =
                        constraints.maxWidth < 290 || textScale > 1.3;
                    final colorScheme = Theme.of(context).colorScheme;

                    final titleColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isBn ? 'লাইভ সার্ভিস ম্যাপ' : 'Live Service Map',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (!compact) ...[
                          const SizedBox(height: 1),
                          Text(
                            isBn
                                ? 'কাছাকাছি দক্ষ কারিগর খুঁজতে ট্যাপ করুন'
                                : 'Tap to explore nearby pros & streets',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              shadows: const [
                                Shadow(color: Colors.black54, blurRadius: 4),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    );

                    final explorePill = Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              isBn ? 'ম্যাপ' : 'Explore Map',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorScheme.onPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.open_in_full_rounded,
                            color: colorScheme.onPrimary,
                            size: 13,
                          ),
                        ],
                      ),
                    );

                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          titleColumn,
                          const SizedBox(height: 6),
                          explorePill,
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: titleColumn),
                        const SizedBox(width: 8),
                        Flexible(flex: 0, child: explorePill),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
