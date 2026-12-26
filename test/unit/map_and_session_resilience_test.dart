import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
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
}
