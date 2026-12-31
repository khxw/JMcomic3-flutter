import 'dart:convert';

class SortBy {
  final String _value;
  final String _name;

  const SortBy._(this._value, this._name);

  get value => _value;

  @override
  String toString() {
    return _name;
  }
}

const sortByDefault = SortBy._("", "default");
const sortByNew = SortBy._("mr", "newest");
const sortByLike = SortBy._("tf", "like");
const sortByView = SortBy._("mv", "views");
const sortByViewDay = SortBy._("mv_t", "daily");
const sortByViewWeek = SortBy._("mv_w", "weekly");
const sortByViewMonth = SortBy._("mv_m", "monthly");

const sorts = [
  sortByDefault,
  sortByNew,
  sortByLike,
  sortByView,
  sortByViewDay,
  sortByViewWeek,
  sortByViewMonth,
];

int _toInt(dynamic value, {int fallback = 0}) {
  if (value == null) {
    return fallback;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? fallback;
  }
  return fallback;
}

int? _toNullableInt(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? 0;
  return 0;
}

bool _toBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    return const {'1', 'true', 'yes', 'y'}.contains(value.trim().toLowerCase());
  }
  return false;
}

List<String> _imageSearchStrings(dynamic value) {
  if (value is! Iterable) return const [];
  final seen = <String>{};
  final output = <String>[];
  for (final item in value) {
    final text = "$item".trim();
    if (text.isNotEmpty && seen.add(text.toLowerCase())) {
      output.add(text);
    }
  }
  return output;
}

/// Rust 桥接和导入文件可能传入 Map<dynamic, dynamic>、null 或异常标量。
/// 实体层统一收口，避免页面层在恢复下载任务时重复处理边界。
Map<String, dynamic> _toStringDynamicMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    final result = <String, dynamic>{};
    value.forEach((key, mapValue) {
      if (key != null) {
        result["$key"] = mapValue;
      }
    });
    return result;
  }
  return <String, dynamic>{};
}

/// 旧下载导入数据可能缺失列表字段；缺失时按空列表处理。
Iterable<dynamic> _toIterable(dynamic value) {
  if (value is Iterable) {
    return value;
  }
  return const <dynamic>[];
}

bool _looksLikeJsonValue(String input) {
  if (input.isEmpty) {
    return false;
  }
  switch (input.codeUnitAt(0)) {
    case 0x7B: // {
    case 0x5B: // [
    case 0x22: // "
    case 0x2D: // -
    case >= 0x30 && <= 0x39: // 0-9
    case 0x74: // t
    case 0x66: // f
    case 0x6E: // n
      return true;
  }
  return false;
}

/// 下载详情页和阅读器会多次按章节 ID 恢复进度；实体层建一次索引避免重复线性扫描。
/// 如果导入数据出现重复章节 ID，保留首个章节，和旧的顺序遍历查找语义一致。
Map<int, DownloadCreateChapter> _indexChaptersById(
  List<DownloadCreateChapter> chapters,
) {
  final result = <int, DownloadCreateChapter>{};
  for (final chapter in chapters) {
    result.putIfAbsent(chapter.id, () => chapter);
  }
  return Map.unmodifiable(result);
}

class Page<T> {
  late final List<T> list;
  late final int total;
}

class CountPage<T> {
  late final List<T> list;
  late final int total;
  late final int count;

  CountPage.fromJson(Map<String, dynamic> json) {
    total = json["total"];
    count = json["count"];
  }

  Map<String, dynamic> toJson() {
    Map<String, dynamic> json = {};
    json["total"] = total;
    json["count"] = count;
    return json;
  }

  CountPage() {
    total = 0;
    count = 0;
  }
}

class SearchPage {
  SearchPage({required this.searchQuery, required this.total});

  late final String searchQuery;
  late final int total;
  late final int? redirectAid;

  SearchPage.fromJson(Map<String, dynamic> json) {
    searchQuery = "${json['search_query'] ?? ''}";
    total = _toInt(json['total']);
    redirectAid = _toNullableInt(json['redirect_aid']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['search_query'] = searchQuery;
    _data['total'] = total;
    _data['redirect_aid'] = redirectAid;
    return _data;
  }
}

class ImageSearchHit {
  ImageSearchHit({
    required this.source,
    required this.externalId,
    required this.title,
    required this.titleAlt,
    required this.aliases,
    required this.works,
    required this.creators,
    required this.language,
    required this.page,
    required this.similarity,
    required this.url,
    required this.thumbnailUrl,
  });

  final String source;
  final String externalId;
  final String title;
  final String titleAlt;
  final List<String> aliases;
  final List<String> works;
  final List<String> creators;
  final String language;
  final int page;
  final double similarity;
  final String url;
  final String thumbnailUrl;

  factory ImageSearchHit.fromJson(Map<String, dynamic> json) {
    return ImageSearchHit(
      source: "${json['source'] ?? ''}".trim(),
      externalId: "${json['external_id'] ?? ''}".trim(),
      title: "${json['title'] ?? ''}".trim(),
      titleAlt: "${json['title_alt'] ?? ''}".trim(),
      aliases: _imageSearchStrings(json['aliases']),
      works: _imageSearchStrings(json['works']),
      creators: _imageSearchStrings(json['creators']),
      language: "${json['language'] ?? ''}".trim(),
      page: _toInt(json['page']),
      similarity: _toDouble(json['similarity']),
      url: "${json['url'] ?? ''}".trim(),
      thumbnailUrl: "${json['thumbnail_url'] ?? ''}".trim(),
    );
  }

  String get displayTitle {
    if (title.isNotEmpty) return title;
    if (titleAlt.isNotEmpty) return titleAlt;
    if (externalId.isNotEmpty) return '$sourceLabel #$externalId';
    return sourceLabel;
  }

  String get sourceLabel {
    switch (source.toLowerCase()) {
      case 'jmcomic':
        return 'JMComic';
      case 'nhentai':
        return 'nhentai';
      case 'ehentai':
        return 'E-Hentai';
      case 'exhentai':
      case 'panda':
        return 'ExHentai';
      case 'dmzj':
        return '动漫之家';
      case 'manhuacat':
        return '漫画猫';
      default:
        return source.isEmpty ? '未知来源' : source;
    }
  }

  String get searchQuery {
    final queries = searchQueries;
    return queries.isEmpty ? '' : queries.first;
  }

  List<String> get searchQueries {
    if (source.toLowerCase() == 'jmcomic') {
      final match = RegExp(r'\d+').firstMatch(externalId);
      if (match != null) return [match.group(0)!];
    }
    final raw = <String>[
      ...works,
      if (titleAlt.isNotEmpty) titleAlt,
      ...aliases,
      if (title.isNotEmpty) title,
      ...creators,
    ];
    final seen = <String>{};
    final queries = <String>[];

    void add(String value) {
      final trimmed = value.trim();
      if (trimmed.length < 2) return;
      final key = trimmed.toLowerCase();
      if (seen.add(key)) queries.add(trimmed);
    }

    for (final value in raw) {
      add(value);
      for (final part in value.split(RegExp(r'\s*[/|｜]\s*'))) {
        add(part);
      }
      final stripped = value
          .replaceAll(RegExp(r'\[[^\]]*\]|\([^)]*\)|【[^】]*】'), ' ')
          .replaceAll(
            RegExp(
              r'\b(?:chinese|english|japanese|translated)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(RegExp(r'中文|漢化|汉化|中国翻訳|翻譯|翻译'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      add(stripped);
      if (queries.length >= 8) break;
    }
    return List<String>.unmodifiable(queries.take(8));
  }
}

class ImageSearchResponse {
  ImageSearchResponse({
    required this.resultId,
    required this.status,
    required this.partial,
    required this.elapsedMs,
    required this.warnings,
    required this.hits,
  });

  final String resultId;
  final String status;
  final bool partial;
  final int elapsedMs;
  final List<String> warnings;
  final List<ImageSearchHit> hits;

  factory ImageSearchResponse.fromJson(Map<String, dynamic> json) {
    return ImageSearchResponse(
      resultId: "${json['result_id'] ?? ''}",
      status: "${json['status'] ?? ''}",
      partial: json['partial'] == true,
      elapsedMs: _toInt(json['elapsed_ms']),
      warnings: List<dynamic>.from(json['warnings'] ?? const [])
          .map((value) => "$value")
          .where((value) => value.trim().isNotEmpty)
          .toList(growable: false),
      hits: List<dynamic>.from(json['hits'] ?? const [])
          .whereType<Map>()
          .map(
            (value) => ImageSearchHit.fromJson(
              Map<String, dynamic>.from(value),
            ),
          )
          .toList(growable: false),
    );
  }
}

class ComicsResponse extends SearchPage {
  late final List<ComicSimple> content;
  late final int? pageSize;

  ComicsResponse.fromJson(Map<String, dynamic> json) : super.fromJson(json) {
    pageSize = _toNullableInt(json['page_size']);
    content = List.from(json['content'] ?? [])
        .whereType<Map>()
        .map((e) => ComicSimple.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Map<String, dynamic> toJson() {
    final _data = super.toJson();
    _data['content'] = content;
    if (pageSize != null) _data['page_size'] = pageSize;
    return _data;
  }
}

class ComicSimple extends ComicBasic {
  ComicSimple({
    required int id,
    required String author,
    required String description,
    required String name,
    required String image,
    int? updateAt,
    int? addtime,
    String? adddate,
    required this.category,
    required this.categorySub,
  }) : super(
          id: id,
          author: author,
          description: description,
          name: name,
          image: image,
          updateAt: updateAt,
          addtime: addtime,
          adddate: adddate,
        );

  late final ComicSimpleCategory category;
  late final ComicSimpleCategory categorySub;

  ComicSimple.fromJson(Map<String, dynamic> json) : super.fromJson(json) {
    final categoryMap = json['category'];
    final categorySubMap = json['category_sub'];
    category = ComicSimpleCategory.fromJson(
      categoryMap is Map<String, dynamic>
          ? categoryMap
          : (categoryMap is Map ? Map<String, dynamic>.from(categoryMap) : {}),
    );
    categorySub = ComicSimpleCategory.fromJson(
      categorySubMap is Map<String, dynamic>
          ? categorySubMap
          : (categorySubMap is Map
              ? Map<String, dynamic>.from(categorySubMap)
              : {}),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    final _data = super.toJson();
    _data['category'] = category.toJson();
    _data['category_sub'] = categorySub.toJson();
    return _data;
  }
}

class ComicSimpleCategory {
  ComicSimpleCategory({this.id, this.title});

  late final String? id;
  late final String? title;

  ComicSimpleCategory.fromJson(Map<String, dynamic> json) {
    final idValue = json['id'];
    final titleValue = json['title'];
    final normalizedId = idValue == null ? null : "$idValue".trim();
    final normalizedTitle = titleValue == null ? null : "$titleValue".trim();
    id = (normalizedId == null || normalizedId.isEmpty) ? null : normalizedId;
    title = (normalizedTitle == null || normalizedTitle.isEmpty)
        ? null
        : normalizedTitle;
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['title'] = title;
    return _data;
  }
}

class CategoriesResponse {
  CategoriesResponse({required this.categories, required this.blocks});

  late final List<Categories> categories;
  late final List<Block> blocks;

  CategoriesResponse.fromJson(Map<String, dynamic> json) {
    categories = List.from(
      json['categories'],
    ).map((e) => Categories.fromJson(e)).toList();
    blocks = List.from(json['blocks']).map((e) => Block.fromJson(e)).toList();
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['categories'] = categories.map((e) => e.toJson()).toList();
    _data['blocks'] = blocks.map((e) => e.toJson()).toList();
    return _data;
  }
}

class Categories {
  Categories({
    required this.id,
    required this.name,
    required this.slug,
    required this.totalAlbums,
    this.type,
  });

  late final int id;
  late final String name;
  late final String slug;
  late final int totalAlbums;
  late final String? type;

  Categories.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    name = json['name'];
    slug = json['slug'];
    totalAlbums = json['total_albums'];
    type = null;
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['name'] = name;
    _data['slug'] = slug;
    _data['total_albums'] = totalAlbums;
    _data['type'] = type;
    return _data;
  }
}

class Block {
  Block({required this.title, required this.content});

  late final String title;
  late final List<String> content;

  Block.fromJson(Map<String, dynamic> json) {
    title = json['title'];
    content = List.castFrom<dynamic, String>(json['content']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['title'] = title;
    _data['content'] = content;
    return _data;
  }
}

class AlbumResponse {
  AlbumResponse({
    required this.id,
    required this.name,
    required this.author,
    required this.images,
    required this.description,
    required this.totalViews,
    required this.likes,
    required this.series,
    required this.seriesId,
    required this.commentTotal,
    required this.tags,
    required this.works,
    required this.relatedList,
    required this.liked,
    required this.isFavorite,
    this.updateAt,
    this.addtime,
  });

  late final int id;
  late final String name;
  late final List<String> author;
  late final List<String> images;
  late final String description;
  late final int totalViews;
  late final int likes;
  late final List<Series> series;
  late final int seriesId;
  late final int commentTotal;
  late final List<String> tags;
  late final List<String> works;
  late final List<ComicBasic> relatedList;
  late final bool liked;
  late bool isFavorite;
  late final int? updateAt;
  late final int? addtime;

  /// 在线阅读的“从头开始”入口按章节 sort 选择首章，但不能原地重排 series。
  /// 章节列表还会被页面直接用于按钮展示，原地排序会让 UI 顺序和后端返回顺序意外漂移。
  int get initialReadableChapterId => _firstSeriesBySort(series)?.id ?? id;

  /// 详情接口通常不返回 `update_at`，书架刷新需要用最新章节时间兜底。
  int get latestUpdateChapterId => _lastSeriesBySort(series)?.id ?? id;

  AlbumResponse.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    name = json['name'];
    author = List.castFrom<dynamic, String>(json['author']);
    images = List.castFrom<dynamic, String>(json['images']);
    description = json['description'];
    totalViews = json['total_views'];
    likes = json['likes'];
    series = List.from(json['series']).map((e) => Series.fromJson(e)).toList();
    seriesId = json['series_id'];
    commentTotal = json['comment_total'];
    tags = List.castFrom<dynamic, String>(json['tags']);
    works = List.castFrom<dynamic, String>(json['works']);
    relatedList = List.from(
      json['related_list'],
    ).map((e) => ComicBasic.fromJson(e)).toList();
    liked = json['liked'];
    isFavorite = json['is_favorite'];
    updateAt = _parseNullableInt(json['update_at']);
    addtime = _parseNullableInt(json['addtime']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['name'] = name;
    _data['author'] = author;
    _data['images'] = images;
    _data['description'] = description;
    _data['total_views'] = totalViews;
    _data['likes'] = likes;
    _data['series'] = series.map((e) => e.toJson()).toList();
    _data['series_id'] = seriesId;
    _data['comment_total'] = commentTotal;
    _data['tags'] = tags;
    _data['works'] = works;
    _data['related_list'] = relatedList.map((e) => e.toJson()).toList();
    _data['liked'] = liked;
    _data['is_favorite'] = isFavorite;
    _data['update_at'] = updateAt;
    _data['addtime'] = addtime;
    return _data;
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.trim());
    }
    return null;
  }
}

class Series {
  Series({required this.id, required this.name, required this.sort});

  late final int id;
  late final String name;
  late final String sort;

  Series.fromJson(Map<String, dynamic> json) {
    id = _toInt(json['id']);
    name = "${json['name'] ?? ''}";
    sort = "${json['sort'] ?? ''}";
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['name'] = name;
    _data['sort'] = sort;
    return _data;
  }
}

Series? _firstSeriesBySort(List<Series> series) {
  Series? result;
  var resultSort = 0x7fffffff;
  for (final item in series) {
    final sort = int.tryParse(item.sort.trim()) ?? 0x7fffffff;
    if (result == null || sort < resultSort) {
      result = item;
      resultSort = sort;
    }
  }
  return result;
}

Series? _lastSeriesBySort(List<Series> series) {
  Series? result;
  var resultSort = -1;
  for (final item in series) {
    final sort = int.tryParse(item.sort.trim()) ?? -1;
    if (result == null || sort > resultSort) {
      result = item;
      resultSort = sort;
    }
  }
  return result;
}

class ComicBasic {
  ComicBasic({
    required this.id,
    required this.author,
    required this.description,
    required this.name,
    required this.image,
    this.updateAt,
    this.addtime,
    this.adddate,
  });

  late final int id;
  late final String author;
  late final String description;
  late final String name;
  late final String image;
  late final int? updateAt;
  late final int? addtime;
  late final String? adddate;

  ComicBasic.fromJson(Map<String, dynamic> json) {
    id = _toInt(json['id']);
    author = "${json['author'] ?? ''}";
    description = "${json['description'] ?? ''}";
    name = "${json['name'] ?? ''}";
    image = "${json['image'] ?? ''}";
    updateAt = _toNullableInt(json['update_at']);
    addtime = _toNullableInt(json['addtime']);
    final rawAdddate = json['adddate'];
    final normalizedAdddate = rawAdddate?.toString().trim();
    adddate = normalizedAdddate == null || normalizedAdddate.isEmpty
        ? null
        : normalizedAdddate;
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['author'] = author;
    _data['description'] = description;
    _data['name'] = name;
    _data['image'] = image;
    _data['update_at'] = updateAt;
    _data['addtime'] = addtime;
    _data['adddate'] = adddate;
    return _data;
  }
}

class BookshelfUpdateResult {
  BookshelfUpdateResult({
    required this.id,
    required this.ok,
    required this.name,
    required this.author,
    required this.description,
    required this.image,
    required this.updateAt,
    required this.addtime,
    required this.error,
  });

  final int id;
  final bool ok;
  final String name;
  final String author;
  final String description;
  final String image;
  final int? updateAt;
  final int? addtime;
  final String error;

  factory BookshelfUpdateResult.fromJson(Map<String, dynamic> json) {
    return BookshelfUpdateResult(
      id: _toInt(json['id']),
      ok: json['ok'] == true,
      name: "${json['name'] ?? ''}",
      author: "${json['author'] ?? ''}",
      description: "${json['description'] ?? ''}",
      image: "${json['image'] ?? ''}",
      updateAt: _toNullableInt(json['update_at']),
      addtime: _toNullableInt(json['addtime']),
      error: "${json['error'] ?? ''}",
    );
  }
}

class ChapterResponse {
  ChapterResponse({
    required this.id,
    required this.series,
    required this.tags,
    required this.name,
    required this.images,
    required this.seriesId,
    required this.isFavorite,
    required this.liked,
    this.addtime,
    this.offlineImages,
  });

  late final int id;
  late final List<Series> series;
  late final String tags;
  late final String name;
  late final List<String> images;
  late final int seriesId;
  late final bool isFavorite;
  late final bool liked;
  late final int? addtime;

  /// Optional local metadata supplied by an offline owner.  It is deliberately
  /// not serialized as part of the legacy chapter wire response.
  late final List<DlImage>? offlineImages;

  ChapterResponse.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    series = List.from(json['series']).map((e) => Series.fromJson(e)).toList();
    tags = json['tags'];
    name = json['name'];
    images = List.castFrom<dynamic, String>(json['images']);
    seriesId = json['series_id'];
    isFavorite = json['is_favorite'];
    liked = json['liked'];
    addtime = _toNullableInt(json['addtime']);
    offlineImages = null;
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['series'] = series.map((e) => e.toJson()).toList();
    _data['tags'] = tags;
    _data['name'] = name;
    _data['images'] = images;
    _data['series_id'] = seriesId;
    _data['is_favorite'] = isFavorite;
    _data['liked'] = liked;
    if (addtime != null) _data['addtime'] = addtime;
    return _data;
  }
}

class ImageSize {
  ImageSize({required this.h, required this.w});

  late final int h;
  late final int w;

  ImageSize.fromJson(Map<String, dynamic> json) {
    // image_size 由 Rust 返回；测试桩、旧桥接或手工脚本可能给字符串数字，实体层统一兜底。
    h = _toInt(json['h']);
    w = _toInt(json['w']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['h'] = h;
    _data['w'] = w;
    return _data;
  }
}

class Comment {
  Comment({
    required this.AID,
    required this.CID,
    required this.UID,
    required this.username,
    required this.nickname,
    required this.likes,
    required this.isLiked,
    required this.gender,
    required this.updateAt,
    required this.addtime,
    required this.parentCID,
    required this.expinfo,
    required this.name,
    required this.content,
    required this.photo,
    required this.spoiler,
    required this.replys,
  });

  late final int? AID;
  late final int CID;
  late final int UID;
  late final String username;
  late final String nickname;
  late final int likes;
  late final bool isLiked;
  late final String gender;
  late final String updateAt;
  late final String addtime;
  late final int parentCID;
  late final Expinfo expinfo;
  late final String name;
  late final String content;
  late final String photo;
  late final int spoiler;
  late final List<Comment> replys;

  Comment.fromJson(Map<String, dynamic> json) {
    AID = json['AID'];
    CID = json['CID'];
    UID = json['UID'];
    username = json['username'];
    nickname = json['nickname'];
    likes = json['likes'];
    final rawLiked = json['is_liked'] ?? json['liked'];
    isLiked = rawLiked == true ||
        rawLiked == 1 ||
        '$rawLiked'.trim().toLowerCase() == 'true' ||
        '$rawLiked'.trim() == '1';
    gender = json['gender'];
    updateAt = json['update_at'];
    addtime = json['addtime'];
    parentCID = json['parent_CID'];
    expinfo = Expinfo.fromJson(json['expinfo']);
    name = json['name'];
    content = json['content'];
    photo = json['photo'];
    spoiler = json['spoiler'];
    replys = List.from(
      json['replys'],
    ).map((e) => Comment.fromJson(e)).cast<Comment>().toList();
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['AID'] = AID;
    _data['CID'] = CID;
    _data['UID'] = UID;
    _data['username'] = username;
    _data['nickname'] = nickname;
    _data['likes'] = likes;
    _data['is_liked'] = isLiked;
    _data['gender'] = gender;
    _data['update_at'] = updateAt;
    _data['addtime'] = addtime;
    _data['parent_CID'] = parentCID;
    _data['expinfo'] = expinfo.toJson();
    _data['name'] = name;
    _data['content'] = content;
    _data['photo'] = photo;
    _data['spoiler'] = spoiler;
    _data['replys'] = replys.map((e) => e.toJson()).toList();
    return _data;
  }
}

class Expinfo {
  Expinfo({
    required this.levelName,
    required this.level,
    required this.nextLevelExp,
    required this.exp,
    required this.expPercent,
    required this.uid,
    required this.badges,
  });

  late final String levelName;
  late final int level;
  late final int nextLevelExp;
  late final String exp;
  late final double expPercent;
  late final int uid;
  late final List<Badge> badges;

  Expinfo.fromJson(Map<String, dynamic> json) {
    levelName = json['level_name'];
    level = json['level'];
    nextLevelExp = json['nextLevelExp'];
    exp = json['exp'];
    expPercent = json['expPercent'];
    uid = json['uid'];
    badges = List.from(json['badges']).map((e) => Badge.fromJson(e)).toList();
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['level_name'] = levelName;
    _data['level'] = level;
    _data['nextLevelExp'] = nextLevelExp;
    _data['exp'] = exp;
    _data['expPercent'] = expPercent;
    _data['uid'] = uid;
    _data['badges'] = badges.map((e) => e.toJson()).toList();
    return _data;
  }
}

class Badge {
  Badge({required this.content, required this.name, required this.id});

  late final String content;
  late final String name;
  late final String id;

  Badge.fromJson(Map<String, dynamic> json) {
    content = json['content'];
    name = json['name'];
    id = json['id'];
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['content'] = content;
    _data['name'] = name;
    _data['id'] = id;
    return _data;
  }
}

class CommentPage extends Page<Comment> {
  CommentPage.fromJson(Map<String, dynamic> json) {
    list = List.from(json['list']).map((e) => Comment.fromJson(e)).toList();
    total = json['total'];
  }
}

class PreLoginResponse {
  PreLoginResponse({
    required this.preSet,
    required this.preLogin,
    required this.selfInfo,
    required this.message,
  });

  late final bool preSet;
  late final bool preLogin;
  late final SelfInfo? selfInfo;
  late final String? message;

  PreLoginResponse.fromJson(Map<String, dynamic> json) {
    preSet = json['pre_set'];
    preLogin = json['pre_login'];
    if (json['self_info'] != null) {
      selfInfo = SelfInfo.fromJson(json['self_info']);
    } else {
      selfInfo = null;
    }
    message = json['message'];
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['pre_set'] = preSet;
    _data['pre_login'] = preLogin;
    _data['self_info'] = selfInfo?.toJson();
    _data['message'] = message;
    return _data;
  }
}

class SelfInfo {
  SelfInfo({
    required this.uid,
    required this.username,
    required this.email,
    required this.emailverified,
    required this.photo,
    required this.fname,
    required this.gender,
    required this.message,
    required this.coin,
    required this.albumFavorites,
    required this.s,
    required this.levelName,
    required this.level,
    required this.nextLevelExp,
    required this.exp,
    required this.expPercent,
    required this.badges,
    required this.albumFavoritesMax,
  });

  late final int uid;
  late final String username;
  late final String email;
  late final String emailverified;
  late final String photo;
  late final String fname;
  late final String gender;
  late final String message;
  late final int coin;
  late final int albumFavorites;
  late final String s;
  late final String levelName;
  late final int level;
  late final int nextLevelExp;
  late final String exp;
  late final double expPercent;
  late final List<dynamic> badges;
  late final int albumFavoritesMax;

  SelfInfo.fromJson(Map<String, dynamic> json) {
    uid = json['uid'];
    username = json['username'];
    email = json['email'];
    emailverified = json['emailverified'];
    photo = json['photo'];
    fname = json['fname'];
    gender = json['gender'];
    message = json['message'];
    coin = json['coin'];
    albumFavorites = json['album_favorites'];
    s = json['s'];
    levelName = json['level_name'];
    level = json['level'];
    nextLevelExp = json['nextLevelExp'];
    exp = json['exp'];
    expPercent = json['expPercent'];
    badges = List.castFrom<dynamic, dynamic>(json['badges']);
    albumFavoritesMax = json['album_favorites_max'];
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['uid'] = uid;
    _data['username'] = username;
    _data['email'] = email;
    _data['emailverified'] = emailverified;
    _data['photo'] = photo;
    _data['fname'] = fname;
    _data['gender'] = gender;
    _data['message'] = message;
    _data['coin'] = coin;
    _data['album_favorites'] = albumFavorites;
    _data['s'] = s;
    _data['level_name'] = levelName;
    _data['level'] = level;
    _data['nextLevelExp'] = nextLevelExp;
    _data['exp'] = exp;
    _data['expPercent'] = expPercent;
    _data['badges'] = badges;
    _data['album_favorites_max'] = albumFavoritesMax;
    return _data;
  }
}

class FavoriteFolder {
  FavoriteFolder({required this.fid, required this.uid, required this.name});

  late final String fid;
  late final String uid;
  late final String name;

  FavoriteFolder.fromJson(Map<String, dynamic> json) {
    fid = json['FID'];
    uid = json['UID'];
    name = json['name'];
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['FID'] = fid;
    _data['UID'] = uid;
    _data['name'] = name;
    return _data;
  }
}

class Favorite extends CountPage<ComicSimple> {
  late final List<FavoriteFolderItem> folderList;
  Favorite.fromJson(Map<String, dynamic> json) : super.fromJson(json) {
    list = List.from(json['list']).map((e) => ComicSimple.fromJson(e)).toList();
    folderList = List.from(
      json['folder_list'],
    ).map((e) => FavoriteFolderItem.fromJson(e)).toList();
  }

  @override
  Map<String, dynamic> toJson() {
    final _data = super.toJson();
    _data['list'] = list;
    _data['folder_list'] = folderList;
    return _data;
  }

  Favorite() : super() {
    list = [];
    folderList = [];
  }
}

class FavoriteFolderItem {
  FavoriteFolderItem({
    required this.fid,
    required this.uid,
    required this.name,
  });

  late final int fid;
  late final int uid;
  late final String name;

  FavoriteFolderItem.fromJson(Map<String, dynamic> json) {
    fid = json['FID'];
    uid = json['UID'];
    name = json['name'];
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['FID'] = fid;
    _data['UID'] = uid;
    _data['name'] = name;
    return _data;
  }
}

class FavoritesResponse extends CountPage<ComicSimple> {
  FavoritesResponse.fromJson(Map<String, dynamic> json) : super.fromJson(json) {
    list = List.from(json['list']).map((e) => ComicSimple.fromJson(e)).toList();
  }

  @override
  Map<String, dynamic> toJson() {
    final _data = super.toJson();
    _data['list'] = list;
    return _data;
  }
}

class WeekFilterResponse extends Page<ComicSimple> {
  WeekFilterResponse.fromJson(Map<String, dynamic> json) {
    list = List.from(json['list']).map((e) => ComicSimple.fromJson(e)).toList();
    total = json['total'];
  }
}

class ActionResponse {
  ActionResponse({required this.status, required this.msg, required this.type});

  late final String status;
  late final String msg;
  late final String type;

  ActionResponse.fromJson(Map<String, dynamic> json) {
    status = json['status'];
    msg = json['msg'];
    type = json['type'];
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['status'] = status;
    _data['msg'] = msg;
    _data['type'] = type;
    return _data;
  }
}

class InnerComicPage {
  final int total;
  final List<ComicSimple> list;
  final int? redirectAid;
  // 接口明确提供的单页容量，不应传入当前页实际条数。
  final int? pageSize;

  InnerComicPage({
    required this.total,
    required this.list,
    this.redirectAid,
    this.pageSize,
  });

  // 未提供有效容量时，分页器用首个非空批次的条数推算并保留容量。
  int get effectivePageSize =>
      pageSize != null && pageSize! > 0 ? pageSize! : list.length;
}

class CommentResponse {
  CommentResponse({
    required this.msg,
    required this.status,
    required this.aid,
    required this.cid,
    required this.spoiler,
  });

  late final String msg;
  late final String status;
  late final int aid;
  late final int cid;
  late final String spoiler;

  bool get isSuccess {
    final normalized = status.trim().toLowerCase();
    return cid > 0 ||
        normalized == '1' ||
        normalized == 'true' ||
        normalized == 'success' ||
        normalized == 'ok';
  }

  CommentResponse.fromJson(Map<String, dynamic> json) {
    msg = '${json['msg'] ?? ''}';
    status = '${json['status'] ?? ''}';
    aid = int.tryParse('${json['aid'] ?? 0}') ?? 0;
    cid = int.tryParse('${json['cid'] ?? 0}') ?? 0;
    spoiler = '${json['spoiler'] ?? ''}';
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['msg'] = msg;
    _data['status'] = status;
    _data['aid'] = aid;
    _data['cid'] = cid;
    _data['spoiler'] = spoiler;
    return _data;
  }
}

class ViewLog {
  ViewLog({
    required this.id,
    required this.author,
    required this.description,
    required this.name,
    required this.lastViewTime,
    required this.lastViewChapterId,
    required this.lastViewPage,
  });

  late final int id;
  late final String author;
  late final String description;
  late final String name;
  late final int lastViewTime;
  late final int lastViewChapterId;
  late final int lastViewPage;

  ViewLog.fromJson(Map<String, dynamic> json) {
    // 阅读历史来自 Rust 本地存储和 WebDAV 合并结果，旧数据可能把数字写成字符串。
    id = _toInt(json['id']);
    author = "${json['author'] ?? ''}";
    description = "${json['description'] ?? ''}";
    name = "${json['name'] ?? ''}";
    lastViewTime = _toInt(json['last_view_time']);
    lastViewChapterId = _toInt(json['last_view_chapter_id']);
    lastViewPage = _toInt(json['last_view_page']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['author'] = author;
    _data['description'] = description;
    _data['name'] = name;
    _data['last_view_time'] = lastViewTime;
    _data['last_view_chapter_id'] = lastViewChapterId;
    _data['last_view_page'] = lastViewPage;
    return _data;
  }
}

class GamePage {
  GamePage({
    required this.games,
    required this.gamesTotal,
    required this.categories,
    required this.hotGames,
  });

  late final List<Game> games;
  late final String gamesTotal;
  late final List<GameCategory> categories;
  late final List<Game> hotGames;

  GamePage.fromJson(Map<String, dynamic> json) {
    games = List.from(json['games']).map((e) => Game.fromJson(e)).toList();
    gamesTotal = json['games_total'];
    categories = List.from(
      json['categories'],
    ).map((e) => GameCategory.fromJson(e)).toList();
    hotGames = List.from(
      json['hot_games'],
    ).map((e) => Game.fromJson(e)).toList();
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['games'] = games.map((e) => e.toJson()).toList();
    _data['games_total'] = gamesTotal;
    _data['categories'] = categories.map((e) => e.toJson()).toList();
    _data['hot_games'] = hotGames.map((e) => e.toJson()).toList();
    return _data;
  }
}

class Game {
  Game({
    required this.gid,
    required this.title,
    required this.description,
    required this.tags,
    required this.link,
    required this.linkTitle,
    required this.photo,
    required this.type,
    required this.categories,
    required this.updateAt,
    required this.totalClicks,
    required this.orderRank,
    required this.status,
    required this.showLang,
  });

  late final int gid;
  late final String title;
  late final String description;
  late final String tags;
  late final String link;
  late final String linkTitle;
  late final String photo;
  late final List<String> type;
  late final GameCategory categories;
  late final int updateAt;
  late final int totalClicks;
  late final int orderRank;
  late final int status;
  late final List<String> showLang;

  Game.fromJson(Map<String, dynamic> json) {
    gid = json['gid'];
    title = json['title'];
    description = json['description'];
    tags = json['tags'];
    link = json['link'];
    linkTitle = json['link_title'];
    photo = json['photo'];
    type = List.castFrom<dynamic, String>(json['type']);
    categories = GameCategory.fromJson(json['categories']);
    updateAt = json['update_at'];
    totalClicks = json['total_clicks'];
    orderRank = json['order_rank'];
    status = json['status'];
    showLang = List.castFrom<dynamic, String>(json['show_lang']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['gid'] = gid;
    _data['title'] = title;
    _data['description'] = description;
    _data['tags'] = tags;
    _data['link'] = link;
    _data['link_title'] = linkTitle;
    _data['photo'] = photo;
    _data['type'] = type;
    _data['categories'] = categories.toJson();
    _data['update_at'] = updateAt;
    _data['total_clicks'] = totalClicks;
    _data['order_rank'] = orderRank;
    _data['status'] = status;
    _data['show_lang'] = showLang;
    return _data;
  }
}

class GameCategory {
  GameCategory({this.name, this.slug});

  late final String? name;
  late final String? slug;

  GameCategory.fromJson(Map<String, dynamic> json) {
    // 游戏页分类由后端归一化为 name/slug；旧接口可能仍给 title/id。
    // 前端实体保留这两个字段，方便分类筛选、热门游戏卡片和本地解析回归复用同一形状。
    final nameValue = json['name'] ?? json['title'];
    final slugValue = json['slug'] ?? json['id'];
    final normalizedName = nameValue == null ? null : "$nameValue".trim();
    final normalizedSlug = slugValue == null ? null : "$slugValue".trim();
    name = (normalizedName == null || normalizedName.isEmpty)
        ? null
        : normalizedName;
    slug = (normalizedSlug == null || normalizedSlug.isEmpty)
        ? null
        : normalizedSlug;
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['name'] = name;
    _data['slug'] = slug;
    return _data;
  }
}

class SearchHistory {
  SearchHistory({required this.searchQuery, required this.lastSearchTime});

  late final String searchQuery;
  late final int lastSearchTime;

  SearchHistory.fromJson(Map<String, dynamic> json) {
    // 搜索历史会参与本地分片存储和旧备份导入，实体层兜底可避免历史页崩溃。
    searchQuery = "${json['search_query'] ?? ''}";
    lastSearchTime = _toInt(json['last_search_time']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['search_query'] = searchQuery;
    _data['last_search_time'] = lastSearchTime;
    return _data;
  }
}

class DownloadCreate {
  DownloadCreate({required this.album, required this.chapters});

  late final DownloadCreateAlbum album;
  late final List<DownloadCreateChapter> chapters;
  late final Map<int, DownloadCreateChapter> _chapterByIdMap =
      _indexChaptersById(chapters);
  late final List<Series> _readerSeries = List.unmodifiable(
    chapters.map((e) => Series(id: e.id, name: e.name, sort: e.sort)),
  );

  bool get hasChapters => chapters.isNotEmpty;

  /// Reader entry point when a valid chapter exists.  A missing chapter must
  /// stay missing; the album id is not a chapter id and must never be used as
  /// a fallback request target.
  int? get firstChapterId => hasChapters ? chapters.first.id : null;

  /// Legacy compatibility getter. New UI code must use [firstChapterId] and
  /// guard [hasChapters]; returning zero keeps old serialized consumers from
  /// accidentally turning an album id into a chapter request.
  int get initialChapterId => firstChapterId ?? 0;

  /// 历史阅读记录恢复前需要确认章节仍属于当前下载任务。
  bool containsChapterId(int chapterId) =>
      _chapterByIdMap.containsKey(chapterId);

  /// 统一章节查找逻辑，避免详情页和阅读器加载时分别手写遍历并遗漏空列表边界。
  DownloadCreateChapter? chapterById(int chapterId) =>
      _chapterByIdMap[chapterId];

  /// 阅读器只需要轻量章节索引；缓存后可被详情页入口和章节加载回调重复复用。
  /// 返回不可变列表，防止页面层误改实体缓存后影响章节跳转和本地加载回调。
  /// 保持下载创建时的章节顺序，避免重复 ID 的兼容策略影响阅读器左右翻页顺序。
  List<Series> get readerSeries => _readerSeries;

  DownloadCreate.fromJson(Map<String, dynamic> json) {
    album = DownloadCreateAlbum.fromJson(_toStringDynamicMap(json['album']));
    chapters = _toIterable(json['chapters'])
        .whereType<Map>()
        .map((e) => DownloadCreateChapter.fromJson(_toStringDynamicMap(e)))
        .toList();
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['album'] = album.toJson();
    _data['chapters'] = chapters.map((e) => e.toJson()).toList();
    return _data;
  }
}

class DownloadCreateAlbum {
  DownloadCreateAlbum({
    required this.id,
    required this.name,
    required this.author,
    required this.tags,
    required this.works,
    required this.description,
  });

  late final int id;
  late final String name;
  late final List<String> author;
  late final List<String> tags;
  late final List<String> works;
  late final String description;

  DownloadCreateAlbum.fromJson(Map<String, dynamic> json) {
    id = _toInt(json['id']);
    name = "${json['name'] ?? ''}";
    author = _downloadMetadataList(json['author']);
    tags = _downloadMetadataList(json['tags']);
    works = _downloadMetadataList(json['works']);
    description = "${json['description'] ?? ''}";
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['name'] = name;
    _data['author'] = author;
    _data['tags'] = tags;
    _data['works'] = works;
    _data['description'] = description;
    return _data;
  }
}

class DownloadCreateChapter {
  DownloadCreateChapter({
    required this.id,
    required this.name,
    required this.sort,
  });

  late final int id;
  late final String name;
  late final String sort;

  DownloadCreateChapter.fromJson(Map<String, dynamic> json) {
    id = _toInt(json['id']);
    name = "${json['name'] ?? ''}";
    sort = "${json['sort'] ?? ''}";
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['name'] = name;
    _data['sort'] = sort;
    return _data;
  }
}

class DownloadAlbum {
  DownloadAlbum({
    required this.id,
    required this.name,
    required this.author,
    required this.tags,
    required this.works,
    required this.description,
    required this.dlSquareCoverStatus,
    required this.dl_3x4CoverStatus,
    required this.dlStatus,
    required this.imageCount,
    required this.dledImageCount,
  });

  late final int id;
  late final String name;
  late final String author;
  late final String tags;
  late final String works;
  late final String description;
  late final int dlSquareCoverStatus;
  late final int dl_3x4CoverStatus;
  late final int dlStatus;
  late final int imageCount;
  late final int dledImageCount;
  late final List<String> _authorList =
      List.unmodifiable(_downloadMetadataList(author));
  late final List<String> _tagList =
      List.unmodifiable(_downloadMetadataList(tags));
  late final List<String> _workList =
      List.unmodifiable(_downloadMetadataList(works));
  late final String _authorLabel = _authorList.join(", ");

  /// 下载任务状态由后端持久化并驱动列表/详情页刷新策略，前端只做只读解释。
  bool get isQueuedOrDownloading => dlStatus == 0;
  bool get isDownloaded => dlStatus == 1;
  bool get isFailed => dlStatus == 2;
  bool get isDeleting => dlStatus == 3;
  bool get isPaused => dlStatus == 4;
  bool get shouldAutoRefreshStatus => isQueuedOrDownloading || isDeleting;

  /// 作者/标签/作品在历史库中可能是纯文本，新后端则可能返回 JSON 字符串或数组。
  /// 列表页会频繁读取这些字段，实体内缓存一次并返回不可变视图，避免重复 JSON 解析和外部误改。
  List<String> get authorList => _authorList;
  List<String> get tagList => _tagList;
  List<String> get workList => _workList;
  String get authorLabel => _authorLabel;

  double? get downloadProgress {
    if (imageCount <= 0) {
      return null;
    }
    final value = dledImageCount / imageCount;
    if (value < 0) {
      return 0;
    }
    if (value > 1) {
      return 1;
    }
    return value;
  }

  DownloadAlbum.fromJson(Map<String, dynamic> json) {
    id = _toInt(json['id']);
    name = "${json['name'] ?? ''}";
    author = _downloadMetadataWireValue(json['author']);
    tags = _downloadMetadataWireValue(json['tags']);
    works = _downloadMetadataWireValue(json['works']);
    description = "${json['description'] ?? ''}";
    dlSquareCoverStatus = _toInt(json['dl_square_cover_status']);
    dl_3x4CoverStatus = _toInt(json['dl_3x4_cover_status']);
    dlStatus = _toInt(json['dl_status']);
    imageCount = _toInt(json['image_count']);
    dledImageCount = _toInt(json['dled_image_count']);
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['id'] = id;
    _data['name'] = name;
    _data['author'] = author;
    _data['tags'] = tags;
    _data['works'] = works;
    _data['description'] = description;
    _data['dl_square_cover_status'] = dlSquareCoverStatus;
    _data['dl_3x4_cover_status'] = dl_3x4CoverStatus;
    _data['dl_status'] = dlStatus;
    _data['image_count'] = imageCount;
    _data['dled_image_count'] = dledImageCount;
    return _data;
  }
}

String _downloadMetadataWireValue(dynamic value) {
  if (value == null) {
    return "";
  }
  if (value is String) {
    return value;
  }
  if (value is Iterable) {
    return jsonEncode(_downloadMetadataList(value));
  }
  return "$value";
}

/// 下载元数据跨过 Rust 桥接、旧 JSON 备份和前端导入流程，可能是数组、JSON 字符串或纯文本。
/// 这里统一过滤空项，保证卡片展示和导出逻辑拿到稳定的字符串列表。
List<String> _downloadMetadataList(dynamic value, {int depth = 0}) {
  if (value == null) {
    return [];
  }
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return [];
    }
    if (_looksLikeJsonValue(trimmed) && depth < 2) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded == null) {
          return [];
        }
        if (decoded is Iterable) {
          return _downloadMetadataList(decoded, depth: depth + 1);
        }
        if (decoded is String || decoded is num || decoded is bool) {
          return _downloadMetadataList(decoded, depth: depth + 1);
        }
      } catch (_) {
        // 兼容旧下载库：历史版本可能直接存储纯文本作者/标签，而不是 JSON 数组。
      }
    }
    return [trimmed];
  }
  if (value is Iterable) {
    return value
        .map((item) => "${item ?? ""}".trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }
  final item = "$value".trim();
  return item.isEmpty ? [] : [item];
}

class DlImage {
  DlImage({
    required this.albumId,
    required this.chapterId,
    required this.imageIndex,
    required this.name,
    required this.key,
    required this.dlStatus,
    required this.width,
    required this.height,
    this.localPath,
    this.localAvailable = false,
    this.localState,
  });

  late final int albumId;
  late final int chapterId;
  late final int imageIndex;
  late final String name;
  late final String key;
  late final int dlStatus;
  late final int width;
  late final int height;

  /// Optional backend-provided path; never inferred from metadata.
  late final String? localPath;
  late final bool localAvailable;
  late final String? localState;

  DlImage copyWithAvailability({
    String? localPath,
    bool? localAvailable,
    String? localState,
    bool replaceLocalPath = false,
    bool replaceLocalState = false,
  }) {
    return DlImage(
      albumId: albumId,
      chapterId: chapterId,
      imageIndex: imageIndex,
      name: name,
      key: key,
      dlStatus: dlStatus,
      width: width,
      height: height,
      localPath: replaceLocalPath ? localPath : (localPath ?? this.localPath),
      localAvailable: localAvailable ?? this.localAvailable,
      localState:
          replaceLocalState ? localState : (localState ?? this.localState),
    );
  }

  DlImage.fromJson(Map<String, dynamic> json) {
    // WebDAV/导入恢复可能把数字字段转成字符串；图片列表进入阅读器前先做宽松解析。
    albumId = _toInt(json['album_id']);
    chapterId = _toInt(json['chapter_id']);
    imageIndex = _toInt(json['image_index']);
    name = "${json['name'] ?? ''}";
    key = "${json['key'] ?? ''}";
    dlStatus = _toInt(json['dl_status']);
    width = _toInt(json['width']);
    height = _toInt(json['height']);
    localPath = json['local_path'] is String &&
            (json['local_path'] as String).trim().isNotEmpty
        ? (json['local_path'] as String).trim()
        : null;
    final rawLocalAvailable = json['local_available'];
    localAvailable = rawLocalAvailable == true ||
        (rawLocalAvailable is String &&
            rawLocalAvailable.trim().toLowerCase() == 'true');
    final state = json['local_state'];
    localState =
        state is String && state.trim().isNotEmpty ? state.trim() : null;
  }

  Map<String, dynamic> toJson() {
    final _data = <String, dynamic>{};
    _data['album_id'] = albumId;
    _data['chapter_id'] = chapterId;
    _data['image_index'] = imageIndex;
    _data['name'] = name;
    _data['key'] = key;
    _data['dl_status'] = dlStatus;
    _data['width'] = width;
    _data['height'] = height;
    // Keep the legacy wire shape compatible when no availability probe has
    // supplied extra metadata. Do not add `local_available: false` to every
    // old download record.
    if (localPath != null) {
      _data['local_path'] = localPath;
    }
    if (localAvailable || localPath != null || localState != null) {
      _data['local_available'] = localAvailable;
    }
    if (localState != null) {
      _data['local_state'] = localState;
    }
    return _data;
  }
}

ComicBasic albumToSimple(AlbumResponse album, {int? updateAt}) {
  final resolvedUpdateAt = updateAt ?? album.updateAt;
  return ComicBasic(
    id: album.id,
    description: album.description,
    name: album.name,
    author: album.author.join(" / "),
    image: album.images.isEmpty ? '' : album.images[0],
    updateAt: resolvedUpdateAt != null && resolvedUpdateAt > 0
        ? resolvedUpdateAt
        : null,
    addtime: album.addtime,
  );
}

class IsPro {
  late bool isPro;
  late int expire;

  IsPro.fromJson(Map<String, dynamic> json) {
    isPro = _toBool(json["is_pro"]);
    expire = _toInt(json["expire"]);
  }
}

class ProInfoAll {
  late ProInfoAf proInfoAf;
  late ProInfoPat proInfoPat;
  late bool loggedIn;
  late String username;
  late int uid;

  ProInfoAll.fromJson(Map<String, dynamic> json) {
    final af = json["pro_info_af"];
    final pat = json["pro_info_pat"];
    proInfoAf = ProInfoAf.fromJson(
      af is Map ? Map<String, dynamic>.from(af) : json,
    );
    proInfoPat = ProInfoPat.fromJson(
      pat is Map ? Map<String, dynamic>.from(pat) : const {},
    );
    loggedIn = _toBool(json["logged_in"]);
    username = '${json["username"] ?? ""}'.trim();
    uid = _toInt(json["uid"]);
  }
}

class ProInfoAf {
  late bool isPro;
  late int expire;
  late String expireText;

  ProInfoAf.fromJson(Map<String, dynamic> json) {
    isPro = _toBool(json["is_pro"]);
    expire = _toInt(json["expire"]);
    expireText = '${json["expire_text"] ?? ""}'.trim();
  }
}

class ProInfoPat {
  late bool isPro;
  late String patId;
  late String bindUid;
  late int requestDelete;
  late int reBind;
  late int errorType;
  late String errorMsg;
  late String accessKey;

  ProInfoPat.fromJson(Map<String, dynamic> json) {
    isPro = _toBool(json["is_pro"]);
    patId = json["pat_id"] ?? "";
    bindUid = json["bind_uid"] ?? "";
    requestDelete = _toInt(json["request_delete"]);
    reBind = _toInt(json["re_bind"]);
    errorType = _toInt(json["error_type"]);
    errorMsg = json["error_msg"] ?? "";
    accessKey = json["access_key"] ?? "";
  }
}

class JmPlusPlan {
  final String key;
  final String name;
  final int months;
  final int days;
  final double price;
  final double total;
  final double original;
  final bool popular;
  final List<String> features;

  const JmPlusPlan({
    required this.key,
    required this.name,
    required this.months,
    required this.days,
    required this.price,
    required this.total,
    required this.original,
    required this.popular,
    required this.features,
  });

  factory JmPlusPlan.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json["features"];
    return JmPlusPlan(
      key: '${json["key"] ?? ""}'.trim(),
      name: '${json["name"] ?? ""}'.trim(),
      months: _toInt(json["months"]),
      days: _toInt(json["days"]),
      price: _toDouble(json["price"]),
      total: _toDouble(json["total"] ?? json["price"]),
      original: _toDouble(json["original"] ?? json["total"]),
      popular: _toBool(json["popular"]),
      features: rawFeatures is Iterable
          ? rawFeatures
              .map((value) => '$value'.trim())
              .where((value) => value.isNotEmpty)
              .toList(growable: false)
          : const [],
    );
  }
}

class JmPlusPayMethod {
  final int pid;
  final String name;
  final String type;
  final double minPrice;
  final double maxPrice;

  const JmPlusPayMethod({
    required this.pid,
    required this.name,
    required this.type,
    required this.minPrice,
    required this.maxPrice,
  });

  factory JmPlusPayMethod.fromJson(Map<String, dynamic> json) {
    return JmPlusPayMethod(
      pid: _toInt(json["pid"]),
      name: '${json["name"] ?? ""}'.trim(),
      type: '${json["type"] ?? ""}'.trim(),
      minPrice: _toDouble(json["min_price"]),
      maxPrice: _toDouble(json["max_price"]),
    );
  }

  bool supports(double amount) {
    if (minPrice > 0 && amount < minPrice) return false;
    if (maxPrice > 0 && amount > maxPrice) return false;
    return true;
  }
}

class JmPlusOrder {
  final int oid;
  final String name;
  final String methodName;
  final String amount;
  final String createdAt;
  final String statusText;

  const JmPlusOrder({
    required this.oid,
    required this.name,
    required this.methodName,
    required this.amount,
    required this.createdAt,
    required this.statusText,
  });

  factory JmPlusOrder.fromJson(Map<String, dynamic> json) {
    return JmPlusOrder(
      oid: _toInt(json["oid"]),
      name: '${json["name"] ?? ""}'.trim(),
      methodName: '${json["pid_name"] ?? ""}'.trim(),
      amount: '${json["amount"] ?? ""}'.trim(),
      createdAt: '${json["ctime_fmt"] ?? ""}'.trim(),
      statusText: '${json["status_text"] ?? ""}'.trim(),
    );
  }
}

class JmPlusPaymentInfo {
  final List<JmPlusPlan> plans;
  final List<JmPlusPayMethod> payMethods;
  final List<JmPlusOrder> orders;
  final int uid;
  final String webHost;
  final String checkoutTemplate;

  const JmPlusPaymentInfo({
    required this.plans,
    required this.payMethods,
    required this.orders,
    required this.uid,
    required this.webHost,
    required this.checkoutTemplate,
  });

  factory JmPlusPaymentInfo.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(
      dynamic raw,
      T Function(Map<String, dynamic>) mapper,
    ) {
      if (raw is! Iterable) return const [];
      return raw
          .whereType<Map>()
          .map((value) => mapper(Map<String, dynamic>.from(value)))
          .toList(growable: false);
    }

    return JmPlusPaymentInfo(
      plans: parseList(json["plans"], JmPlusPlan.fromJson)
          .where((plan) => plan.key.isNotEmpty)
          .toList(growable: false),
      payMethods: parseList(json["pay_methods"], JmPlusPayMethod.fromJson)
          .where((method) => method.pid > 0)
          .toList(growable: false),
      orders: parseList(json["orders"], JmPlusOrder.fromJson),
      uid: _toInt(json["uid"]),
      webHost: '${json["web_host"] ?? ""}'.trim(),
      checkoutTemplate: '${json["checkout"] ?? ""}'.trim(),
    );
  }
}

class JmPlusCheckout {
  final String checkoutTemplate;
  final int uid;

  const JmPlusCheckout({
    required this.checkoutTemplate,
    required this.uid,
  });

  factory JmPlusCheckout.fromJson(Map<String, dynamic> json) {
    return JmPlusCheckout(
      checkoutTemplate: '${json["checkout"] ?? ""}'.trim(),
      uid: _toInt(json["uid"]),
    );
  }
}

String resolveJmPlusCheckoutUrl(
  String template, {
  required String key,
  required int pid,
  required int uid,
}) {
  if (template.trim().isEmpty || key.trim().isEmpty || pid <= 0 || uid <= 0) {
    throw const FormatException('Invalid JM Plus checkout parameters');
  }
  var resolved = template
      .trim()
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('{key}', Uri.encodeComponent(key.trim()))
      .replaceAll('{pid}', '$pid')
      .replaceAll('{uid}', '$uid');
  if (resolved.contains('{') || resolved.contains('}')) {
    throw const FormatException('Unresolved JM Plus checkout placeholder');
  }
  final uri = Uri.tryParse(resolved);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw const FormatException('Invalid JM Plus checkout URL');
  }
  return uri.toString();
}

class WeekData {
  late List<WeekCategory> categories;
  late List<WeekType> types;

  WeekData.fromJson(Map<String, dynamic> json) {
    categories = List.from(
      json['categories'],
    ).map((e) => WeekCategory.fromJson(e)).toList();
    types = List.from(json['type']).map((e) => WeekType.fromJson(e)).toList();
  }
}

class WeekCategory {
  late String id;
  late String time;
  late String title;

  WeekCategory.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    time = json['time'];
    title = json['title'];
  }
}

class WeekType {
  late String id;
  late String title;

  WeekType.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    title = json['title'];
  }
}
