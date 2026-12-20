import 'dart:convert';

import 'package:event/event.dart';
import 'package:jmcomic3/basic/methods.dart';

const _propertyName = 'searchBlockedWords';
List<String> _searchBlockedWords = const [];

final searchBlockedWordsEvent = Event();

List<String> get currentSearchBlockedWords => _searchBlockedWords;

Future<void> initSearchBlockedWords() async {
  try {
    _searchBlockedWords = parseSearchBlockedWords(
      await methods.loadProperty(_propertyName),
    );
  } catch (_) {
    _searchBlockedWords = const [];
  }
}

Future<void> saveSearchBlockedWords(Iterable<String> values) async {
  final normalized = normalizeSearchBlockedWords(values);
  await methods.saveProperty(_propertyName, jsonEncode(normalized));
  _searchBlockedWords = normalized;
  searchBlockedWordsEvent.broadcast();
}

List<String> parseSearchBlockedWords(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return const [];
  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is Iterable) {
      return normalizeSearchBlockedWords(decoded);
    }
    if (decoded is String) {
      return normalizeSearchBlockedWords(decoded.split(_separatorPattern));
    }
  } catch (_) {
    // Older or hand-edited values are accepted as plain-text input.
  }
  return normalizeSearchBlockedWords(trimmed.split(_separatorPattern));
}

final RegExp _separatorPattern = RegExp(r'[\r\n,，;；]+');

List<String> normalizeSearchBlockedWords(Iterable<dynamic> values) {
  final result = <String>[];
  final seen = <String>{};
  for (final raw in values) {
    for (final part in '$raw'.split(_separatorPattern)) {
      final word = part.trim();
      if (word.isEmpty) continue;
      if (seen.add(word.toLowerCase())) {
        result.add(word);
      }
    }
  }
  return List<String>.unmodifiable(result);
}

bool matchesSearchBlockedWords(
  String text, {
  Iterable<String>? words,
}) {
  final terms = words ?? _searchBlockedWords;
  if (terms.isEmpty || text.isEmpty) return false;
  final lower = text.toLowerCase();
  for (final word in terms) {
    final normalized = word.trim().toLowerCase();
    if (normalized.isNotEmpty && lower.contains(normalized)) {
      return true;
    }
  }
  return false;
}
