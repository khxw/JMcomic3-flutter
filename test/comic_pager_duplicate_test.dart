import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_controller_mode.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_pager.dart';

const _channel = MethodChannel('methods');

ComicSimple _comic(int id) => ComicSimple(
      id: id,
      author: '',
      description: '',
      name: 'Comic $id',
      image: '',
      category: ComicSimpleCategory(),
      categorySub: ComicSimpleCategory(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      return jsonEncode({
        'error_message': '',
        'response_data': '',
      });
    });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  testWidgets('repeated pages pause for manual next instead of ending', (
    tester,
  ) async {
    await initPagerControllerMode();
    await initPagerColumnCount();
    await initPagerCoverRate();
    await initPagerViewMode();

    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: ComicPager(
            onPage: (page) async {
              calls++;
              return InnerComicPage(
                total: 100,
                pageSize: 20,
                list: [_comic(1)],
              );
            },
          ),
        ),
      ),
    );

    for (var i = 0; i < 6; i++) {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(calls, 4);
    expect(find.text('No new comics on several pages'), findsOneWidget);

    await tester.tap(find.text('Next page'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, 5);
    expect(find.text('No new comics on several pages'), findsNothing);
  });
}
