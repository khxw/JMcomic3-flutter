import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/reader_info_bar.dart';

const _channel = MethodChannel('methods');

String _response(String data) => jsonEncode({
      'error_message': '',
      'response_data': data,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reader info bar visibility persists through properties', () async {
    final properties = <String, String>{
      'reader_info_bar_visible': 'true',
    };
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      final method = request['method'];
      final params = request['params'];
      if (method == 'load_property') {
        return _response(properties[params as String] ?? '');
      }
      if (method == 'save_property') {
        final value = jsonDecode(params as String) as Map;
        properties[value['k'] as String] = value['v'] as String;
        return _response('');
      }
      throw StateError('Unexpected method $method');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    await initReaderInfoBar();
    expect(currentReaderInfoBarVisible, isTrue);
    await setReaderInfoBarVisible(false);
    expect(currentReaderInfoBarVisible, isFalse);
    expect(properties['reader_info_bar_visible'], 'false');
  });
}
