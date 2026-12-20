import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/commons.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/categories_sort.dart';
import 'package:jmcomic3/configs/search_blocked_words.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_floating_search_bar.dart';
import 'package:jmcomic3/screens/components/comic_pager.dart';
import 'package:jmcomic3/screens/components/compose_ui.dart';
import 'package:jmcomic3/screens/image_search_screen.dart';

import 'components/browser_bottom_sheet.dart';

class SearchScreen extends StatefulWidget {
  final bool active;
  final WidgetBuilder? imageSearchPageBuilder;

  const SearchScreen({
    this.active = true,
    this.imageSearchPageBuilder,
    Key? key,
  }) : super(key: key);

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<SearchHistory> _histories = const [];
  List<Block> _blocks = const [];
  String _query = '';
  String? _resultLabel;
  List<String> _imageSearchQueries = const [];
  SortBy _sortBy = sortByDefault;
  bool _loadingSuggestions = true;
  bool _suggestionsLoaded = false;
  bool _historyExpanded = true;
  final Set<int> _expandedBlocks = {};
  Timer? _suggestionLoadTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    if (widget.active) {
      _scheduleSuggestions();
    }
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active && !_suggestionsLoaded) {
      setState(() {
        _loadingSuggestions = true;
      });
      _scheduleSuggestions();
    }
  }

  @override
  void dispose() {
    _suggestionLoadTimer?.cancel();
    _controller.dispose();
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _scheduleSuggestions() {
    _suggestionLoadTimer?.cancel();
    _suggestionLoadTimer = Timer(
      const Duration(milliseconds: 320),
      () {
        if (mounted) _loadSuggestions();
      },
    );
  }

  Future<void> _loadSuggestions() async {
    if (_suggestionsLoaded) return;
    try {
      final results = await Future.wait<Object>([
        methods.lastSearchHistories(20),
        methods.categories(),
      ]);
      final histories = results[0] as List<SearchHistory>;
      final categories = results[1] as CategoriesResponse;
      blockStore = categories.blocks;
      sortCategories(categories.categories);
      if (!mounted) return;
      setState(() {
        _histories = histories;
        _blocks = _filterBlockedTags(searchBlocks);
        _loadingSuggestions = false;
        _suggestionsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingSuggestions = false;
      });
    }
  }

  Future<void> _refreshSearchHistory() async {
    try {
      final histories = await methods.lastSearchHistories(20);
      if (!mounted) return;
      setState(() {
        _histories = histories;
      });
    } catch (_) {
      // Keep the currently visible history when the refresh fails.
    }
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _submit([String? value, String? displayValue]) {
    final query = (value ?? _controller.text).trim();
    if (query.isEmpty) return;
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _focusNode.unfocus();
    setState(() {
      _query = query;
      _resultLabel = displayValue?.trim();
      _imageSearchQueries = const [];
    });
  }

  void _clearQuery() {
    _controller.clear();
    setState(() {
      _query = '';
      _resultLabel = null;
      _imageSearchQueries = const [];
    });
    _focusNode.requestFocus();
  }

  Future<void> _openImageSearch() async {
    final selected = await Navigator.of(context).push<ImageSearchHit>(
      MaterialPageRoute(
        builder:
            widget.imageSearchPageBuilder ?? (_) => const ImageSearchScreen(),
      ),
    );
    if (selected == null || !mounted) return;
    _submitImageSearch(selected);
  }

  void _submitImageSearch(ImageSearchHit hit) {
    final query = hit.searchQuery;
    if (query.isEmpty) return;
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _focusNode.unfocus();
    setState(() {
      _query = query;
      _resultLabel = hit.displayTitle;
      _imageSearchQueries = hit.searchQueries;
    });
  }

  void _handleBack() {
    if (_query.isNotEmpty) {
      unawaited(_refreshSearchHistory());
      _clearQuery();
      return;
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final showingResults = _query.isNotEmpty;
    return PopScope(
      canPop: !showingResults,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _query.isNotEmpty) {
          _clearQuery();
        }
      },
      child: Scaffold(
        key: const ValueKey('compose-search-page'),
        backgroundColor: scheme.surface,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 12, 6),
                    child: Row(
                      children: [
                        if (showingResults ||
                            Navigator.of(context).canPop()) ...[
                          IconButton.filledTonal(
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            onPressed: _handleBack,
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                showingResults
                                    ? context.l10n.tr(
                                        '搜索结果',
                                        en: 'Search results',
                                      )
                                    : context.l10n.navSearch,
                                style: (showingResults
                                        ? Theme.of(context).textTheme.titleLarge
                                        : Theme.of(context)
                                            .textTheme
                                            .headlineSmall)
                                    ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.4,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                showingResults
                                    ? _resultLabel == null
                                        ? '“$_query”'
                                        : context.l10n.tr(
                                            '以图匹配：$_resultLabel',
                                            en: 'Image match: $_resultLabel',
                                          )
                                    : context.l10n.tr(
                                        '按标题、作者或标签发现漫画',
                                        en: 'Find comics by title, author or tag',
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (showingResults)
                          IconButton.filledTonal(
                            tooltip:
                                '${context.l10n.chooseSort}: ${sortByName(context, _sortBy)}',
                            onPressed: _chooseSort,
                            icon: const Icon(Icons.sort_rounded),
                          ),
                        const BrowserBottomSheetAction(),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: _buildSearchField(context),
                  ),
                  Expanded(
                    child: ComposePageSwitcher(
                      child: _query.isEmpty
                          ? _buildLanding(context)
                          : _buildResults(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(24),
        boxShadow: _focusNode.hasFocus
            ? [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: .12),
                  blurRadius: 22,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: TextField(
        key: const ValueKey('compose-search-field'),
        controller: _controller,
        focusNode: _focusNode,
        textInputAction: TextInputAction.search,
        onSubmitted: _submit,
        decoration: InputDecoration(
          hintText: context.l10n.tr(
            '搜索漫画、作者或关键词',
            en: 'Search comics, authors or keywords',
          ),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const ValueKey('search-image-search'),
                  tooltip: context.l10n.tr('以图搜漫', en: 'Search by image'),
                  onPressed: _openImageSearch,
                  icon: const Icon(Icons.image_search_rounded),
                ),
                if (value.text.isNotEmpty)
                  IconButton(
                    tooltip: context.l10n.tr('清除', en: 'Clear'),
                    onPressed: _clearQuery,
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildLanding(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_loadingSuggestions && widget.active) {
      return ListView(
        key: const ValueKey('search-landing'),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 120),
        children: const [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
          ),
        ],
      );
    }
    if (!_suggestionsLoaded) {
      return const SizedBox.shrink();
    }
    final empty = _histories.isEmpty && _blocks.isEmpty;
    return ListView(
      key: const ValueKey('search-landing'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 120),
      children: [
        if (_histories.isNotEmpty) ...[
          _buildHistoryCard(context),
          const SizedBox(height: 12),
        ],
        for (var index = 0; index < _blocks.length; index++) ...[
          _buildTagBlock(context, index),
          const SizedBox(height: 12),
        ],
        if (empty)
          ComposeSurface(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 42),
            child: Column(
              children: [
                Icon(
                  Icons.manage_search_rounded,
                  size: 48,
                  color: scheme.primary,
                ),
                const SizedBox(height: 14),
                Text(
                  context.l10n.tr(
                    '输入关键词开始搜索',
                    en: 'Enter a keyword to start searching',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHistoryCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ComposeSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.tr('最近搜索', en: 'Recent searches'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                key: const ValueKey('search-history-toggle'),
                tooltip: _historyExpanded
                    ? context.l10n.tr(
                        '收起最近搜索',
                        en: 'Collapse recent searches',
                      )
                    : context.l10n.tr(
                        '展开最近搜索',
                        en: 'Expand recent searches',
                      ),
                onPressed: () {
                  setState(() => _historyExpanded = !_historyExpanded);
                },
                icon: AnimatedRotation(
                  turns: _historyExpanded ? .5 : 0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: const Icon(Icons.expand_more_rounded),
                ),
              ),
              IconButton(
                tooltip: context.l10n.tr(
                  '清除所有历史记录',
                  en: 'Clear all search history',
                ),
                onPressed: _clearSearchHistory,
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _historyExpanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var index = 0; index < _histories.length; index++)
                          _SuggestionPill(
                            label: _histories[index].searchQuery,
                            icon: Icons.north_west_rounded,
                            onTap: () => _submit(_histories[index].searchQuery),
                            onLongPress: () =>
                                _removeSearchHistory(_histories[index]),
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildTagBlock(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final block = _blocks[index];
    final expanded = _expandedBlocks.contains(index);
    const collapsedCount = 12;
    final values = expanded
        ? block.content
        : block.content.take(collapsedCount).toList(growable: false);
    return ComposeSurface(
      key: ValueKey('search-tag-block-$index'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  block.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                _SuggestionPill(
                  label: value,
                  onTap: () => _submit(value),
                ),
            ],
          ),
          if (block.content.length > collapsedCount)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: ValueKey('search-tag-expand-$index'),
                onPressed: () {
                  setState(() {
                    if (expanded) {
                      _expandedBlocks.remove(index);
                    } else {
                      _expandedBlocks.add(index);
                    }
                  });
                },
                icon: Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(
                  expanded
                      ? context.l10n.tr('收起', en: 'Show less')
                      : context.l10n.tr(
                          '显示全部 ${block.content.length} 个标签',
                          en: 'Show all ${block.content.length} tags',
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResults(BuildContext context) {
    final imageSearch = _imageSearchQueries.isNotEmpty;
    return ComicPager(
      key: ValueKey(
        'search-results:$_query:$_sortBy:${imageSearch ? _imageSearchQueries.join('|') : ''}',
      ),
      denseGrid: true,
      onPage: (page) async {
        if (imageSearch) {
          return _loadImageSearchResults(page);
        }
        final response = await methods.comicSearch(_query, _sortBy, page);
        if (page == 1) {
          unawaited(_refreshSearchHistory());
        }
        return InnerComicPage(
          total: response.total,
          list: _filterBlockedComics(response.content),
          redirectAid: response.redirectAid,
        );
      },
    );
  }

  Future<InnerComicPage> _loadImageSearchResults(int page) async {
    if (page > 1 || _imageSearchQueries.isEmpty) {
      return InnerComicPage(total: 0, list: const [], pageSize: 1);
    }
    final responses = await Future.wait(
      _imageSearchQueries.map((query) async {
        try {
          return await methods.comicSearch(
            query,
            _sortBy,
            1,
            recordSearch: false,
          );
        } catch (_) {
          return null;
        }
      }),
    );
    int? redirectAid;
    final merged = <int, ComicSimple>{};
    for (final response in responses.whereType<ComicsResponse>()) {
      redirectAid ??= response.redirectAid;
      for (final comic in response.content) {
        merged.putIfAbsent(comic.id, () => comic);
      }
    }
    if (redirectAid != null) {
      return InnerComicPage(
        total: 0,
        list: const [],
        redirectAid: redirectAid,
        pageSize: 1,
      );
    }
    final list = _filterBlockedComics(merged.values);
    return InnerComicPage(
      total: list.length,
      list: list,
      pageSize: list.isEmpty ? 1 : list.length,
    );
  }

  Future<void> _chooseSort() async {
    final value = await chooseSortBy(context);
    if (!mounted || value == null) return;
    setState(() {
      _sortBy = value;
    });
  }

  List<Block> _filterBlockedTags(Iterable<Block> blocks) {
    if (currentSearchBlockedWords.isEmpty) {
      return blocks.toList(growable: false);
    }
    final result = <Block>[];
    for (final block in blocks) {
      final visible = block.content
          .where((tag) => !matchesSearchBlockedWords(tag))
          .toList(growable: false);
      if (visible.isNotEmpty) {
        result.add(Block(title: block.title, content: visible));
      }
    }
    return result;
  }

  List<ComicSimple> _filterBlockedComics(Iterable<ComicSimple> comics) {
    if (currentSearchBlockedWords.isEmpty) {
      return comics.toList(growable: false);
    }
    return comics.where((comic) {
      final searchable = <String>[
        comic.name,
        comic.author,
        comic.description,
        comic.category.title ?? '',
        comic.category.id ?? '',
        comic.categorySub.title ?? '',
        comic.categorySub.id ?? '',
      ].join('\n');
      return !matchesSearchBlockedWords(searchable);
    }).toList(growable: false);
  }

  Future<void> _clearSearchHistory() async {
    final choice = await chooseListDialog(
      context,
      values: [context.l10n.yes, context.l10n.no],
      title: context.l10n.tr(
        '清除所有历史记录?',
        en: 'Clear all search history?',
      ),
    );
    if (choice != context.l10n.yes) return;
    await methods.clearAllSearchLog();
    if (!mounted) return;
    setState(() {
      _histories = const [];
    });
  }

  Future<void> _removeSearchHistory(SearchHistory history) async {
    final choice = await chooseListDialog(
      context,
      values: [context.l10n.yes, context.l10n.no],
      title: context.l10n.tr(
        '清除历史记录“${history.searchQuery}”?',
        en: 'Clear history “${history.searchQuery}”?',
      ),
    );
    if (choice != context.l10n.yes) return;
    await methods.clearASearchLog(history.searchQuery);
    if (!mounted) return;
    setState(() {
      _histories = _histories
          .where((item) => item.searchQuery != history.searchQuery)
          .toList(growable: false);
    });
  }
}

class _SuggestionPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _SuggestionPill({
    required this.label,
    required this.onTap,
    this.icon,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface.withValues(alpha: .72),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: scheme.primary),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
