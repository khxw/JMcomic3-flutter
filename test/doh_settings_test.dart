import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/doh.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/doh_settings_screen.dart';

const _channel = MethodChannel('methods');

String _response(Object? data) => jsonEncode({
      'error_message': '',
      'response_data': jsonEncode(data),
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DoH settings parse and preserve custom values', () {
    final settings = DohSettings.fromJson({
      'mode': 'strict',
      'provider': 'custom',
      'url': 'https://dns.example.com/dns-query',
      'bootstrap_ips': ['1.1.1.1', '8.8.8.8'],
    });

    expect(settings.mode, DohMode.strict);
    expect(settings.provider, DohProvider.custom);
    expect(settings.customUrl, 'https://dns.example.com/dns-query');
    expect(settings.bootstrapIps, '1.1.1.1,8.8.8.8');
  });

  testWidgets('DoH settings can save and test the resolver', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Map<String, dynamic> config = {
      'mode': 'off',
      'provider': 'alidns',
      'url': '',
      'bootstrap_ips': <String>[],
      'endpoint': 'https://dns.alidns.com/dns-query',
    };
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      final method = request['method'];
      final params = request['params'];
      switch (method) {
        case 'get_doh_config':
          return _response({
            'config': config,
            'status': {
              'endpoint': config['endpoint'],
              'last_latency_ms': null,
              'last_error': null,
              'fallback_used': false,
            },
          });
        case 'set_doh_config':
          final values = Map<String, dynamic>.from(
            params is String ? jsonDecode(params) as Map : params as Map,
          );
          config = {
            ...values,
            'endpoint': 'https://dns.alidns.com/dns-query',
          };
          return _response({
            'config': config,
            'status': {
              'endpoint': config['endpoint'],
              'last_latency_ms': null,
              'last_error': null,
              'fallback_used': false,
            },
          });
        case 'test_doh':
          return _response({
            'ok': true,
            'stage': 'doh',
            'latency_ms': 24,
            'addresses': ['93.184.215.14'],
            'message': '',
            'status': {
              'endpoint': 'https://dns.alidns.com/dns-query',
              'last_latency_ms': 24,
              'last_error': null,
              'fallback_used': false,
            },
          });
        default:
          return _response('');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    await initDoh();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: dohSetting()),
    ));

    await tester.tap(find.byKey(const ValueKey('doh-setting')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('doh-settings-page')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Secure DNS (DoH)'), findsWidgets);
    expect(find.byKey(const ValueKey('doh-working-status')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('doh-provider-alidns')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('doh-provider-tencent')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('doh-provider-cloudflare')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('doh-provider-google')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('doh-provider-custom')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('doh-mode-auto')));
    await tester.drag(
      find.byKey(const ValueKey('doh-settings-list')),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('doh-test')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('doh-test-result')),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((widget) => widget.data)
          .whereType<String>()
          .join(' | '),
    );
    expect(find.textContaining('DoH healthy'), findsOneWidget);
    expect(find.textContaining('Last query 24 ms'), findsOneWidget);
    expect(currentDohSettings.mode, DohMode.auto);
    expect(currentDohSettings.provider, DohProvider.alidns);
    expect(tester.takeException(), isNull);
  });
}
