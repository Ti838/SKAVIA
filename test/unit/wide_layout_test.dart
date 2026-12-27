import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/shared/widgets/brand_surface.dart';

void main() {
  testWidgets('a header starts on the same line as the page on a computer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Material(
          child: Column(
            children: [
              BrandOverlapHeader(
                header: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Title'),
                ),
                overlapping: SizedBox(height: 50, child: Text('Search')),
              ),
              ReadableWidth(
                child: SizedBox(width: double.infinity, child: Text('Page')),
              ),
            ],
          ),
        ),
      ),
    );
    final title = tester.getTopLeft(find.text('Title')).dx;
    expect(title, tester.getTopLeft(find.text('Page')).dx);
    expect(title, 280);
  });
}
