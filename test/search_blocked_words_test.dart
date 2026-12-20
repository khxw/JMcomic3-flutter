import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/reader_info_bar.dart';
import 'package:jmcomic3/configs/search_blocked_words.dart';

const _channel = MethodChannel('methods');

String _response(String data) => jsonEncode({
      'error_message': '',
      'response_data': data,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('search blocked words normalize and match case-insensitively', () {
    final words = parseSearchBlockedWords('AI翻译\n某作者， ai翻译；另一词');
    expect(words, ['AI翻译', '某作者', '另一词']);
    expect(
      matchesSearchBlockedWords('作者：某作者 / 中文', words: words),
      isTrue,
    );
    expect(
      matchesSearchBlockedWords('普通漫画标题', words: words),
      isFalse,
    );
    expect(parseSearchBlockedWords('["标签", "TAG", "tag"]'), ['标签', 'TAG']);
  });

  test('reader info bar and blocked words persist through properties',
      () async {
    final properties = <String, String>{
      'reader_info_bar_visible': 'true',
      'searchBlockedWords': '["测试词"]',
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

    await initSearchBlockedWords();
    expect(currentSearchBlockedWords, ['测试词']);
    await saveSearchBlockedWords(['新词', '新词', '作者，标签']);
    expect(currentSearchBlockedWords, ['新词', '作者', '标签']);
    expect(
      parseSearchBlockedWords(properties['searchBlockedWords']!),
      ['新词', '作者', '标签'],
    );
  });
}
