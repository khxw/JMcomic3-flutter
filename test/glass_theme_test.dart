import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/screens/components/glass_ui.dart';

void main() {
  tearDown(() {
    app_theme.theme = '0';
    app_theme.glassTheme = '0';
  });

  test('ink glass follows the reader info bar material', () {
    app_theme.theme = '2';
    app_theme.glassTheme = '2';

    final theme = app_theme.darkTheme;
    final glass = theme.extension<AppGlassTheme>();

    expect(glass, isNotNull);
    expect(glass!.enabled, isTrue);
    expect(glass.blurSigma, 8);
    expect(glass.surfaceColor.a, closeTo(.28, .01));
    expect(glass.borderColor.a, closeTo(.16, .01));
    expect(theme.scaffoldBackgroundColor, Colors.transparent);
  });

  testWidgets('glass surfaces blur and standard surfaces stay opaque',
      (tester) async {
    app_theme.theme = '1';
    app_theme.glassTheme = '1';
    await tester.pumpWidget(
      MaterialApp(
        theme: app_theme.lightTheme,
        home: const Scaffold(
          body: Center(
            child: GlassSurface(
              padding: EdgeInsets.all(16),
              child: Text('Glass'),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);

    app_theme.glassTheme = '0';
    await tester.pumpWidget(
      MaterialApp(
        theme: app_theme.lightTheme,
        home: const Scaffold(
          body: Center(
            child: GlassSurface(
              padding: EdgeInsets.all(16),
              child: Text('Standard'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
