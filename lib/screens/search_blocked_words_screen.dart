import 'package:flutter/material.dart';
import 'package:jmcomic3/configs/search_blocked_words.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'components/app_back_button.dart';

Widget searchBlockedWordsSetting(BuildContext context) {
  return StatefulBuilder(
    builder: (context, setState) {
      final count = currentSearchBlockedWords.length;
      return ListTile(
        key: const ValueKey('settings-search-blocked-words'),
        leading: const Icon(Icons.filter_alt_off_outlined),
        title: Text(
          context.l10n.tr('搜索屏蔽词', en: 'Blocked search words'),
        ),
        subtitle: Text(
          count == 0
              ? context.l10n.tr('未设置', en: 'Not configured')
              : context.l10n.tr('$count 个屏蔽词', en: '$count blocked word(s)'),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SearchBlockedWordsScreen(),
            ),
          );
          if (context.mounted) setState(() {});
        },
      );
    },
  );
}

class SearchBlockedWordsScreen extends StatefulWidget {
  const SearchBlockedWordsScreen({super.key});

  @override
  State<SearchBlockedWordsScreen> createState() =>
      _SearchBlockedWordsScreenState();
}

class _SearchBlockedWordsScreenState extends State<SearchBlockedWordsScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: currentSearchBlockedWords.join('\n'),
  );
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await saveSearchBlockedWords(parseSearchBlockedWords(_controller.text));
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      key: const ValueKey('search-blocked-words-page'),
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(
          context.l10n.tr('搜索屏蔽词', en: 'Blocked search words'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.filter_alt_off_rounded,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.tr(
                        '每行输入一个屏蔽词，也可以使用逗号分隔。匹配不区分大小写，'
                        '会应用于搜索结果中的标题、作者、简介和分类标签。',
                        en: 'Enter one blocked word per line, or separate them '
                            'with commas. Matching is case-insensitive and applies '
                            'to search-result titles, authors, descriptions and tags.',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('search-blocked-words-input'),
              controller: _controller,
              enabled: !_saving,
              minLines: 8,
              maxLines: 14,
              autocorrect: false,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                labelText: context.l10n.tr(
                  '屏蔽词列表',
                  en: 'Blocked words',
                ),
                hintText: context.l10n.tr(
                  '例如：\nAI翻译\n某作者名',
                  en: 'For example:\nAI translation\nAuthor name',
                ),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, value, _) {
                final count = parseSearchBlockedWords(value.text).length;
                return Text(
                  context.l10n.tr(
                    '当前 $count 个屏蔽词',
                    en: '$count blocked word(s)',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                );
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          key: const ValueKey('search-blocked-words-save'),
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox.square(
                  dimension: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(context.l10n.tr('保存设置', en: 'Save settings')),
        ),
      ),
    );
  }
}
