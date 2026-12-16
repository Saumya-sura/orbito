import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/shared/widgets/orbito_logo_mark.dart';
import 'package:orbito/shared/widgets/responsive_scaffold.dart';

void main() {
  testWidgets('OrbitoLogoMark renders Logo B across all visual presets 3-12', (tester) async {
    for (final preset in OrbitoVisualTheme.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(preset),
          home: const Scaffold(
            body: Column(
              children: [
                OrbitoLogoMark(size: 48),
                OrbitoLogoMark(size: 32, showBadge: false),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'Failed dark preset ${preset.name}');
      expect(find.byType(OrbitoLogoMark), findsNWidgets(2));
    }

    // Light brightness should still keep Dark App Icon B squircle safely without throwing
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.lightThemeFor(OrbitoVisualTheme.spatial),
        home: const Scaffold(body: Center(child: OrbitoLogoMark(size: 64))),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(OrbitoLogoMark), findsOneWidget);
  });

  testWidgets('ResponsiveScaffold desktop sidebar uses OrbitoLogoMark crest', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
        home: const ResponsiveScaffold(
          currentIndex: 0,
          currentLocation: '/',
          child: SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(OrbitoLogoMark), findsOneWidget);
    expect(find.byIcon(Icons.circle_outlined), findsNothing);
    expect(find.text('Orbito'), findsOneWidget);
  });
}
