import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum SkaviaMapStyle { street, dark }

/// Reliable theme-aware raster map tiles (CartoDB Voyager / Dark Matter with OSM
/// fallback) plus Dhaka service-area centroids when no GPS fix is available.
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
    // flutter_map adds default headers to this map during TileLayer setup.
    // Keep it mutable; const maps throw while the map widget is being built.
    headers: <String, String>{
      if (!kIsWeb) 'User-Agent': 'SKAVIA-Mobile (https://skavia-bd.vercel.app)',
    },
  );

  static String styleUri(SkaviaMapStyle style) =>
      'https://tiles.openfreemap.org/styles/${style == SkaviaMapStyle.dark ? 'dark' : 'positron'}';

  static String rasterUrlTemplate(SkaviaMapStyle style, {bool useOsmFallback = false}) {
    if (useOsmFallback) {
      return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    }
    return style == SkaviaMapStyle.dark
        ? 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png'
        : 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png';
  }

  static LatLng resolveZoneCoordinates(String locationText) {
    final lower = locationText.toLowerCase();
    for (final entry in _dhakaZoneCoordinates.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return dhakaCenter;
  }

  /// Fast, theme-matched raster tile layer with automatic OSM fallback on retry.
  static TileLayer buildRasterTileLayer({
    required SkaviaMapStyle style,
    required int revision,
    ErrorTileCallBack? onTileError,
    bool useOsmFallback = false,
  }) => TileLayer(
    key: ValueKey('raster_${style.name}_${useOsmFallback ? 'osm' : 'carto'}_$revision'),
    urlTemplate: rasterUrlTemplate(style, useOsmFallback: useOsmFallback),
    subdomains: const <String>[],
    maxNativeZoom: 19,
    maxZoom: 20,
    tileProvider: _createTileProvider(),
    userAgentPackageName: 'com.example.skavia',
    evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
    errorTileCallback: onTileError,
  );

  /// OpenStreetMap raster fallback tile layer.
  static TileLayer buildFallbackTileLayer({
    required SkaviaMapStyle style,
    required int revision,
    ErrorTileCallBack? onTileError,
  }) => buildRasterTileLayer(
    style: style,
    revision: revision,
    onTileError: onTileError,
    useOsmFallback: true,
  );
}
