import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:latlong2/latlong.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/radar_technician.dart';
import 'radar_map_controls.dart';
import 'skavia_map_tiles.dart';

export 'skavia_map_tiles.dart' show SkaviaMapStyle;

/// Interactive service-area map canvas using cached OpenFreeMap vector styles.
class RadarMapCanvas extends StatefulWidget {
  final MapController mapController;
  final LatLng userPosition;
  final double currentZoom;
  final LatLng? selectedCustomPoint;
  final List<RadarTechnician> filteredTechnicians;
  final RadarTechnician? selectedTech;
  final String locationZone;
  final bool isBn;
  final bool isLocatingUser;
  final bool isLoadingTechnicians;
  final bool hasTechnicianError;
  final void Function(TapPosition, LatLng) onMapTap;
  final ValueChanged<RadarTechnician> onTechnicianTap;
  final VoidCallback onRecenter;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  const RadarMapCanvas({
    super.key,
    required this.mapController,
    required this.userPosition,
    required this.currentZoom,
    required this.selectedCustomPoint,
    required this.filteredTechnicians,
    required this.selectedTech,
    required this.locationZone,
    required this.isBn,
    required this.isLocatingUser,
    required this.isLoadingTechnicians,
    required this.hasTechnicianError,
    required this.onMapTap,
    required this.onTechnicianTap,
    required this.onRecenter,
    required this.onZoomIn,
    required this.onZoomOut,
  });

  @override
  State<RadarMapCanvas> createState() => _RadarMapCanvasState();
}

class _RadarMapCanvasState extends State<RadarMapCanvas> {
  SkaviaMapStyle? _selectedStyle;
  SkaviaMapStyle? _requestedStyle;
  SkaviaMapStyle? _loadedStyle;
  String? _requestedLanguage;
  String? _loadedLanguage;
  vt.Style? _vectorStyle;
  bool _isLoadingStyle = false;
  bool _styleLoadFailed = false;
  int _fallbackTileErrorCount = 0;
  int _fallbackTileRevision = 0;

  SkaviaMapStyle _effectiveStyle(BuildContext context) {
    if (_selectedStyle != null) return _selectedStyle!;
    return Theme.of(context).brightness == Brightness.dark
        ? SkaviaMapStyle.dark
        : SkaviaMapStyle.street;
  }

  void _ensureStyleLoaded(SkaviaMapStyle style) {
    final language = widget.isBn ? 'bn' : 'en';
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
      _loadVectorStyle(style, language);
    });
  }

  Future<void> _loadVectorStyle(SkaviaMapStyle style, String language) async {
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
      debugPrint('[Map Style] OpenFreeMap load failed: $error\n$stackTrace');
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

  void _cycleMapStyle(BuildContext context) {
    final current = _effectiveStyle(context);
    final next = current == SkaviaMapStyle.street
        ? SkaviaMapStyle.dark
        : SkaviaMapStyle.street;
    setState(() {
      _selectedStyle = next;
      _requestedStyle = null;
      _requestedLanguage = null;
      _fallbackTileErrorCount = 0;
    });
  }

  void _recordFallbackTileError() {
    if (!mounted || _fallbackTileErrorCount >= 3) return;
    setState(() => _fallbackTileErrorCount++);
  }

  void _retryMap() {
    setState(() {
      _fallbackTileErrorCount = 0;
      _fallbackTileRevision++;
      _requestedStyle = null;
      _requestedLanguage = null;
      _styleLoadFailed = false;
    });
  }

  @override
  void dispose() {
    _vectorStyle?.dispose();
    super.dispose();
  }

  String _attributionText() {
    final style = _vectorStyle;
    if (style == null) return '© OpenStreetMap contributors';
    final labels = style.attributions
        .map((attribution) => attribution.text.trim())
        .where((text) => text.isNotEmpty)
        .toList();
    if (!labels.any((text) => text.toLowerCase().contains('openfreemap'))) {
      labels.add('© OpenFreeMap');
    }
    return labels.join(' · ');
  }

  String _styleLabel(SkaviaMapStyle style) {
    return switch (style) {
      SkaviaMapStyle.street => widget.isBn ? 'স্ট্রিট ম্যাপ' : 'Street',
      SkaviaMapStyle.satellite => widget.isBn ? 'স্যাটেলাইট' : 'Satellite',
      SkaviaMapStyle.dark => widget.isBn ? 'ডার্ক ম্যাপ' : 'Dark',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final activeStyle = _effectiveStyle(context);
    _ensureStyleLoaded(activeStyle);

    return Stack(
      children: [
        FlutterMap(
          mapController: widget.mapController,
          options: MapOptions(
            initialCenter: widget.userPosition,
            initialZoom: widget.currentZoom,
            minZoom: 4.0,
            maxZoom: 18.0,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
            onTap: widget.onMapTap,
          ),
          children: [
            if (_vectorStyle != null &&
                _loadedStyle == activeStyle &&
                _loadedLanguage == (widget.isBn ? 'bn' : 'en'))
              vt.VectorTileLayer(
                key: ValueKey('openfreemap_${activeStyle.name}'),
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
                style: activeStyle,
                revision: _fallbackTileRevision,
                onTileError: (_, _, _) => _recordFallbackTileError(),
              ),

            // User GPS and approximate public service-area markers.
            MarkerLayer(
              markers: [
                if (widget.selectedCustomPoint != null)
                  Marker(
                    point: widget.selectedCustomPoint!,
                    width: 50,
                    height: 50,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          color: AppColors.accentCoral,
                          size: 38,
                        ),
                      ],
                    ),
                  ),
                Marker(
                  point: widget.userPosition,
                  width: 52,
                  height: 52,
                  child: GestureDetector(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            widget.isBn
                                ? 'আপনার আসল জিপিএস লোকেশন: ${widget.locationZone}'
                                : 'Your Live GPS Location: ${widget.locationZone}',
                          ),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A73E8)
                                .withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A73E8),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ...widget.filteredTechnicians.map((tech) {
                  final isSelected = widget.selectedTech?.id == tech.id;
                  return Marker(
                    point: LatLng(tech.latitude, tech.longitude),
                    width: isSelected ? 56 : 46,
                    height: isSelected ? 56 : 46,
                    child: GestureDetector(
                      onTap: () => widget.onTechnicianTap(tech),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryRoyal
                              : tokens.cardBg,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? Colors.white : tech.color,
                            width: isSelected ? 3 : 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(
                          tech.icon,
                          color: isSelected ? Colors.white : tech.color,
                          size: isSelected ? 26 : 20,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),

        // Floating Controls (Map Layer Switcher, Recenter, Zoom)
        Positioned(
          top: 14,
          right: 14,
          child: RadarMapControls(
            isLocatingUser: widget.isLocatingUser,
            onRecenter: widget.onRecenter,
            onZoomIn: widget.onZoomIn,
            onZoomOut: widget.onZoomOut,
            onCycleLayer: () => _cycleMapStyle(context),
            layerLabel:
                '${widget.isBn ? "ম্যাপ ধরন" : "Map Style"}: ${_styleLabel(activeStyle)}',
          ),
        ),

        // Top-Left Floating Status & Active Map Style Pills
        Positioned(
          top: 14,
          left: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tokens.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.border),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: widget.hasTechnicianError
                            ? colorScheme.error
                            : (widget.filteredTechnicians.isEmpty
                                  ? tokens.mutedText
                                  : AppColors.successGreen),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.hasTechnicianError
                          ? (widget.isBn
                                ? 'প্রোফাইল লোড হয়নি'
                                : 'Profiles unavailable')
                          : (widget.isLoadingTechnicians
                                ? (widget.isBn
                                      ? 'প্রোফাইল খোঁজা হচ্ছে…'
                                      : 'Loading profiles…')
                                : '${widget.filteredTechnicians.length} ${widget.isBn ? "এই ভিউতে প্রোফাইল" : "profiles in this view"}'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _cycleMapStyle(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.cardBg.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: tokens.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        activeStyle == SkaviaMapStyle.dark
                            ? Icons.dark_mode_rounded
                            : Icons.map_rounded,
                        size: 13,
                        color: tokens.brandAccent,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _styleLabel(activeStyle),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Compact map data/style attribution.
        Positioned(
          left: 10,
          bottom: 8,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _attributionText(),
                style: const TextStyle(
                  fontSize: 9,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
        if (_styleLoadFailed || _fallbackTileErrorCount >= 3)
          Positioned(
            left: 14,
            right: 70,
            bottom: 38,
            child: Material(
              color: tokens.cardBg,
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(Icons.wifi_off_rounded, color: colorScheme.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.isBn
                            ? 'ম্যাপ লোড হচ্ছে না। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'
                            : 'Map tiles are unavailable. Check your connection and retry.',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _retryMap,
                      child: Text(widget.isBn ? 'আবার' : 'Retry'),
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
