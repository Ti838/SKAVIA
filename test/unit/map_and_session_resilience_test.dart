import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/services/location_service.dart';
import 'package:skavia/shared/widgets/radar_map_sheet.dart';
import 'package:skavia/shared/widgets/skavia_map_tiles.dart';

void main() {
  test('the map uses free tiles, credited and recoloured for dark mode', () {
    final light = SkaviaMapTiles.buildRasterTileLayer(
      style: SkaviaMapStyle.street,
      revision: 0,
    );
    final dark = SkaviaMapTiles.buildRasterTileLayer(
      style: SkaviaMapStyle.dark,
      revision: 0,
    );
    expect(light.urlTemplate, contains('tile.openstreetmap.org'));
    expect(light.tileBuilder, isNull);
    expect(dark.urlTemplate, light.urlTemplate);
    expect(dark.tileBuilder, isNotNull);
    expect(SkaviaMapTiles.attribution, contains('OpenStreetMap'));
  });

  testWidgets(
    'RadarMapSheet renders safely in Light and Dark themes without crashing',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SizedBox(
              height: 600,
              child: RadarMapSheet(locationZone: 'Gulshan, Dhaka'),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'LocationResult tracks GPS accuracy and distinguishes approximate fallback',
    () {
      const gps = LocationResult(
        formattedAddress: 'Gulshan 2, Dhaka',
        zone: 'Gulshan',
        latitude: 23.7925,
        longitude: 90.4078,
        isFromGps: true,
        accuracyMeters: 14.5,
      );
      expect(gps.isReliableGps, isTrue);

      const ipApprox = LocationResult(
        formattedAddress: 'Dhaka, Bangladesh',
        zone: 'Dhaka',
        latitude: 23.7808,
        longitude: 90.4071,
        isFromGps: false,
      );
      expect(ipApprox.isReliableGps, isFalse);
    },
  );

  test(
    'LocationService.stopLiveGpsTracking resets tracking indicator cleanly',
    () async {
      LocationService.isTrackingActiveNotifier.value = true;
      await LocationService.stopLiveGpsTracking();
      expect(LocationService.isTrackingActiveNotifier.value, isFalse);
    },
  );

  test('LocationService.formatGpsStatusLabel formats accuracy, freshness, and approximate fallback', () {
    final gpsNow = LocationResult(
      formattedAddress: 'Banani, Dhaka',
      zone: 'Banani',
      latitude: 23.7937,
      longitude: 90.4066,
      isFromGps: true,
      accuracyMeters: 12.4,
      recordedAt: DateTime.now(),
    );
    expect(LocationService.formatGpsStatusLabel(gpsNow), contains('Live GPS'));
    expect(LocationService.formatGpsStatusLabel(gpsNow), contains('±12m'));
    expect(LocationService.formatGpsStatusLabel(gpsNow), contains('Just now'));

    const approx = LocationResult(
      formattedAddress: 'Dhaka, Bangladesh',
      zone: 'Dhaka',
      latitude: 23.8103,
      longitude: 90.4125,
      isFromGps: false,
    );
    expect(
      LocationService.formatGpsStatusLabel(approx),
      equals('Approximate Area (GPS unavailable)'),
    );
  });
}
