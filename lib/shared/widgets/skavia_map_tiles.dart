import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum SkaviaMapStyle { street, satellite, dark }

/// Shared keyless street, dark, and satellite tile configuration plus
/// canonical Dhaka zone coordinates for SKAVIA live maps.
abstract class SkaviaMapTiles {
  static const LatLng dhakaCenter = LatLng(23.7808, 90.4071);

  static const Map<String, LatLng> _dhakaZoneCoordinates = {
    'dhanmondi': LatLng(23.7465, 90.3760),
    'gulshan': LatLng(23.7925, 90.4078),
    'banani': LatLng(23.7937, 90.4043),
    'mirpur': LatLng(23.8071, 90.3686),
    'uttara': LatLng(23.8759, 90.3795),
    'mohakhali': LatLng(23.7782, 90.4050),
    'bashundhara': LatLng(23.8191, 90.4526),
    'mohammadpur': LatLng(23.7658, 90.3586),
    'badda': LatLng(23.7806, 90.4267),
    'baridhara': LatLng(23.8012, 90.4222),
    'tejgaon': LatLng(23.7598, 90.3929),
    'motijheel': LatLng(23.7330, 90.4172),
    'khilgaon': LatLng(23.7567, 90.4316),
    'malibagh': LatLng(23.7509, 90.4150),
    'lalbagh': LatLng(23.7196, 90.3881),
  };

  static final http.Client _sharedHttpClient = http.Client();

  static NetworkTileProvider _createTileProvider() => NetworkTileProvider(
    httpClient: _sharedHttpClient,
    headers: {
      'User-Agent': 'SKAVIA-App/1.0 (+https://skavia-bd.vercel.app)',
    },
  );

  static LatLng resolveZoneCoordinates(String locationText) {
    final lower = locationText.toLowerCase();
    for (final entry in _dhakaZoneCoordinates.entries) {
      if (lower.contains(entry.key)) {
        return entry.value;
      }
    }
    return dhakaCenter;
  }

  static String attributionText(
    SkaviaMapStyle style, {
    bool useOsmFallback = false,
  }) {
    if (useOsmFallback) return '© OpenStreetMap contributors';
    if (style == SkaviaMapStyle.satellite) return '© Esri · © OpenStreetMap';
    return '© CARTO · © OpenStreetMap';
  }

  /// Builds a 100% keyless [TileLayer] (CartoDB Voyager / DarkMatter,
  /// Esri World Imagery, or OpenStreetMap standard fallback).
  static TileLayer buildTileLayer(
    BuildContext context, {
    required SkaviaMapStyle style,
    bool useOsmFallback = false,
    ErrorTileCallBack? onTileError,
  }) {
    if (useOsmFallback) {
      return TileLayer(
        key: ValueKey('osm_$style'),
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        subdomains: const <String>[],
        maxNativeZoom: 19,
        maxZoom: 20,
        tileProvider: _createTileProvider(),
        userAgentPackageName: 'com.skavia.app',
        evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
        errorTileCallback: onTileError,
      );
    }

    if (style == SkaviaMapStyle.satellite) {
      return TileLayer(
        key: const ValueKey(SkaviaMapStyle.satellite),
        urlTemplate:
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
        subdomains: const <String>[],
        maxNativeZoom: 18,
        maxZoom: 20,
        tileProvider: _createTileProvider(),
        userAgentPackageName: 'com.skavia.app',
        evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
        errorTileCallback: onTileError,
      );
    }

    final isDark = style == SkaviaMapStyle.dark;
    final urlTemplate = isDark
        ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
        : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';

    return TileLayer(
      key: ValueKey('carto_${style.name}'),
      urlTemplate: urlTemplate,
      subdomains: const ['a', 'b', 'c', 'd'],
      retinaMode: RetinaMode.isHighDensity(context),
      maxNativeZoom: 19,
      maxZoom: 20,
      tileProvider: _createTileProvider(),
      userAgentPackageName: 'com.skavia.app',
      evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
      errorTileCallback: onTileError,
    );
  }
}
