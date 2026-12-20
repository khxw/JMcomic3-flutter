/// Account tag-block form returned by the service. Eligibility and dates
/// belong to the server; the client must not calculate a replacement cooldown.
class TagBlockOption {
  const TagBlockOption({
    required this.tag,
    required this.label,
    required this.blocked,
  });

  final String tag;
  final String label;
  final bool blocked;
}

class TagBlockState {
  const TagBlockState({
    required this.options,
    required this.savedTags,
    required this.level,
    required this.levelOk,
    required this.editable,
    required this.lockReason,
    required this.updatedAt,
    required this.nextEditableAt,
    required this.confirmNextPreview,
    required this.accountGeneration,
  });

  final List<TagBlockOption> options;
  final Set<String> savedTags;
  final int level;
  final bool levelOk;
  final bool editable;
  final String lockReason;
  final String updatedAt;
  final String nextEditableAt;
  final String confirmNextPreview;
  final String accountGeneration;

  factory TagBlockState.fromJson(Map<String, dynamic> json) {
    bool flag(Object? value) => switch (value) {
          true || 1 || '1' => true,
          false || 0 || '0' => false,
          _ => throw const FormatException('Invalid tag-block permission'),
        };
    String optionalText(Object? value) {
      if (value == null) return '';
      if (value is String) return value.trim();
      throw const FormatException('Invalid tag-block date');
    }

    final rawOptions = json['tag_list'];
    final rawSaved = json['saved_tags'];
    final level = int.tryParse('${json['level']}');
    final generation = json['account_generation'];
    if (generation is! String || generation.isEmpty) {
      throw const FormatException('Missing tag-block account scope');
    }
    if (rawOptions is! List ||
        rawSaved is! List ||
        level == null ||
        level < 0) {
      throw const FormatException('Invalid tag-block form');
    }
    final options = <TagBlockOption>[];
    final keys = <String>{};
    for (final entry in rawOptions) {
      if (entry is! Map ||
          entry['tag'] is! String ||
          entry['tag_label'] is! String) {
        throw const FormatException('Invalid tag-block option');
      }
      final tag = entry['tag'] as String;
      final label = entry['tag_label'] as String;
      if (tag.trim().isEmpty || label.trim().isEmpty || !keys.add(tag)) {
        throw const FormatException('Invalid tag-block option');
      }
      options.add(
        TagBlockOption(
          tag: tag,
          label: label,
          blocked: flag(entry['blocked']),
        ),
      );
    }
    if (rawSaved.any((tag) => tag is! String || !keys.contains(tag))) {
      throw const FormatException('Unknown saved tag-block option');
    }
    return TagBlockState(
      options: List.unmodifiable(options),
      savedTags: Set.unmodifiable(rawSaved.cast<String>()),
      level: level,
      levelOk: flag(json['level_ok']),
      editable: flag(json['editable']),
      lockReason: optionalText(json['lock_reason']),
      updatedAt: optionalText(json['updated_at_display']),
      nextEditableAt: optionalText(json['next_editable_at']),
      confirmNextPreview: optionalText(json['confirm_next_preview']),
      accountGeneration: generation,
    );
  }
}
