import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/configs/versions.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/about_screen.dart';

const _methodsChannel = MethodChannel('methods');
const _captureKey = ValueKey('about-page-preview');
final _saveScreenshots = Platform.environment['ABOUT_PAGE_SCREENSHOTS'] == '1';
var _versionInitialized = false;

Widget _host(Widget child, {double textScale = 1}) {
  return MaterialApp(
    theme: darkTheme,
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, navigation) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: navigation!,
      );
    },
    home: RepaintBoundary(key: _captureKey, child: child),
  );
}

void _mockVersionChannel() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_methodsChannel, (call) async {
    return jsonEncode({
      'error_message': '',
      'response_data': jsonEncode(''),
    });
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(_methodsChannel, null),
  );
}

void main() {
  testWidgets('about page exposes app information and project links',
      (tester) async {
    _mockVersionChannel();
    if (!_versionInitialized) {
      await initVersion();
      _versionInitialized = true;
    }

    await tester.pumpWidget(_host(const AboutScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('about-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-app-info')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-fork-badge')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('about-projects-section')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('about-resources-section')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('about-project-link')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('about-upstream-repository')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('about-update-entry')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-license-entry')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('about-third-party-service')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('about-disclaimer')), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('about page stays usable on a narrow screen with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    _mockVersionChannel();
    if (!_versionInitialized) {
      await initVersion();
      _versionInitialized = true;
    }

    await tester.pumpWidget(_host(
      const AboutScreen(),
      textScale: 1.45,
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('about-app-info')), findsOneWidget);
    expect(find.text('Unofficial mod'), findsOneWidget);
    expect(find.text('Unofficial modified fork'), findsOneWidget);
    final headerCenter =
        tester.getCenter(find.byKey(const ValueKey('about-app-info'))).dx;
    expect(
      tester.getCenter(find.byKey(const ValueKey('about-app-title'))).dx,
      closeTo(headerCenter, 1),
    );
    expect(
      tester.getCenter(find.byKey(const ValueKey('about-app-subtitle'))).dx,
      closeTo(headerCenter, 1),
    );
    expect(
      tester.getCenter(find.byKey(const ValueKey('about-app-badges'))).dx,
      closeTo(headerCenter, 1),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('about-app-info'))).width,
      lessThanOrEqualTo(288),
    );
    expect(tester.takeException(), isNull);

    if (_saveScreenshots) {
      await tester.runAsync(() async {
        final boundary =
            tester.renderObject<RenderRepaintBoundary>(find.byKey(_captureKey));
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/about-page/about-page-mobile.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
