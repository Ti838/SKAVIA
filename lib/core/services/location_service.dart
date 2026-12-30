import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../utils/supabase_guard.dart';

class LocationResult {
  final String formattedAddress;
  final String zone;
  final double latitude;
  final double longitude;
  final bool isFromGps;
  final double? accuracyMeters;
  final double? altitudeMeters;
  final double? heading;
  final double? speedMps;
  final DateTime? recordedAt;

  const LocationResult({
    required this.formattedAddress,
    required this.zone,
    required this.latitude,
    required this.longitude,
    required this.isFromGps,
    this.accuracyMeters,
    this.altitudeMeters,
    this.heading,
    this.speedMps,
    this.recordedAt,
  });

  bool get isReliableGps =>
      isFromGps && (accuracyMeters == null || accuracyMeters! <= 150.0);
}

class LocationService {
  static final ValueNotifier<LocationResult?> liveGpsNotifier =
      ValueNotifier<LocationResult?>(null);
  static final ValueNotifier<bool> isTrackingActiveNotifier =
      ValueNotifier<bool>(false);
  static StreamSubscription<Position>? _gpsStreamSub;

  /// Explicit opt-in live foreground GPS tracking using native GNSS/GPS.
  static Future<bool> startLiveGpsTracking({
    int distanceFilterMeters = 15,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }
      await stopLiveGpsTracking();
      isTrackingActiveNotifier.value = true;
      _gpsStreamSub =
          Geolocator.getPositionStream(
            locationSettings: LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: distanceFilterMeters,
            ),
          ).listen(
            (pos) {
              liveGpsNotifier.value = LocationResult(
                formattedAddress:
                    liveGpsNotifier.value?.formattedAddress ?? 'Live GPS Fix',
                zone: liveGpsNotifier.value?.zone ?? 'Dhaka',
                latitude: pos.latitude,
                longitude: pos.longitude,
                isFromGps: true,
                accuracyMeters: pos.accuracy,
                altitudeMeters: pos.altitude,
                heading: pos.heading,
                speedMps: pos.speed,
                recordedAt: pos.timestamp,
              );
            },
            onError: (_) {
              stopLiveGpsTracking();
            },
          );
      return true;
    } catch (_) {
      await stopLiveGpsTracking();
      return false;
    }
  }

  /// Explicitly stops live GPS tracking and releases native location stream.
  static Future<void> stopLiveGpsTracking() async {
    await _gpsStreamSub?.cancel();
    _gpsStreamSub = null;
    isTrackingActiveNotifier.value = false;
  }

  /// Formats a human-readable freshness label for a GPS timestamp.
  static String formatLastUpdated(DateTime? recordedAt, {bool isBn = false}) {
    if (recordedAt == null) return isBn ? 'সময় অজানা' : 'Time unknown';
    final diff = DateTime.now().difference(recordedAt.toLocal());
    if (diff.inSeconds < 15) return isBn ? 'এইমাত্র' : 'Just now';
    if (diff.inMinutes < 1) {
      return isBn ? '${diff.inSeconds}সে আগে' : '${diff.inSeconds}s ago';
    }
    if (diff.inMinutes < 60) {
      return isBn ? '${diff.inMinutes}মি আগে' : '${diff.inMinutes}m ago';
    }
    final local = recordedAt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Formats measured GPS accuracy and freshness without claiming exact certainty.
  static String formatGpsStatusLabel(LocationResult? loc, {bool isBn = false}) {
    if (loc == null || !loc.isFromGps) {
      return isBn
          ? 'আনুমানিক এলাকা (জিপিএস নেই)'
          : 'Approximate Area (GPS unavailable)';
    }
    final acc = loc.accuracyMeters != null
        ? '±${loc.accuracyMeters!.round()}m'
        : (isBn ? 'জিপিএস' : 'GPS');
    final freshness = formatLastUpdated(loc.recordedAt, isBn: isBn);
    return isBn
        ? 'লাইভ জিপিএস ($acc • $freshness)'
        : 'Live GPS ($acc • $freshness)';
  }

  static const List<String> dhakaZones = [
    'Dhanmondi',
    'Gulshan',
    'Banani',
    'Uttara',
    'Mirpur',
    'Mohakhali',
    'Bashundhara R/A',
    'Mohammadpur',
    'Badda',
    'Baridhara',
    'Tejgaon',
    'Motijheel',
    'Khilgaon',
    'Malibagh',
    'Lalbagh',
  ];

  /// Detects real-time device location using GPS sensors with reverse geocoding
  ///
  /// The home header and the map both ask on opening; they share one lookup, so
  /// the phone shows its permission question once.
  static Future<LocationResult> getRealTimeLocation() {
    final running = _lookup;
    if (running != null) return running;
    final started = _findLocation();
    _lookup = started;
    return started.whenComplete(() => _lookup = null);
  }

  static Future<LocationResult>? _lookup;

  static Future<LocationResult> _findLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return await _fallbackIpLocation();
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return await _fallbackIpLocation();
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return await _fallbackIpLocation();
      }

      // Obtain high accuracy position from hardware GPS
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      // Reverse geocode coordinates to get actual Dhaka Thana/Neighborhood
      final addressData = await _reverseGeocode(
        position.latitude,
        position.longitude,
      );

      final result = LocationResult(
        formattedAddress: addressData['formatted'] ?? 'Dhaka, Bangladesh',
        zone: addressData['zone'] ?? 'Dhaka',
        latitude: position.latitude,
        longitude: position.longitude,
        isFromGps: true,
        accuracyMeters: position.accuracy,
        altitudeMeters: position.altitude,
        heading: position.heading,
        speedMps: position.speed,
        recordedAt: position.timestamp,
      );

      // Sync real location to Supabase user profile
      await syncLocationToSupabase(
        result.formattedAddress,
        latitude: result.latitude,
        longitude: result.longitude,
        isFromGps: true,
      );

      return result;
    } catch (e) {
      debugPrint('[LocationService] GPS error, falling back to IP: $e');
      return await _fallbackIpLocation();
    }
  }

  /// Calculates Haversine distance in kilometers between two GPS coordinate pairs
  static double calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double p = 0.017453292519943295; // Math.PI / 180
    final double a =
        0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(a)); // 2 * R * asin...
  }

  /// Forward geocode address query to real GPS coordinates using OpenStreetMap Nominatim
  static Future<Map<String, double>?> geocodeAddress(String query) async {
    try {
      final encoded = Uri.encodeComponent('$query, Bangladesh');
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=$encoded&format=json&limit=1',
      );
      final response = await http
          .get(
            url,
            headers: {
              'User-Agent':
                  'SKAVIA_Mobile_App/1.0 (https://skavia-bd.vercel.app)',
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final first = list.first as Map<String, dynamic>;
          final lat = double.tryParse(first['lat']?.toString() ?? '');
          final lon = double.tryParse(first['lon']?.toString() ?? '');
          if (lat != null && lon != null) {
            return {'latitude': lat, 'longitude': lon};
          }
        }
      }
    } catch (e) {
      debugPrint('[LocationService] Forward geocode error: $e');
    }
    return null;
  }

  /// Reverse geocodes lat/lng into human-readable Dhaka address using OpenStreetMap
  static Future<Map<String, String>> reverseGeocode(
    double lat,
    double lon,
  ) async {
    return _reverseGeocode(lat, lon);
  }

  static Future<Map<String, String>> _reverseGeocode(
    double lat,
    double lon,
  ) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lon&format=json&addressdetails=1',
      );
      final response = await http
          .get(
            url,
            headers: {
              'User-Agent':
                  'SKAVIA_Mobile_App/1.0 (https://skavia-bd.vercel.app)',
              'Accept-Language': 'en',
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>? ?? {};

        return describeAddress(address);
      }
    } catch (e) {
      debugPrint('[LocationService] Reverse geocode error: $e');
    }

    return {'zone': 'Dhaka', 'formatted': 'Dhaka, Bangladesh'};
  }

  /// Area and city from an OpenStreetMap address, anywhere in the country.
  static Map<String, String> describeAddress(Map<String, dynamic> address) {
    String? first(List<String> keys) {
      for (final key in keys) {
        final value = address[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return null;
    }

    final area = first([
      'suburb',
      'neighbourhood',
      'residential',
      'quarter',
      'city_district',
      'village',
    ]);
    final city =
        first(['city', 'town', 'municipality', 'county', 'state_district']) ??
        'Dhaka';
    final known = _matchDhakaZone(area ?? '');
    final zone = known.isNotEmpty ? known : (area ?? city);
    return {
      'zone': zone,
      'formatted': area == null || area == city
          ? '$city, Bangladesh'
          : '$area, $city',
    };
  }

  /// Fallback using HTTPS IP geolocation if GPS is disabled or denied.
  static Future<LocationResult> _fallbackIpLocation() async {
    try {
      final res = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(seconds: 3));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        // Behind a foreign VPN the address says nothing about where they are.
        if (data['country_code']?.toString() != 'BD') return _unknownLocation;
        final city = data['city']?.toString() ?? 'Dhaka';
        final lat = (data['latitude'] as num?)?.toDouble() ?? 23.8103;
        final lon = (data['longitude'] as num?)?.toDouble() ?? 90.4125;

        final matchedZone = _matchDhakaZone(city);

        return LocationResult(
          formattedAddress: '$city, Bangladesh',
          zone: matchedZone.isNotEmpty ? matchedZone : city,
          latitude: lat,
          longitude: lon,
          isFromGps: false,
        );
      }
    } catch (_) {}

    return _unknownLocation;
  }

  static const LocationResult _unknownLocation = LocationResult(
    formattedAddress: 'Dhaka, Bangladesh',
    zone: 'Dhaka',
    latitude: 23.8103,
    longitude: 90.4125,
    isFromGps: false,
  );

  /// Maps raw locality strings to canonical SKAVIA Dhaka operating zones
  static String _matchDhakaZone(String text) {
    final lower = text.toLowerCase();
    for (final zone in dhakaZones) {
      if (lower.contains(zone.toLowerCase())) {
        return zone;
      }
    }
    return '';
  }

  /// Updates current user profile location in Supabase using Firebase UID (or Supabase session UID).
  static Future<void> syncLocationToSupabase(
    String locationString, {
    String? userId,
    double? latitude,
    double? longitude,
    bool isFromGps = false,
  }) async {
    try {
      String? resolvedUserId = userId;
      if (resolvedUserId == null || resolvedUserId.isEmpty) {
        try {
          resolvedUserId = FirebaseAuth.instance.currentUser?.uid;
        } catch (_) {}
      }
      final client = tryGetSupabaseClient();
      if (client == null) return;

      if (resolvedUserId != null && resolvedUserId.isNotEmpty) {
        await client
            .from('users')
            .update({'location': locationString})
            .eq('user_id', resolvedUserId);
      }
    } catch (e) {
      debugPrint('[LocationService] Supabase sync error: $e');
    }
  }
}
