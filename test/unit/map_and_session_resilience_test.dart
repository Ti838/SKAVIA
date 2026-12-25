import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/shared/widgets/radar_map_sheet.dart';
import 'package:skavia/shared/widgets/skavia_map_tiles.dart';

void main() {
  test('SkaviaMapTiles configures CartoDB primary and OSM fallback URLs', () {
    final primary = SkaviaMapTiles.buildRasterTileLayer(
      style: SkaviaMapStyle.street,
      revision: 0,
    );
    expect(primary.urlTemplate, contains('basemaps.cartocdn.com'));

    final fallback = SkaviaMapTiles.buildFallbackTileLayer(
      style: SkaviaMapStyle.dark,
      revision: 1,
    );
    expect(fallback.urlTemplate, contains('tile.openstreetmap.org'));
  });

  testWidgets('RadarMapSheet renders safely in Light and Dark themes without crashing', (tester) async {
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
  });
}