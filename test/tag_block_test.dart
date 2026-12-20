import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/tag_block.dart';
import 'package:jmcomic3/configs/login.dart' as account;
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/tag_block_screen.dart';

const _channel = MethodChannel('methods');

Map<String, Object?> _form({
  bool editable = true,
  bool levelOk = true,
  List<String> saved = const [],
  String generation = '42',
}) =>
    {
      'account_generation': generation,
      'tag_list': [
        for (final tag in ['冒险', '日常', '奇幻', '长标签测试'])
          {'tag': tag, 'tag_label': tag, 'blocked': saved.contains(tag)},
      ],
      'level': levelOk ? 8 : 1,
      'level_ok': levelOk,
      'editable': editable,
      'lock_reason': editable ? '' : (levelOk ? 'cooldown' : 'level'),
      'updated_at_display': saved.isEmpty ? '' : '2026-12-04 10:00',
      'next_editable_at': editable ? '' : '2027-01-04 10:00',
      'confirm_next_preview': '2027-01-04 10:00',
      'saved_tags': saved,
    };

class _Fixture {
  int uid = 42;
  int reads = 0;
  bool failRead = false;
  bool failSave = false;
  bool failRefreshAfterSave = false;
  bool editable = true;
  bool levelOk = true;
  List<String> saved = [];
  Completer<void>? readGate;
  Completer<void>? saveGate;
  final writes = <Map<String, dynamic>>[];

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    Object? response = '';
    var error = '';
    switch (request['method']) {
      case 'load_property':
      case 'save_property':
      case 'logout':
        break;
      case 'property_values_with_prefix':
      case 'remove_properties':
        response = [];
      case 'pre_login':
        response = {
          'pre_set': true,
          'pre_login': true,
          'message': '',
          'self_info': {
            'uid': uid,
            'username': 'Fixture',
            'email': '',
            'emailverified': '',
            'photo': '',
            'fname': 'Fixture',
            'gender': '',
            'message': '',
            'coin': 0,
            'album_favorites': 0,
            's': '',
            'level_name': 'Reader',
            'level': 8,
            'nextLevelExp': 100,
            'exp': '0',
            'expPercent': 0.0,
            'badges': <Object>[],
            'album_favorites_max': 100,
          },
        };
      case 'favorite':
      case 'favorites':
        response = {
          'total': 0,
          'count': 0,
          'list': <Object>[],
          'folder_list': <Object>[],
        };
      case 'pro_info_all':
        response = {
          'pro_info_af': {'is_pro': true, 'expire': 4102444800},
          'pro_info_pat': {'is_pro': true},
        };
      case 'tag_block':
        reads++;
        final snapshot = _form(
          editable: editable,
          levelOk: levelOk,
          saved: saved,
          generation: '$uid',
        );
        await readGate?.future;
        if (failRead) error = 'Synthetic read failure';
        response = snapshot;
      case 'set_tag_block':
        final params = Map<String, dynamic>.from(
          jsonDecode(request['params'] as String) as Map,
        );
        writes.add(params);
        await saveGate?.future;
        if (failSave) {
          error = 'Synthetic ambiguous save';
        } else {
          saved = List<String>.from(params['tags'] as List);
          editable = false;
          failRead = failRefreshAfterSave;
        }
        response = {'status': 'ok', 'msg': ''};
      default:
        throw StateError('Unexpected method ${request['method']}');
    }
    return jsonEncode({
      'error_message': error,
      'response_data': response is String ? response : jsonEncode(response),
    });
  }
}

Future<BuildContext> _mount(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  String locale = 'en',
  bool dark = false,
  double textScale = 1,
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
      locale: Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (value) {
          context = value;
          return Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(value).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TagBlockScreen(),
                ),
              ),
              child: const Text('Open'),
            ),
          );
        },
      ),
    ),
  );
  await account.initLogin(context);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open'));
  await tester.pump();
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 350));
  }
  return context;
}

Future<void> _selectAndReview(WidgetTester tester) async {
  final chip = find.widgetWithText(FilterChip, '冒险');
  await tester.scrollUntilVisible(
    chip,
    240,
    scrollable: find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(chip);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Review and save'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Fixture fixture;

  setUp(() {
    fixture = _Fixture();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  test('tag-block permissions fail closed', () {
    final form = TagBlockState.fromJson(_form());
    expect(form.savedTags, isEmpty);
    expect(form.options, hasLength(4));
    expect(
      () => TagBlockState.fromJson({..._form(), 'editable': null}),
      throwsFormatException,
    );
    expect(
      () => TagBlockState.fromJson({
        ..._form(),
        'saved_tags': ['unknown'],
      }),
      throwsFormatException,
    );
    expect(
      () => TagBlockState.fromJson({
        ..._form(),
        'account_generation': null,
      }),
      throwsFormatException,
    );
  });

  testWidgets('review, cancel and save once with account scope',
      (tester) async {
    await _mount(tester);
    expect(fixture.reads, 1);
    expect(fixture.writes, isEmpty);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Review and save'),
          )
          .onPressed,
      isNull,
    );

    await _selectAndReview(tester);
    expect(find.textContaining('Saving uses this edit opportunity'),
        findsOneWidget);
    expect(fixture.writes, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fixture.writes, isEmpty);

    await tester.tap(find.text('Review and save'));
    await tester.pumpAndSettle();
    fixture.saveGate = Completer<void>();
    await tester.tap(find.text('Confirm save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(fixture.writes, hasLength(1));
    expect(fixture.writes.single, {
      'tags': ['冒险'],
      'confirmed': true,
      'expected_account_generation': '42',
    });
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Saving…'))
          .onPressed,
      isNull,
    );
    fixture.saveGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Blocked tags saved'), findsOneWidget);
    expect(find.text('Editing is locked'), findsOneWidget);
    expect(fixture.writes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow locked layout keeps tags accessible without overflow', (
    tester,
  ) async {
    fixture.editable = false;
    fixture.levelOk = false;
    await _mount(tester, locale: 'zh', textScale: 1.5);
    expect(find.textContaining('当前等级：1'), findsOneWidget);
    expect(find.textContaining('接口可能返回重复漫画'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(FilterChip, '长标签测试'),
      240,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    for (final chip in tester.widgetList<FilterChip>(find.byType(FilterChip))) {
      expect(chip.onSelected, isNull);
      expect(chip.side, BorderSide.none);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('uncertain save requires reload before another attempt', (
    tester,
  ) async {
    await _mount(tester);
    fixture.failSave = true;
    await _selectAndReview(tester);
    await tester.tap(find.text('Confirm save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The save was not confirmed'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Review and save'),
          )
          .onPressed,
      isNull,
    );
    expect(fixture.writes, hasLength(1));
    await tester.tap(find.text('Reload state'));
    await tester.pumpAndSettle();
    expect(fixture.reads, 2);
    expect(fixture.writes, hasLength(1));
  });

  testWidgets('account change cannot submit the previous selection', (
    tester,
  ) async {
    final context = await _mount(tester);
    await _selectAndReview(tester);
    fixture.uid = 43;
    await account.initLogin(context);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm save'));
    await tester.pumpAndSettle();
    expect(fixture.writes, isEmpty);
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, '冒险')).selected,
      isFalse,
    );
  });

  testWidgets('pending read may finish after navigation closes', (
    tester,
  ) async {
    fixture.readGate = Completer<void>();
    final context = await _mount(tester, settle: false);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    fixture.readGate!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(fixture.writes, isEmpty);
  });
}
