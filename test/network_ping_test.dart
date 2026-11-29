import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/host_probe.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/network_ping.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ping display uses the best warm sample', () async {
    final values = [1280, 340];
    final result = await measureHostPing(() async => values.removeAt(0));
    expect(result.coldMilliseconds, 1280);
    expect(result.bestMilliseconds, 340);
    expect(result.samples, 2);
  });

  test('ping display keeps the cold sample when warm-up fails', () async {
    var calls = 0;
    final result = await measureHostPing(() async {
      calls++;
      if (calls == 1) return 820;
      throw StateError('warming failed');
    });
    expect(result.bestMilliseconds, 820);
    expect(result.samples, 1);
  });

  test('ping duration switches from milliseconds to seconds', () {
    expect(formatPingDuration(199), '199 ms');
    expect(formatPingDuration(999), '999 ms');
    expect(formatPingDuration(1234), '1.2 s');
    expect(formatPingDuration(12340), '12 s');
  });

  test('invalid ping values are rejected', () async {
    expect(
      () => measureHostPing(() async => 0),
      throwsStateError,
    );
  });

  test('structured ping keeps the best warm sample', () async {
    final values = [
      const HostProbeResponse(
        ok: true,
        milliseconds: 1280,
        stage: 'complete',
        httpStatus: 200,
      ),
      const HostProbeResponse(
        ok: true,
        milliseconds: 340,
        stage: 'complete',
        httpStatus: 200,
      ),
    ];
    final result =
        await measureHostPingDetailed(() async => values.removeAt(0));

    expect(result.failure, isNull);
    expect(result.result?.coldMilliseconds, 1280);
    expect(result.result?.bestMilliseconds, 340);
    expect(result.result?.samples, 2);
  });

  test('structured API probe parses backend failure details', () async {
    const channel = MethodChannel('methods');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      expect(request['method'], 'probe_server');
      return jsonEncode({
        'error_message': '',
        'response_data': jsonEncode({
          'ok': false,
          'milliseconds': 37,
          'stage': 'http',
          'http_status': 403,
          'message': 'API probe returned HTTP 403',
        }),
      });
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final result = await methods.probeApiHost(
      'api.example.com',
      timeout: const Duration(milliseconds: 500),
    );

    expect(result.ok, isFalse);
    expect(result.stage, 'http');
    expect(result.httpStatus, 403);
    expect(result.milliseconds, 37);
  });

  testWidgets('structured ping failures show the failing network stage',
      (tester) async {
    Future<void> pumpFailure(HostPingFailure failure) {
      return tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NetworkPingStatus.failed(failure: failure),
        ),
      ));
    }

    await pumpFailure(const HostPingFailure(
      stage: 'dns',
      elapsedMilliseconds: 20,
    ));
    expect(find.text('DNS failed'), findsOneWidget);

    await pumpFailure(const HostPingFailure(
      stage: 'timeout',
      elapsedMilliseconds: 1500,
    ));
    expect(find.text('Timed out'), findsOneWidget);

    await pumpFailure(const HostPingFailure(
      stage: 'tls',
      elapsedMilliseconds: 80,
    ));
    expect(find.text('TLS error'), findsOneWidget);

    await pumpFailure(const HostPingFailure(
      stage: 'http',
      elapsedMilliseconds: 120,
      httpStatus: 403,
    ));
    expect(find.text('HTTP 403'), findsOneWidget);
  });
}
