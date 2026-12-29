import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme/app_colors.dart';
import '../../core/services/app_language_service.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/supabase_guard.dart';
import '../models/radar_technician.dart';
import 'radar_location_banner.dart';
import 'radar_map_canvas.dart';
import 'radar_map_filter_bar.dart';
import 'radar_map_header.dart';
import 'radar_technician_card.dart';
import 'skavia_map_tiles.dart';

export '../models/radar_technician.dart';
export 'radar_location_banner.dart';
export 'radar_map_canvas.dart';
export 'radar_map_controls.dart';
export 'radar_map_filter_bar.dart';
export 'radar_map_header.dart';
export 'radar_technician_card.dart';

/// Interactive service-area map with user GPS centering and public specialist
/// profiles. Specialist coordinates are approximate area markers, never live GPS.
class RadarMapSheet extends StatefulWidget {
  final String locationZone;
  final Function(RadarTechnician tech)? onSelectTechnician;
  final ValueChanged<String>? onLocationSelected;

  const RadarMapSheet({
    super.key,
    required this.locationZone,
    this.onSelectTechnician,
    this.onLocationSelected,
  });

  static void show(
    BuildContext context, {
    required String locationZone,
    Function(RadarTechnician)? onSelectTechnician,
    ValueChanged<String>? onLocationSelected,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => RadarMapSheet(
        locationZone: locationZone,
        onSelectTechnician: onSelectTechnician,
        onLocationSelected: onLocationSelected,
      ),
    );
  }

  @override
  State<RadarMapSheet> createState() => _RadarMapSheetState();
}

class _RadarMapSheetState extends State<RadarMapSheet> {
  late final MapController _mapController;
  int _selectedRadiusKm = 5;
  String _selectedTradeFilter = 'All';
  RadarTechnician? _selectedTech;

  // Real Hardware GPS Location State
  LatLng _userPosition = const LatLng(
    23.7461,
    90.3742,
  ); // Default Dhanmondi, Dhaka
  bool _isLocatingUser = false;
  bool _isLiveGps = false;
  double? _gpsAccuracyMeters;
  DateTime? _gpsRecordedAt;
  bool _isLiveTrackingActive = false;
  bool _startedLiveTrackingHere = false;
  double _currentZoom = 13.5;

  // Custom User Map Tap Pin & Reverse Geocode State
  LatLng? _selectedCustomPoint;
  String? _selectedPointAddress;
  bool _isReverseGeocoding = false;

  List<RadarTechnician> _allTechnicians = [];
  bool _isLoadingTechnicians = false;
  bool _hasTechnicianError = false;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _userPosition = SkaviaMapTiles.resolveZoneCoordinates(widget.locationZone);
    _selectedTech = null;
    _isLiveTrackingActive = LocationService.isTrackingActiveNotifier.value;
    LocationService.liveGpsNotifier.addListener(_onLiveGpsUpdate);
    LocationService.isTrackingActiveNotifier.addListener(_onTrackingStateChanged);
    _fetchRealUserLocation();
    _fetchRemoteTechnicians();
  }

  @override
  void dispose() {
    LocationService.liveGpsNotifier.removeListener(_onLiveGpsUpdate);
    LocationService.isTrackingActiveNotifier.removeListener(_onTrackingStateChanged);
    if (_startedLiveTrackingHere) {
      LocationService.stopLiveGpsTracking();
    }
    _mapController.dispose();
    super.dispose();
  }

  void _onTrackingStateChanged() {
    if (!mounted) return;
    setState(() {
      _isLiveTrackingActive = LocationService.isTrackingActiveNotifier.value;
    });
  }

  void _onLiveGpsUpdate() {
    final loc = LocationService.liveGpsNotifier.value;
    if (loc == null || !mounted) return;
    final nextPos = LatLng(loc.latitude, loc.longitude);
    setState(() {
      _userPosition = nextPos;
      _isLiveGps = loc.isFromGps;
      _gpsAccuracyMeters = loc.accuracyMeters;
      _gpsRecordedAt = loc.recordedAt ?? DateTime.now();
    });
    _safeMoveMap(nextPos, _currentZoom);
  }

  Future<void> _toggleLiveGpsTracking() async {
    if (_isLiveTrackingActive) {
      _startedLiveTrackingHere = false;
      await LocationService.stopLiveGpsTracking();
      return;
    }
    final started = await LocationService.startLiveGpsTracking();
    if (!mounted) return;
    if (started) {
      _startedLiveTrackingHere = true;
      await _fetchRealUserLocation(forceMove: true);
    } else {
      final isBn = AppLanguageService.isBengali;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBn
                ? 'ডিভাইস জিপিএস চালু নেই বা লোকেশন অনুমতি পাওয়া যায়নি।'
                : 'Device GPS is disabled or location permission was denied.',
          ),
        ),
      );
    }
  }

  static (IconData, Color) _tradeVisuals(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('electr') || lower.contains('wiring')) {
      return (Icons.electric_bolt_rounded, AppColors.accentPeach);
    }
    if (lower.contains('ac') ||
        lower.contains('hvac') ||
        lower.contains('cool')) {
      return (Icons.ac_unit_rounded, AppColors.primarySky);
    }
    if (lower.contains('plumb') || lower.contains('water')) {
      return (Icons.plumbing_rounded, AppColors.accentAqua);
    }
    if (lower.contains('carpent') || lower.contains('wood')) {
      return (Icons.carpenter_rounded, AppColors.warning);
    }
    if (lower.contains('paint') || lower.contains('renov')) {
      return (Icons.format_paint_rounded, AppColors.accentCoral);
    }
    if (lower.contains('it') ||
        lower.contains('cctv') ||
        lower.contains('network') ||
        lower.contains('security')) {
      return (Icons.router_rounded, AppColors.primaryRoyal);
    }
    return (Icons.build_rounded, AppColors.primarySky);
  }

  static LatLng _spreadZoneMarker(LatLng anchor, int zoneOrdinal) {
    if (zoneOrdinal == 0) return anchor;
    // A small deterministic display offset keeps same-area markers tappable.
    // It is not a specialist coordinate; cards and distance filters are marked
    // as approximate because the public profile contains an area, not GPS.
    final angle = (zoneOrdinal * 2.3999632297); // golden angle in radians
    final ringRadius = 0.0011 * (1 + (zoneOrdinal ~/ 6) * 0.65);
    return LatLng(
      anchor.latitude + math.sin(angle) * ringRadius,
      anchor.longitude + math.cos(angle) * ringRadius,
    );
  }

  Future<void> _fetchRemoteTechnicians() async {
    final client = tryGetSupabaseClient();
    if (client == null) return;
    if (mounted) {
      setState(() {
        _isLoadingTechnicians = true;
        _hasTechnicianError = false;
      });
    }
    try {
      final selfUserId = currentAppUserId()?.trim();
      var query = client
          .from('marketplace_public_profiles')
          .select(
            'worker_profile_id, user_id, display_name, title, expected_rate, rating_average, completed_jobs, location, working_area, verification_status',
          )
          .eq('is_available', true);
      if (selfUserId != null && selfUserId.isNotEmpty) {
        query = query.neq('user_id', selfUserId);
      }
      final res = await query.limit(30);

      if (mounted) {
        final List<RadarTechnician> remote = [];
        final Map<String, int> zoneCounts = {};
        for (final row in res) {
          final id = row['worker_profile_id']?.toString() ?? '';
          final title = row['title']?.toString() ?? 'Specialist';
          final name = row['display_name']?.toString() ?? 'Specialist';
          final rate = (row['expected_rate'] as num?)?.toDouble() ?? 0.0;
          final rating = (row['rating_average'] as num?)?.toDouble() ?? 0.0;
          final jobs = (row['completed_jobs'] as num?)?.toInt() ?? 0;
          final workingArea = row['working_area']?.toString().trim() ?? '';
          final loc =
              workingArea.isNotEmpty &&
                  workingArea.toLowerCase() != 'all dhaka city'
              ? workingArea
              : (row['location']?.toString() ?? 'Dhaka');
          final isVerified =
              row['verification_status']?.toString().toLowerCase() ==
              'verified';

          final baseAnchor = SkaviaMapTiles.resolveZoneCoordinates(loc);
          final zoneKey =
              '${baseAnchor.latitude.toStringAsFixed(4)},${baseAnchor.longitude.toStringAsFixed(4)}';
          final ordinal = zoneCounts[zoneKey] ?? 0;
          zoneCounts[zoneKey] = ordinal + 1;
          final anchor = _spreadZoneMarker(baseAnchor, ordinal);

          final areaDistance = LocationService.calculateDistanceKm(
            _userPosition.latitude,
            _userPosition.longitude,
            baseAnchor.latitude,
            baseAnchor.longitude,
          );

          final (icon, color) = _tradeVisuals(title);

          remote.add(
            RadarTechnician(
              id: id,
              name: name,
              trade: title,
              icon: icon,
              color: color,
              rating: rating,
              jobs: jobs,
              distanceKm: areaDistance,
              startingRate: rate,
              latitude: anchor.latitude,
              longitude: anchor.longitude,
              zone: loc,
              isVerified: isVerified,
              distanceIsApproximate: true,
            ),
          );
        }

        setState(() {
          _allTechnicians = remote;
          _isLoadingTechnicians = false;
          final filtered = _filteredTechnicians;
          _selectedTech = filtered.isNotEmpty
              ? filtered.first
              : (remote.isNotEmpty ? remote.first : null);
        });
      }
    } catch (e) {
      debugPrint('[RadarMapSheet Remote Tech Notice]: $e');
      if (mounted) {
        setState(() {
          _isLoadingTechnicians = false;
          _hasTechnicianError = true;
        });
      }
    }
  }

  void _safeMoveMap(LatLng target, double zoom) {
    try {
      _mapController.move(target, zoom);
    } catch (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(target, zoom);
        } catch (_) {}
      });
    }
  }

  Future<void> _fetchRealUserLocation({bool forceMove = false}) async {
    setState(() => _isLocatingUser = true);
    try {
      final loc = await LocationService.getRealTimeLocation();
      if (!mounted) return;
      final shouldApply =
          loc.isFromGps || widget.locationZone.trim().toLowerCase() == 'dhaka';
      if (shouldApply) {
        final nextPos = LatLng(loc.latitude, loc.longitude);
        setState(() {
          _userPosition = nextPos;
          _isLiveGps = loc.isFromGps;
          _gpsAccuracyMeters = loc.accuracyMeters;
          _gpsRecordedAt = loc.recordedAt;
          _isLocatingUser = false;
        });
        _safeMoveMap(nextPos, _currentZoom);
      } else {
        setState(() => _isLocatingUser = false);
        if (forceMove) {
          _safeMoveMap(_userPosition, _currentZoom);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLocatingUser = false);
    }
  }

  void _recenterToUser() {
    setState(() => _currentZoom = 14.5);
    _safeMoveMap(_userPosition, _currentZoom);
    _fetchRealUserLocation(forceMove: true);
  }

  void _zoomIn() {
    setState(() => _currentZoom = math.min(_currentZoom + 1.0, 18.0));
    _mapController.move(_mapController.camera.center, _currentZoom);
  }

  void _zoomOut() {
    setState(() => _currentZoom = math.max(_currentZoom - 1.0, 4.0));
    _mapController.move(_mapController.camera.center, _currentZoom);
  }

  RadarTechnician _withLiveDistance(RadarTechnician tech) {
    final areaAnchor = SkaviaMapTiles.resolveZoneCoordinates(tech.zone);
    final liveDist = LocationService.calculateDistanceKm(
      _userPosition.latitude,
      _userPosition.longitude,
      areaAnchor.latitude,
      areaAnchor.longitude,
    );
    return RadarTechnician(
      id: tech.id,
      name: tech.name,
      trade: tech.trade,
      icon: tech.icon,
      color: tech.color,
      rating: tech.rating,
      jobs: tech.jobs,
      distanceKm: liveDist,
      startingRate: tech.startingRate,
      latitude: tech.latitude,
      longitude: tech.longitude,
      zone: tech.zone,
      isVerified: tech.isVerified,
      distanceIsApproximate: true,
    );
  }

  List<RadarTechnician> get _filteredTechnicians {
    final matching = _allTechnicians.map(_withLiveDistance).where((tech) {
      if (_selectedRadiusKm < 10 && tech.distanceKm > _selectedRadiusKm) {
        return false;
      }
      final lowerTrade = tech.trade.toLowerCase();
      if (_selectedTradeFilter == 'Electrical' &&
          !lowerTrade.contains('electric') &&
          !lowerTrade.contains('wiring')) {
        return false;
      }
      if (_selectedTradeFilter == 'HVAC' &&
          !lowerTrade.contains('ac') &&
          !lowerTrade.contains('hvac') &&
          !lowerTrade.contains('cool')) {
        return false;
      }
      if (_selectedTradeFilter == 'Plumbing' &&
          !lowerTrade.contains('plumb') &&
          !lowerTrade.contains('water')) {
        return false;
      }
      if (_selectedTradeFilter == 'Carpentry' &&
          !lowerTrade.contains('carpent') &&
          !lowerTrade.contains('wood')) {
        return false;
      }
      if (_selectedTradeFilter == 'Renovation' &&
          !lowerTrade.contains('paint') &&
          !lowerTrade.contains('renov')) {
        return false;
      }
      if (_selectedTradeFilter == 'IT' &&
          !lowerTrade.contains('it') &&
          !lowerTrade.contains('cctv') &&
          !lowerTrade.contains('network') &&
          !lowerTrade.contains('security')) {
        return false;
      }
      return true;
    }).toList();
    matching.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return matching;
  }

  @override
  Widget build(BuildContext context) {
    final visibleTechs = _filteredTechnicians;
    final activeSelectedTech = _selectedTech != null
        ? _withLiveDistance(_selectedTech!)
        : null;
    final isBn = AppLanguageService.isBengali;
    final colorScheme = Theme.of(context).colorScheme;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.90,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // 1. Sheet Grabber & Header Bar
          RadarMapHeader(
            locationZone: widget.locationZone,
            onClose: () => Navigator.pop(context),
          ),

          // 2. Radius & Trade Filter Horizontal Strips
          RadarMapFilterBar(
            selectedRadiusKm: _selectedRadiusKm,
            onRadiusChanged: (km) => setState(() => _selectedRadiusKm = km),
            selectedTradeFilter: _selectedTradeFilter,
            onTradeFilterChanged: (val) =>
                setState(() => _selectedTradeFilter = val),
            isBn: isBn,
          ),

          // 3. Real Interactive Street Map Canvas (OpenStreetMap Tiles)
          Expanded(
            child: RadarMapCanvas(
              mapController: _mapController,
              userPosition: _userPosition,
              currentZoom: _currentZoom,
              selectedCustomPoint: _selectedCustomPoint,
              filteredTechnicians: visibleTechs,
              selectedTech: activeSelectedTech,
              locationZone: widget.locationZone,
                        isLiveGps: _isLiveGps,
                        gpsAccuracyMeters: _gpsAccuracyMeters,
                        gpsRecordedAt: _gpsRecordedAt,
                        isLiveTrackingActive: _isLiveTrackingActive,
                        onToggleLiveTracking: _toggleLiveGpsTracking,
              isBn: isBn,
              isLocatingUser: _isLocatingUser,
              isLoadingTechnicians: _isLoadingTechnicians,
              hasTechnicianError: _hasTechnicianError,
              onMapTap: (tapPosition, point) async {
                setState(() {
                  _selectedCustomPoint = point;
                  _isReverseGeocoding = true;
                });
                final geo = await LocationService.reverseGeocode(
                  point.latitude,
                  point.longitude,
                );
                if (mounted) {
                  setState(() {
                    _selectedPointAddress = geo['formatted'];
                    _isReverseGeocoding = false;
                  });
                }
              },
              onTechnicianTap: (tech) {
                setState(() {
                  _selectedTech = tech;
                  _currentZoom = 14.5;
                });
                _mapController.move(
                  LatLng(tech.latitude, tech.longitude),
                  _currentZoom,
                );
              },
              onRecenter: _recenterToUser,
              onZoomIn: _zoomIn,
              onZoomOut: _zoomOut,
            ),
          ),

          // 4. Selected Tap Location Action Banner
          if (_selectedCustomPoint != null)
            RadarLocationBanner(
              selectedPoint: _selectedCustomPoint!,
              selectedAddress: _selectedPointAddress,
              isReverseGeocoding: _isReverseGeocoding,
              onLocationSelected: (chosen) {
                widget.onLocationSelected?.call(chosen);
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
            ),

          // 5. Selected Technician Bottom Preview & Action Card (or honest status strip)
          if (activeSelectedTech != null)
            RadarTechnicianCard(
              technician: activeSelectedTech,
              onBook: () {
                final tech = activeSelectedTech;
                Navigator.pop(context);
                if (widget.onSelectTechnician != null) {
                  widget.onSelectTechnician!(tech);
                }
              },
            )
          else if (_selectedCustomPoint == null)
            SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  border: Border(
                    top: BorderSide(color: colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    if (_isLoadingTechnicians) ...[
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isBn
                              ? 'কাছাকাছি কারিগর খোঁজা হচ্ছে...'
                              : 'Searching for available specialists nearby...',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ] else if (_hasTechnicianError) ...[
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 18,
                        color: colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isBn
                              ? 'কারিগরদের তথ্য লোড করা যায়নি।'
                              : 'Could not load nearby specialists.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: _fetchRemoteTechnicians,
                        child: Text(isBn ? 'আবার চেষ্টা' : 'Retry'),
                      ),
                    ] else ...[
                      Icon(
                        Icons.location_searching_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isBn
                              ? 'এই এলাকায় এখনও কোনো সক্রিয় কারিগর নেই। ম্যাপে ট্যাপ করে আপনার অবস্থান নির্বাচন করুন।'
                              : 'No active specialists in this area yet. Tap the map to pin your location.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
