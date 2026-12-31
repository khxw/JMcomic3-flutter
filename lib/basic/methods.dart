import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:jmcomic3/basic/log.dart';

import 'async_semaphore.dart';
import 'host_probe.dart';
import 'method_response_decoder.dart';
import 'entities.dart';
import 'page_image_batch.dart';
import 'tag_block.dart';

export 'page_image_batch.dart';

export 'entities.dart';

const methods = Methods._();

class LoginRecoveryRequiredException implements Exception {
  final String message;

  const LoginRecoveryRequiredException(this.message);

  @override
  String toString() => message;
}

class Methods {
  const Methods._();

  static const _channel = MethodChannel("methods");
  static HttpClient httpClient = HttpClient();
  static const Set<String> _downloadDebugMethods = {
    "all_downloads",
    "download_by_id",
    "create_download",
    "pause_download",
    "resume_download",
    "dl_image_by_chapter_id",
    "delete_download",
    "renew_all_downloads",
    "jm_3x4_cover",
    "jm_square_cover",
    "jm_page_image",
    "jm_photo_image",
    "image_size",
  };
  static const Set<String> _imageBridgeMethods = {
    "jm_3x4_cover",
    "jm_square_cover",
    "jm_page_image",
    "jm_page_image_batch",
    "jm_photo_image",
  };
  static const Set<String> _readerImageBridgeMethods = {
    "jm_page_image",
    "jm_page_image_batch",
  };
  static const Set<String> _readApiMethods = {
    "comics",
    "comic_search",
    "album",
    "album_published_at",
    "chapter",
    "bookshelf_update_batch",
    "forum",
    "favorites",
    "favorite",
    "games",
    "week",
    "week_filter",
    "daily",
    "daily_status",
    "is_pro",
    "pro_info_all",
    "reload_pro",
    "payment_info",
    "payment_checkout",
  };
  static const Set<String> _hostRotationMethods = {
    "pre_login",
    "login",
    "refresh_login",
  };
  static const Set<String> _nonRotatingApiHostMethods = {
    "save_api_host",
    "save_cdn_host",
  };
  static const int _maxApiHostRotations = 6;
  static const int _maxPersistentComicCaches = 16;
  static const int _maxPersistentAlbumCaches = 32;
  static const Duration _persistentCachePruneInterval = Duration(minutes: 10);
  static const Duration _categoriesCacheTtl = Duration(minutes: 10);
  static const Duration _comicsCacheTtl = Duration(minutes: 5);
  static const Duration _albumCacheTtl = Duration(minutes: 10);
  static const Duration _coverCacheTtl = Duration(minutes: 30);
  static const Duration _categoriesPersistentCacheTtl = Duration(hours: 12);
  static const Duration _comicsPersistentCacheTtl = Duration(minutes: 30);
  static const Duration _albumPersistentCacheTtl = Duration(minutes: 30);
  static const Duration _albumPublishedDateFailureTtl = Duration(minutes: 10);
  static const Duration _albumPublishedDateLookupTimeout = Duration(seconds: 6);
  static const String _defaultCategoriesCacheKey = "__default__";
  static const String _categoriesPersistentCacheKey =
      "startup_cache_categories_v2";
  static const String _comicsPersistentCacheKeyPrefix =
      "startup_cache_comics_v1_";
  static const String _albumPersistentCacheKeyPrefix =
      "startup_cache_album_v1_";
  static const String _albumPublishedDatePropertyPrefix =
      "album_published_date_v1_";
  static const String _locallyLikedCommentIdsProperty =
      "locally_liked_comment_ids_v1";
  static const int _downloadThreadFallback = 3;

  static final Map<String, _CacheEntry<String>> _categoriesCache = {};
  static final Map<String, _CacheEntry<String>> _comicsCache = {};
  static final Map<String, _CacheEntry<String>> _albumCache = {};
  static final Map<String, _CacheEntry<String>> _coverCache = {};
  static final Map<int, String> _albumPublishedDateCache = {};
  static final Map<int, Future<String>> _albumPublishedDateInflight = {};
  static final Map<int, int> _albumPublishedDateFailureAt = {};
  static final Map<String, Future<String>> _categoriesInflight = {};
  static final Map<String, Future<String>> _comicsInflight = {};
  static final Map<String, Future<String>> _albumInflight = {};
  static final Map<String, Future<String>> _coverInflight = {};
  static final AsyncSemaphore _readerImageSemaphore = AsyncSemaphore(4);
  static Set<int>? _locallyLikedCommentIdsCache;
  static Future<bool>? _loginRefreshInflight;
  static FutureOr<void> Function(String message)? loginRecoveryFailedHandler;
  static Future<bool> Function(int observedVersion)? apiHostRecoveryHandler;
  static Future<bool> Function(int observedVersion)? cdnHostRecoveryHandler;
  static int apiRouteVersion = 0;
  static int cdnRouteVersion = 0;
  static DateTime? _lastPersistentCachePruneAt;
  static Future<void>? _persistentCachePruneInflight;

  void _clearApiResponseCaches() {
    _categoriesCache.clear();
    _comicsCache.clear();
    _albumCache.clear();
    _albumPublishedDateCache.clear();
    _albumPublishedDateInflight.clear();
    _albumPublishedDateFailureAt.clear();
    _categoriesInflight.clear();
    _comicsInflight.clear();
    _albumInflight.clear();
  }

  void _clearImageResponseCaches() {
    _coverCache.clear();
    _coverInflight.clear();
  }

  void _clearResponseCaches() {
    _clearApiResponseCaches();
    _clearImageResponseCaches();
  }

  void _evictAlbumCache(int comicId) {
    _albumCache.removeWhere((key, _) => key.startsWith("$comicId|"));
    _albumInflight.removeWhere((key, _) => key.startsWith("$comicId|"));
    unawaited(_removePersistentCache(
      _albumPersistentPropertyKey("$comicId|false"),
    ));
    unawaited(_removePersistentCache(
      _albumPersistentPropertyKey("$comicId|true"),
    ));
  }

  Future<String> _loadCachedString({
    required String cacheKey,
    required Duration ttl,
    required Map<String, _CacheEntry<String>> cache,
    required Map<String, Future<String>> inflight,
    required Future<String> Function() loader,
    bool allowStaleOnError = false,
    bool forceRefresh = false,
    String? debugName,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final current = cache[cacheKey];
    if (!forceRefresh &&
        current != null &&
        (nowMs - current.createdAtMs) <= ttl.inMilliseconds) {
      if (debugName != null) {
        debugPrient("[api-cache-hit] method=$debugName key=$cacheKey");
      }
      return current.value;
    }

    final running = inflight[cacheKey];
    if (running != null) {
      if (debugName != null) {
        debugPrient("[api-cache-wait] method=$debugName key=$cacheKey");
      }
      return running;
    }

    final future = loader();
    inflight[cacheKey] = future;
    try {
      final value = await future;
      cache[cacheKey] =
          _CacheEntry(value, DateTime.now().millisecondsSinceEpoch);
      if (debugName != null) {
        debugPrient("[api-cache-store] method=$debugName key=$cacheKey");
      }
      return value;
    } catch (e) {
      if (allowStaleOnError && current != null) {
        // 类别/封面等展示型接口在网络抖动时允许回退陈旧缓存，避免页面直接报错闪退。
        // 回退成功后刷新缓存时间戳，避免离线期间每次进入页面都立即重试并重复报错。
        cache[cacheKey] =
            _CacheEntry(current.value, DateTime.now().millisecondsSinceEpoch);
        if (debugName != null) {
          debugPrient(
            "[api-cache-stale-fallback] method=$debugName key=$cacheKey errorType=${e.runtimeType}",
          );
        }
        return current.value;
      }
      rethrow;
    } finally {
      inflight.remove(cacheKey);
      if (cache.length > 600) {
        final removeCount = cache.length - 500;
        final keys = cache.keys.take(removeCount).toList();
        for (final key in keys) {
          cache.remove(key);
        }
      }
    }
  }

  String _comicsPersistentPropertyKey(String cacheKey) {
    final encoded = base64Url.encode(utf8.encode(cacheKey)).replaceAll('=', '');
    return "$_comicsPersistentCacheKeyPrefix$encoded";
  }

  String _albumPersistentPropertyKey(String cacheKey) {
    final encoded = base64Url.encode(utf8.encode(cacheKey)).replaceAll('=', '');
    return "$_albumPersistentCacheKeyPrefix$encoded";
  }

  Future<String?> _loadPersistentCache(
    String propertyKey,
    Duration ttl,
  ) async {
    try {
      final raw = await loadProperty(propertyKey);
      if (raw.trim().isEmpty) return null;
      final payload = jsonDecode(raw);
      if (payload is! Map) return null;
      final savedAt = payload["saved_at"];
      final value = payload["value"];
      if (savedAt is! num || value is! String || value.isEmpty) return null;
      final age = DateTime.now().millisecondsSinceEpoch - savedAt.toInt();
      if (age < 0 || age > ttl.inMilliseconds) return null;
      return value;
    } catch (error) {
      debugPrient("startup cache read failed: ${error.runtimeType}");
      return null;
    }
  }

  Future<void> _savePersistentCache(
    String propertyKey,
    String value,
  ) async {
    try {
      await saveProperty(
        propertyKey,
        jsonEncode({
          "saved_at": DateTime.now().millisecondsSinceEpoch,
          "value": value,
        }),
      );
      unawaited(prunePersistentResponseCaches());
    } catch (error) {
      debugPrient("startup cache write failed: ${error.runtimeType}");
    }
  }

  Future<void> prunePersistentResponseCaches({bool force = false}) {
    final now = DateTime.now();
    final lastRun = _lastPersistentCachePruneAt;
    if (!force &&
        lastRun != null &&
        now.difference(lastRun) < _persistentCachePruneInterval) {
      return Future<void>.value();
    }
    final running = _persistentCachePruneInflight;
    if (running != null) return running;
    final future = _prunePersistentResponseCaches();
    _persistentCachePruneInflight = future;
    return future.whenComplete(() {
      if (identical(_persistentCachePruneInflight, future)) {
        _persistentCachePruneInflight = null;
      }
    });
  }

  Future<void> _prunePersistentResponseCaches() async {
    try {
      final removals = <String>{};
      final policies = <(String, Duration, int)>[
        (
          _categoriesPersistentCacheKey,
          _categoriesPersistentCacheTtl,
          1,
        ),
        (
          _comicsPersistentCacheKeyPrefix,
          _comicsPersistentCacheTtl,
          _maxPersistentComicCaches,
        ),
        (
          _albumPersistentCacheKeyPrefix,
          _albumPersistentCacheTtl,
          _maxPersistentAlbumCaches,
        ),
      ];
      for (final policy in policies) {
        final values = await _propertyValuesWithPrefix(policy.$1);
        final entries = <({String key, int savedAt})>[];
        for (final entry in values.entries) {
          final savedAt = _persistentCacheSavedAt(entry.value);
          if (savedAt == null) {
            removals.add(entry.key);
            continue;
          }
          entries.add((key: entry.key, savedAt: savedAt));
        }
        entries.sort((left, right) => right.savedAt.compareTo(left.savedAt));
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        for (var index = 0; index < entries.length; index++) {
          final entry = entries[index];
          final age = nowMs - entry.savedAt;
          if (index >= policy.$3 || age < 0 || age > policy.$2.inMilliseconds) {
            removals.add(entry.key);
          }
        }
      }
      if (removals.isNotEmpty) {
        await _removePropertyKeys(removals);
      }
    } catch (error) {
      debugPrient("startup cache prune skipped: ${error.runtimeType}");
    } finally {
      _lastPersistentCachePruneAt = DateTime.now();
    }
  }

  Future<void> clearPersistentResponseCaches() async {
    try {
      final values = await Future.wait<Map<String, String>>([
        _propertyValuesWithPrefix(_categoriesPersistentCacheKey),
        _propertyValuesWithPrefix(_comicsPersistentCacheKeyPrefix),
        _propertyValuesWithPrefix(_albumPersistentCacheKeyPrefix),
      ]);
      final keys = values.expand((value) => value.keys);
      await _removePropertyKeys(keys);
    } catch (error) {
      debugPrient("startup cache clear skipped: ${error.runtimeType}");
    } finally {
      _lastPersistentCachePruneAt = DateTime.now();
    }
  }

  int? _persistentCacheSavedAt(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final savedAt = decoded["saved_at"];
      return savedAt is num ? savedAt.toInt() : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, String>> _propertyValuesWithPrefix(String prefix) async {
    return _decodeStringMapResponse(
      await _invoke("property_values_with_prefix", {"prefix": prefix}),
      "property_values_with_prefix",
    );
  }

  Future<void> _removePropertyKeys(Iterable<String> keys) async {
    final values = keys.toSet().toList(growable: false);
    if (values.isEmpty) return;
    await _invoke("remove_properties", {"keys": values});
  }

  Future<void> _removePersistentCache(String propertyKey) async {
    try {
      await saveProperty(propertyKey, "");
    } catch (_) {
      // A failed cleanup must not block a favorite or album refresh.
    }
  }

  bool _isLikelyProGateError(String method, String errorMessage) {
    final lower = errorMessage.toLowerCase();
    if (method == "get_pro_server_name" || method == "set_pro_server_name") {
      return false;
    }
    if (lower.contains("no flat")) {
      return false;
    }
    return errorMessage.contains("发电") ||
        lower.contains("please activate pro") ||
        lower.contains("pro is required") ||
        lower.contains("need pro") ||
        lower.contains("vip");
  }

  Future<String> _invokeRaw(String method, dynamic params) async {
    late String resp;
    // if (Platform.isLinux) {
    //   var req = await httpClient.post("127.0.0.1", 52764, "invoke");
    //   req.add(utf8.encode(jsonEncode({
    //     "method": method,
    //     "params": params is String ? params : jsonEncode(params),
    //   })));
    //   var rsp = await req.close();
    //   resp = await rsp.transform(utf8.decoder).join();
    // } else
    {
      resp = await _channel.invokeMethod(
          "invoke",
          jsonEncode({
            "method": method,
            "params": params is String ? params : jsonEncode(params),
          }));
    }
    return resp;
  }

  Future<String> _invoke(String method, dynamic params) async {
    if (_readerImageBridgeMethods.contains(method)) {
      return _readerImageSemaphore.run(() => _invokeNow(method, params));
    }
    return _invokeNow(method, params);
  }

  Future<String> _invokeNow(String method, dynamic params) async {
    final shouldDebug = _downloadDebugMethods.contains(method);
    if (shouldDebug) {
      debugPrient(
        "[download-api:req] method=$method params=${_briefSafe(params)}",
      );
    }
    var response = _decodeInvokeResponse(await _invokeRaw(method, params));
    var loginRetried = false;
    var hostRotations = 0;
    var cdnRotations = 0;
    var observedApiRouteVersion = apiRouteVersion;
    var observedCdnRouteVersion = cdnRouteVersion;
    while (response.errorMessage.isNotEmpty) {
      if (!loginRetried &&
          method != "login" &&
          method != "refresh_login" &&
          _isAuthenticationError(response.errorMessage) &&
          await _refreshLoginSession()) {
        loginRetried = true;
        response = _decodeInvokeResponse(await _invokeRaw(method, params));
        continue;
      }
      if (hostRotations < _maxApiHostRotations &&
          _shouldRotateApiHost(method, response.errorMessage) &&
          await _rotateApiHost(observedApiRouteVersion)) {
        hostRotations++;
        observedApiRouteVersion = apiRouteVersion;
        response = _decodeInvokeResponse(await _invokeRaw(method, params));
        continue;
      }
      if (cdnRotations < 3 &&
          _imageBridgeMethods.contains(method) &&
          !_isAuthenticationError(response.errorMessage) &&
          _isImageRequestError(response.errorMessage) &&
          await _rotateCdnHost(observedCdnRouteVersion)) {
        cdnRotations++;
        observedCdnRouteVersion = cdnRouteVersion;
        response = _decodeInvokeResponse(await _invokeRaw(method, params));
        continue;
      }
      break;
    }

    if (response.errorMessage.isNotEmpty) {
      final authenticationError = _isAuthenticationError(response.errorMessage);
      AppLog.add(
        '[api] $method failed: ${response.errorMessage}',
        level: AppLogLevel.error,
      );
      if (authenticationError &&
          method != "login" &&
          method != "refresh_login") {
        await _notifyLoginRecoveryFailed(response.errorMessage);
      }
      if (shouldDebug) {
        debugPrient(
          "[download-api:err] method=$method errorClass=${_errorClass(response.errorMessage)}",
        );
      }
      if (_isLikelyProGateError(method, response.errorMessage)) {
        debugPrient(
          "backend-pro-gate method=$method errorClass=${_errorClass(response.errorMessage)}",
        );
      }
      final userMessage = _userFacingApiError(method, response.errorMessage);
      if (authenticationError &&
          method != "login" &&
          method != "refresh_login") {
        throw LoginRecoveryRequiredException(userMessage);
      }
      throw StateError(userMessage);
    }
    if (shouldDebug) {
      debugPrient(
        "[download-api:rsp] method=$method data=${_briefSafe(response.responseData)}",
      );
    }
    // response_data is the second JSON boundary. A BOM here would otherwise
    // break scalar parsers (and list/object decoders) downstream.
    return _stripJsonBom(response.responseData);
  }

  _Response _decodeInvokeResponse(String response) {
    return _Response.fromJson(jsonDecode(_stripJsonBom(response)));
  }

  bool _isAuthenticationError(String message) {
    final lower = message.toLowerCase();
    return lower.contains("401") ||
        lower.contains("unauthorized") ||
        lower.contains("not logged in") ||
        lower.contains("login required") ||
        lower.contains("please log in") ||
        lower.contains("please sign in") ||
        lower.contains("login expired") ||
        lower.contains("session expired") ||
        lower.contains("authentication required") ||
        lower.contains("token expired") ||
        message.contains("请先登录") ||
        message.contains("请登录") ||
        message.contains("請先登錄") ||
        message.contains("登录已过期") ||
        message.contains("登錄已過期") ||
        message.contains("登录状态失效") ||
        message.contains("会话已过期") ||
        message.contains("尚未登录") ||
        message.contains("未登录") ||
        message.contains("未授權") ||
        message.contains("未授权");
  }

  bool _isInvalidApiResponse(String message) {
    final lower = message.toLowerCase();
    return lower.contains("json error") ||
        lower.contains("expected value at line") ||
        lower.contains("invalid api response") ||
        lower.contains("<html") ||
        lower.contains("<!doctype html") ||
        lower.contains("</html>");
  }

  bool _shouldRotateApiHost(String method, String message) {
    if (_nonRotatingApiHostMethods.contains(method)) return false;
    if (_isInvalidApiResponse(message)) return true;
    final lower = message.toLowerCase();
    final routeFailure = lower.contains("http 404") ||
        lower.contains("http 405") ||
        lower.contains("http 5") ||
        lower.contains("network") ||
        lower.contains("timeout") ||
        lower.contains("error sending request");
    return routeFailure &&
        (_readApiMethods.contains(method) ||
            _hostRotationMethods.contains(method));
  }

  String _userFacingApiError(String method, String message) {
    if (_isInvalidApiResponse(message) ||
        message.toLowerCase().contains("http 404") ||
        message.toLowerCase().contains("http 405")) {
      return method == "login"
          ? "登录接口线路不可用，请切换 API 分流后重试。"
          : "API 接口线路不可用，请切换 API 分流后重试。";
    }
    final compact = message
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (compact.length <= 240) return compact;
    return '${compact.substring(0, 240)}…';
  }

  bool _isImageRequestError(String message) {
    final lower = message.toLowerCase();
    return lower.contains("http 4") ||
        lower.contains("http 5") ||
        lower.contains("network") ||
        lower.contains("timeout") ||
        lower.contains("error sending request");
  }

  Future<bool> _rotateApiHost(int observedVersion) async {
    final handler = apiHostRecoveryHandler;
    if (handler == null) return false;
    try {
      return await handler(observedVersion);
    } catch (error) {
      debugPrient("API host rotation failed: ${error.runtimeType}");
      return false;
    }
  }

  Future<bool> _rotateCdnHost(int observedVersion) async {
    final handler = cdnHostRecoveryHandler;
    if (handler == null) return false;
    try {
      return await handler(observedVersion);
    } catch (error) {
      debugPrient("CDN host rotation failed: ${error.runtimeType}");
      return false;
    }
  }

  Future<bool> _refreshLoginSession() async {
    final running = _loginRefreshInflight;
    if (running != null) return running;
    final future = _performLoginRefresh();
    _loginRefreshInflight = future;
    try {
      return await future;
    } finally {
      if (identical(_loginRefreshInflight, future)) {
        _loginRefreshInflight = null;
      }
    }
  }

  Future<bool> _performLoginRefresh() async {
    try {
      final response =
          _decodeInvokeResponse(await _invokeRaw("refresh_login", ""));
      if (response.errorMessage.isNotEmpty) {
        debugError(
          'automatic login refresh failed: ${response.errorMessage}',
        );
        return false;
      }
      final decoded = jsonDecode(_stripJsonBom(response.responseData));
      if (decoded is Map && decoded["refreshed"] == true) {
        debugPrient('automatic login refresh succeeded');
        return true;
      }
      final message = decoded is Map ? '${decoded["message"] ?? ""}' : '';
      debugError(
        message.isEmpty
            ? 'automatic login refresh unavailable'
            : 'automatic login refresh unavailable: $message',
      );
      return false;
    } catch (error) {
      debugError("automatic login refresh failed: ${error.runtimeType}");
      return false;
    }
  }

  Future<void> _notifyLoginRecoveryFailed(String message) async {
    final handler = loginRecoveryFailedHandler;
    if (handler == null) return;
    try {
      await handler(message);
    } catch (error) {
      debugWarning(
        'login recovery state update failed: ${error.runtimeType}',
      );
    }
  }

  String _brief(dynamic value) {
    final raw = value == null ? "null" : value.toString();
    if (raw.length <= 320) {
      return raw;
    }
    return "${raw.substring(0, 320)}...";
  }

  static String _stripJsonBom(String input) {
    // Keep BOM handling at the bridge boundary. Payload values are unchanged.
    if (input.isNotEmpty && input.codeUnitAt(0) == 0xFEFF) {
      return input.substring(1);
    }
    return input;
  }

  String _briefSafe(dynamic value) {
    dynamic sanitize(dynamic v, [String? key]) {
      if (key != null &&
          RegExp(r'(url|cookie|token|path|image_size)', caseSensitive: false)
              .hasMatch(key)) {
        return '<redacted>';
      }
      if (v is Map) {
        return v.map((k, val) => MapEntry(k, sanitize(val, '$k')));
      }
      if (v is Iterable) return v.map((item) => sanitize(item)).toList();
      if (v is String &&
          (v.contains('://') || v.contains('\\') || v.contains('/'))) {
        return '<redacted-string>';
      }
      return v;
    }

    return _brief(sanitize(value));
  }

  String _errorClass(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('vip') ||
        lower.contains('pro') ||
        message.contains('发电')) {
      return 'pro-gate';
    }
    if (lower.contains('network') || lower.contains('timeout')) {
      return 'network';
    }
    return 'backend-error';
  }

  /// 后端整数响应历史上偶发过空串/非数字脏值；这里集中兜底，
  /// 避免调用点散落 `int.parse` 导致页面因单个字段异常直接抛错。
  int _parseBackendInt(
    String raw,
    String method, {
    required int fallback,
  }) {
    final trimmed = raw.trim();
    final parsed = int.tryParse(trimmed);
    if (parsed != null) {
      return parsed;
    }
    // 兼容历史桥接中偶发的双层 JSON 字符串（如 "\"3\""）或数值类型响应。
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is int) {
        return decoded;
      }
      if (decoded is String) {
        final decodedTrimmed = decoded.trim();
        final nestedParsed = int.tryParse(decodedTrimmed);
        if (nestedParsed != null) {
          return nestedParsed;
        }
        final nestedNum = num.tryParse(decodedTrimmed);
        if (nestedNum != null &&
            nestedNum.isFinite &&
            nestedNum == nestedNum.truncateToDouble()) {
          return nestedNum.toInt();
        }
      }
      if (decoded is num &&
          decoded.isFinite &&
          decoded == decoded.truncateToDouble()) {
        return decoded.toInt();
      }
    } on FormatException {
      // 非 JSON 形态继续走统一回退分支。
    }
    debugPrient(
      "[method-parse-int-fallback] method=$method raw=${_brief(raw)} fallback=$fallback",
    );
    return fallback;
  }

  /// 平台通道返回类型在不同设备/插件版本上可能是 List、单值、JSON 字符串或 null。
  /// 这里统一归一化为“去空白 + 去重”的字符串列表，避免设置页因返回形态差异崩溃。
  List<String> _normalizePlatformStringList(
    dynamic raw,
    String method, {
    bool dedupe = true,
  }) {
    final result = decodeStringListValue(raw, method, dedupe: dedupe);
    if (result.isEmpty && raw != null) {
      debugPrient(
        "[method-platform-list-empty] method=$method raw=${_brief(raw)}",
      );
    }
    return result;
  }

  Map<String, dynamic> _decodeMapResponse(
    String rsp,
    String method, {
    bool nullAsEmpty = false,
  }) {
    return decodeMapResponse(rsp, method, nullAsEmpty: nullAsEmpty);
  }

  T _decodeEntityResponse<T>(
    String rsp,
    String method,
    T Function(Map<String, dynamic>) mapper, {
    bool immutableItem = false,
    bool nullAsEmpty = false,
  }) {
    return decodeEntityResponse(
      rsp,
      method,
      mapper,
      immutableItem: immutableItem,
      nullAsEmpty: nullAsEmpty,
    );
  }

  List<T> _decodeEntityListResponse<T>(
    String rsp,
    String method,
    T Function(Map<String, dynamic>) mapper, {
    bool immutableItems = false,
  }) {
    return decodeEntityListResponse(
      rsp,
      method,
      mapper,
      immutableItems: immutableItems,
    );
  }

  T? _decodeNullableEntityResponse<T>(
    String rsp,
    String method,
    T Function(Map<String, dynamic>) mapper, {
    bool immutableItem = false,
  }) {
    return decodeNullableEntityResponse(
      rsp,
      method,
      mapper,
      immutableItem: immutableItem,
    );
  }

  List<String> _decodeStringListResponse(
    String rsp,
    String method, {
    bool dedupe = false,
  }) {
    return decodeStringListResponse(rsp, method, dedupe: dedupe);
  }

  Map<String, String> _decodeStringMapResponse(String rsp, String method) {
    return decodeStringMapResponse(rsp, method);
  }

  Future init() {
    return _invoke("init_dart", "");
  }

  Future<Map<String, String>> configLinks() async {
    return _decodeStringMapResponse(
      await _invoke("config_links", ""),
      "config_links",
    );
  }

  Future<Map<String, dynamic>> appConfig() async {
    return _decodeMapResponse(
      await _invoke("app_config", ""),
      "app_config",
      nullAsEmpty: true,
    );
  }

  Future<String> loadProperty(String propertyKey) {
    return _invoke("load_property", propertyKey);
  }

  Future<ComicsResponse> comics(
    String slug,
    SortBy sortBy,
    int page, {
    bool forceRefresh = false,
    bool recoverEmptyFirstPage = false,
  }) async {
    final normalizedSlug = slug.trim();
    final cacheKey = "$normalizedSlug|${sortBy.value}|$page";
    final persistentKey =
        page == 1 ? _comicsPersistentPropertyKey(cacheKey) : null;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final current = _comicsCache[cacheKey];
    if (!forceRefresh &&
        current != null &&
        (nowMs - current.createdAtMs) <= _comicsCacheTtl.inMilliseconds) {
      final decoded = _decodeEntityResponse(
        current.value,
        "comics",
        ComicsResponse.fromJson,
      );
      if (!recoverEmptyFirstPage || page != 1 || decoded.content.isNotEmpty) {
        return decoded;
      }
      _comicsCache.remove(cacheKey);
    }
    if (!forceRefresh && persistentKey != null) {
      final persisted = await _loadPersistentCache(
        persistentKey,
        _comicsPersistentCacheTtl,
      );
      if (persisted != null) {
        try {
          final decoded = _decodeEntityResponse(
            persisted,
            "comics",
            ComicsResponse.fromJson,
          );
          if (recoverEmptyFirstPage && page == 1 && decoded.content.isEmpty) {
            await _removePersistentCache(persistentKey);
          } else {
            _comicsCache[cacheKey] = _CacheEntry(persisted, nowMs);
            debugPrient("[api-cache-disk-hit] method=comics key=$cacheKey");
            return decoded;
          }
        } catch (_) {
          // Ignore an incompatible cache and fetch a fresh response.
        }
      }
    }
    Future<ComicsResponse> load({required bool refresh}) async {
      final rsp = await _loadCachedString(
        cacheKey: cacheKey,
        ttl: _comicsCacheTtl,
        cache: _comicsCache,
        inflight: _comicsInflight,
        loader: () async {
          final value = await _invoke("comics", {
            "categories_slug": normalizedSlug,
            "sort_by": sortBy.value,
            "page": page,
          });
          if (persistentKey != null) {
            await _savePersistentCache(persistentKey, value);
          }
          return value;
        },
        allowStaleOnError: true,
        forceRefresh: refresh,
        debugName: "comics",
      );
      return _decodeEntityResponse(rsp, "comics", ComicsResponse.fromJson);
    }

    var decoded = await load(refresh: forceRefresh);
    if (!recoverEmptyFirstPage || page != 1 || decoded.content.isNotEmpty) {
      return decoded;
    }

    _comicsCache.remove(cacheKey);
    if (persistentKey != null) {
      await _removePersistentCache(persistentKey);
    }
    AppLog.add(
      '[api] comics returned an empty first page for "$normalizedSlug"; '
      'retrying with another API route',
      level: AppLogLevel.warning,
    );
    final observedApiRouteVersion = apiRouteVersion;
    if (!await _rotateApiHost(observedApiRouteVersion)) {
      return decoded;
    }
    decoded = await load(refresh: true);
    if (decoded.content.isEmpty && persistentKey != null) {
      await _removePersistentCache(persistentKey);
    }
    return decoded;
  }

  Future<ComicsResponse> comicSearch(
    String searchQuery,
    SortBy sortBy,
    int page, {
    bool recordSearch = true,
  }) async {
    final rsp = await _invoke("comic_search", {
      "search_query": searchQuery,
      "sort_by": sortBy.value,
      "page": page,
      "record_search": recordSearch,
    });
    return _decodeEntityResponse(rsp, "comic_search", ComicsResponse.fromJson);
  }

  Future<ImageSearchResponse> imageSearch(String path) async {
    final rsp = await _invoke("image_search", {"path": path});
    return _decodeEntityResponse(
      rsp,
      "image_search",
      ImageSearchResponse.fromJson,
    );
  }

  Future<ComicsResponse> pageViewLog(int page) async {
    final rsp = await _invoke("page_view_log", page);
    return _decodeEntityResponse(rsp, "page_view_log", ComicsResponse.fromJson);
  }

  Future<dynamic> deleteViewLogByComicId(int comicId) async {
    final rsp = await _invoke("delete_view_log_by_comic_id", comicId);
    return rsp;
  }

  Future<CategoriesResponse> categories({bool forceRefresh = false}) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final current = _categoriesCache[_defaultCategoriesCacheKey];
    if (!forceRefresh &&
        current != null &&
        (nowMs - current.createdAtMs) <= _categoriesCacheTtl.inMilliseconds) {
      return _decodeEntityResponse(
        current.value,
        "categories",
        CategoriesResponse.fromJson,
      );
    }
    if (!forceRefresh) {
      final persisted = await _loadPersistentCache(
        _categoriesPersistentCacheKey,
        _categoriesPersistentCacheTtl,
      );
      if (persisted != null) {
        try {
          final decoded = _decodeEntityResponse(
            persisted,
            "categories",
            CategoriesResponse.fromJson,
          );
          _categoriesCache[_defaultCategoriesCacheKey] =
              _CacheEntry(persisted, nowMs);
          debugPrient("[api-cache-disk-hit] method=categories");
          return decoded;
        } catch (_) {
          // Ignore an incompatible cache and fetch a fresh response.
        }
      }
    }
    final rsp = await _loadCachedString(
      cacheKey: _defaultCategoriesCacheKey,
      ttl: _categoriesCacheTtl,
      cache: _categoriesCache,
      inflight: _categoriesInflight,
      loader: () async {
        final value = await _invoke("categories", "");
        await _savePersistentCache(_categoriesPersistentCacheKey, value);
        return value;
      },
      allowStaleOnError: true,
      forceRefresh: forceRefresh,
      debugName: "categories",
    );
    return _decodeEntityResponse(
        rsp, "categories", CategoriesResponse.fromJson);
  }

  Future saveImageFileToGallery(String path) {
    return _channel.invokeMethod("saveImageFileToGallery", path);
  }

  Future saveProperty(String key, String v) {
    return _invoke("save_property", {"k": key, "v": v});
  }

  Future<AlbumResponse> album(
    int id, {
    bool ignoreViewLog = false,
    bool forceRefresh = false,
    bool persistToDisk = true,
  }) async {
    final cacheKey = "$id|$ignoreViewLog";
    final persistentKey =
        persistToDisk ? _albumPersistentPropertyKey(cacheKey) : null;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final current = _albumCache[cacheKey];
    if (!forceRefresh &&
        current != null &&
        (nowMs - current.createdAtMs) <= _albumCacheTtl.inMilliseconds) {
      return _decodeEntityResponse(
        current.value,
        "album",
        AlbumResponse.fromJson,
      );
    }
    if (!forceRefresh && persistentKey != null) {
      final persisted = await _loadPersistentCache(
        persistentKey,
        _albumPersistentCacheTtl,
      );
      if (persisted != null) {
        try {
          final decoded = _decodeEntityResponse(
            persisted,
            "album",
            AlbumResponse.fromJson,
          );
          _albumCache[cacheKey] = _CacheEntry(persisted, nowMs);
          debugPrient("[api-cache-disk-hit] method=album key=$cacheKey");
          return decoded;
        } catch (_) {
          // Ignore an incompatible cache and fetch a fresh response.
        }
      }
    }
    final rsp = await _loadCachedString(
      cacheKey: cacheKey,
      ttl: _albumCacheTtl,
      cache: _albumCache,
      inflight: _albumInflight,
      loader: () async {
        final value = await _invoke("album", {
          "id": id,
          "ignore_view_log": ignoreViewLog,
        });
        if (persistentKey != null) {
          await _savePersistentCache(persistentKey, value);
        }
        return value;
      },
      allowStaleOnError: true,
      forceRefresh: forceRefresh,
      debugName: "album",
    );
    return _decodeEntityResponse(rsp, "album", AlbumResponse.fromJson);
  }

  Future<String> albumPublishedAt(int id, String name) async {
    final cached = _albumPublishedDateCache[id];
    if (cached != null && cached.isNotEmpty) return cached;
    final failedAt = _albumPublishedDateFailureAt[id];
    if (failedAt != null &&
        DateTime.now().millisecondsSinceEpoch - failedAt <
            _albumPublishedDateFailureTtl.inMilliseconds) {
      return '';
    }
    _albumPublishedDateFailureAt.remove(id);
    final running = _albumPublishedDateInflight[id];
    if (running != null) return running;

    final future = _loadAlbumPublishedAt(id, name);
    _albumPublishedDateInflight[id] = future;
    return future.whenComplete(() {
      if (identical(_albumPublishedDateInflight[id], future)) {
        _albumPublishedDateInflight.remove(id);
      }
    });
  }

  Future<String> _loadAlbumPublishedAt(int id, String name) async {
    final propertyKey = "$_albumPublishedDatePropertyPrefix$id";
    try {
      final cached = (await loadProperty(propertyKey)).trim();
      if (cached.isNotEmpty) {
        _albumPublishedDateCache[id] = cached;
        _albumPublishedDateFailureAt.remove(id);
        return cached;
      }
    } catch (_) {
      // A local cache miss must not block the search-backed lookup.
    }

    late final String publishedDate;
    try {
      publishedDate = await _invoke("album_published_at", {
        "id": id,
        "name": name,
      }).timeout(_albumPublishedDateLookupTimeout);
    } catch (_) {
      _albumPublishedDateFailureAt[id] = DateTime.now().millisecondsSinceEpoch;
      rethrow;
    }
    final normalized = publishedDate.trim();
    if (normalized.isNotEmpty) {
      _albumPublishedDateCache[id] = normalized;
      _albumPublishedDateFailureAt.remove(id);
      try {
        await saveProperty(propertyKey, normalized);
      } catch (_) {
        // The date can still be returned when persistence is unavailable.
      }
    } else {
      _albumPublishedDateFailureAt[id] = DateTime.now().millisecondsSinceEpoch;
    }
    return normalized;
  }

  void resetAlbumPublishedDateCacheForTest() {
    _albumPublishedDateCache.clear();
    _albumPublishedDateInflight.clear();
    _albumPublishedDateFailureAt.clear();
  }

  Future<ChapterResponse> chapter(int id) async {
    return _decodeEntityResponse(
      await _invoke("chapter", id),
      "chapter",
      ChapterResponse.fromJson,
    );
  }

  Future<List<BookshelfUpdateResult>> bookshelfUpdateBatch(
      List<int> ids) async {
    if (ids.isEmpty) return const [];
    final raw = await _invoke("bookshelf_update_batch", {"ids": ids});
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Invalid bookshelf update batch response');
    }
    return decoded
        .whereType<Map>()
        .map(
          (value) => BookshelfUpdateResult.fromJson(
            Map<String, dynamic>.from(value),
          ),
        )
        .toList(growable: false);
  }

  Future<CommentPage> forum(String? mode, int? aid, int? uid, int page) async {
    return _decodeEntityResponse(
      await _invoke("forum", {
        "mode": mode,
        "aid": aid,
        "uid": uid,
        "page": page,
      }),
      "forum",
      CommentPage.fromJson,
    );
  }

  Future<Favorite> favorites(int folderId, int page, String o) async {
    return _decodeEntityResponse(
      await _invoke("favorites", {
        "folder_id": folderId,
        "page": page,
        "o": o,
      }),
      "favorites",
      Favorite.fromJson,
    );
  }

  Future<Favorite> favorite() async {
    return _decodeEntityResponse(
      await _invoke("favorite", ""),
      "favorite",
      Favorite.fromJson,
    );
  }

  Future<ActionResponse> setFavorite(int aid) async {
    final rsp = await _invoke("set_favorite", aid);
    _evictAlbumCache(aid);
    return _decodeEntityResponse(rsp, "set_favorite", ActionResponse.fromJson);
  }

  Future createFavoriteFolder(String name) async {
    return _invoke("create_favorite_folder", name);
  }

  Future deleteFavoriteFolder(int folderId) async {
    return _invoke("delete_favorite_folder", folderId);
  }

  Future comicFavoriteFolderMove(int comicId, int folderId) async {
    return _invoke("comic_favorite_folder_move", [comicId, folderId]);
  }

  Future renameFavoriteFolder(int folderId, String name) async {
    return _invoke("rename_favorite_folder", ["$folderId", name]);
  }

  Future<GamePage> games(int page) async {
    return _decodeEntityResponse(
      await _invoke("games", page),
      "games",
      GamePage.fromJson,
    );
  }

  Future updateViewLog(
    int id,
    int lastViewChapterId,
    int lastViewPage, {
    int viewedAt = 0,
  }) {
    return _invoke("update_view_log", {
      "id": id,
      "last_view_chapter_id": lastViewChapterId,
      "last_view_page": lastViewPage,
      if (viewedAt > 0) "viewed_at": viewedAt,
    });
  }

  Future<ViewLog?> findViewLog(int id) async {
    return _decodeNullableEntityResponse(
      await _invoke("find_view_log", id),
      "find_view_log",
      ViewLog.fromJson,
    );
  }

  Future cleanAllCache() async {
    final rsp = await _invoke("clean_all_cache", "params");
    await clearPersistentResponseCaches();
    _clearResponseCaches();
    return rsp;
  }

  Future clearReaderPageCache() async {
    return _invoke("clear_reader_page_cache", "");
  }

  Future<String> superResolutionImage({
    required String inputPath,
    required String modelDirectory,
    required int threads,
    required int tileSize,
    String backend = 'auto',
    String inputName = 'in0',
    String outputName = 'out0',
    int prepadding = 18,
  }) async {
    final result = await _channel.invokeMethod<String>("superResolutionImage", {
      "input_path": inputPath,
      "model_directory": modelDirectory,
      "threads": threads,
      "tile_size": tileSize,
      "backend": backend,
      "input_name": inputName,
      "output_name": outputName,
      "prepadding": prepadding,
    });
    if (result == null || result.trim().isEmpty) {
      throw StateError('super-resolution native bridge returned no path');
    }
    return result;
  }

  Future<Map<String, dynamic>> superResolutionCapabilities() async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        "superResolutionCapabilities",
      );
      if (raw == null) return const {};
      return raw.map((key, value) => MapEntry('$key', value));
    } catch (error) {
      debugPrient(
        "super-resolution capabilities unavailable: ${error.runtimeType}",
      );
      return const {};
    }
  }

  Future<void> clearSuperResolutionCache() async {
    await _channel.invokeMethod<void>("clearSuperResolutionCache");
  }

  Future<Map<String, dynamic>> imageCacheDays() async {
    return _decodeMapResponse(
      await _invoke("image_cache_days", {
        "offset_minutes": DateTime.now().timeZoneOffset.inMinutes,
      }),
      "image_cache_days",
      nullAsEmpty: true,
    );
  }

  Future<Map<String, dynamic>> clearImageCacheDays(List<String> dates) async {
    final response = _decodeMapResponse(
      await _invoke("clear_image_cache_days", {
        "dates": dates,
        "offset_minutes": DateTime.now().timeZoneOffset.inMinutes,
      }),
      "clear_image_cache_days",
      nullAsEmpty: true,
    );
    _clearResponseCaches();
    return response;
  }

  Future<String> jm3x4Cover(int comicId) {
    return _loadCachedString(
      cacheKey: "3x4|$comicId",
      ttl: _coverCacheTtl,
      cache: _coverCache,
      inflight: _coverInflight,
      loader: () => _invoke("jm_3x4_cover", comicId),
      allowStaleOnError: true,
      debugName: "jm_3x4_cover",
    );
  }

  Future<String> jmSquareCover(int comicId) {
    return _loadCachedString(
      cacheKey: "square|$comicId",
      ttl: _coverCacheTtl,
      cache: _coverCache,
      inflight: _coverInflight,
      loader: () => _invoke("jm_square_cover", comicId),
      allowStaleOnError: true,
      debugName: "jm_square_cover",
    );
  }

  Future<String> jmPageImage(int id, String imageName) {
    return _invoke("jm_page_image", {"id": id, "image_name": imageName});
  }

  /// Batch page fetch adapter. Backend support is opt-in; failed/malformed
  /// batches transparently fall back to the existing single-page API.
  Future<List<JmPageImageBatchItem>> jmPageImageBatch(
    List<JmPageImageRequest> pages, {
    bool enabled = false,
  }) async {
    Future<List<JmPageImageBatchItem>> fallback() async => Future.wait(
          pages.map((p) async {
            try {
              return JmPageImageBatchItem(
                id: p.id,
                path: await jmPageImage(p.id, p.imageName),
              );
            } catch (e) {
              return JmPageImageBatchItem(
                id: p.id,
                error: JmPageImageBatchItem.safeErrorCode(e),
              );
            }
          }),
        );
    if (!enabled || pages.isEmpty) return fallback();
    try {
      final output = <JmPageImageBatchItem>[];
      for (var offset = 0; offset < pages.length; offset += 16) {
        final chunk =
            pages.sublist(offset, (offset + 16).clamp(0, pages.length));
        final raw = await _invoke("jm_page_image_batch",
            {"pages": chunk.map((p) => p.toJson()).toList()});
        final decoded = jsonDecode(raw);
        if (decoded is! Map ||
            decoded["version"] != 1 ||
            decoded["items"] is! List) {
          return fallback();
        }
        // Parse every element strictly.  Filtering non-map values would let a
        // malformed response appear valid when the remaining item count still
        // happened to match the request.
        final items = (decoded["items"] as List)
            .map(JmPageImageBatchItem.fromJson)
            .toList(growable: false);
        if (items.length != chunk.length ||
            !List.generate(items.length, (i) => items[i].id == chunk[i].id)
                .every((v) => v)) {
          return fallback();
        }
        output.addAll(items);
      }
      return output;
    } catch (_) {
      return fallback();
    }
  }

  Future<String> jmPhotoImage(String imageName) {
    return _invoke("jm_photo_image", imageName);
  }

  Future<ImageSize> imageSize(String path) async {
    return _decodeEntityResponse(
      await _invoke("image_size", path),
      "image_size",
      ImageSize.fromJson,
    );
  }

  Future httpGet(String versionUrl) {
    return _invoke("http_get", versionUrl);
  }

  Future<String> loadApiHost() {
    return _invoke("load_api_host", "");
  }

  Future<List<String>> loadApiHostList() async {
    return _decodeStringListResponse(
      await _invoke("load_api_host_list", ""),
      "load_api_host_list",
      dedupe: true,
    );
  }

  Future<List<String>> refreshApiHostList() async {
    return _decodeStringListResponse(
      await _invoke("refresh_api_host_list", ""),
      "refresh_api_host_list",
      dedupe: true,
    );
  }

  Future<String> loadCdnHost() {
    return _invoke("load_cdn_host", "");
  }

  Future saveApiHost(String choose) {
    _clearApiResponseCaches();
    return _invoke("save_api_host", choose);
  }

  Future saveCdnHost(String choose) {
    return _invoke("save_cdn_host", choose);
  }

  Future<PreLoginResponse> preLogin() async {
    return _decodeEntityResponse(
      await _invoke("pre_login", ""),
      "pre_login",
      PreLoginResponse.fromJson,
    );
  }

  Future<SelfInfo> login(String username, String password) async {
    final rsp = await _invoke("login", {
      "username": username,
      "password": password,
    });
    _clearResponseCaches();
    return _decodeEntityResponse(rsp, "login", SelfInfo.fromJson);
  }

  Future logout() async {
    await _invoke("logout", {});
    _clearResponseCaches();
  }

  Future<TagBlockState> tagBlock() async {
    return _decodeEntityResponse(
      await _invoke("tag_block", ""),
      "tag_block",
      TagBlockState.fromJson,
    );
  }

  Future<void> setTagBlock(
    Set<String> tags, {
    required String accountGeneration,
  }) async {
    final response = _decodeMapResponse(
      await _invoke("set_tag_block", {
        "tags": tags.toList(growable: false),
        "confirmed": true,
        "expected_account_generation": accountGeneration,
      }),
      "set_tag_block",
    );
    if (response["status"] != "ok") {
      throw const FormatException("Unconfirmed tag-block save");
    }
    _clearResponseCaches();
    try {
      await clearPersistentResponseCaches();
    } catch (_) {
      // The service write is already confirmed. A stale disk cache should not
      // turn a successful save into an ambiguous failure.
    }
  }

  Future<CommentResponse> commentResponse(int aid, String comment) async {
    return _decodeEntityResponse(
      await _invoke("comment", {
        "aid": aid,
        "comment": comment,
      }),
      "comment",
      CommentResponse.fromJson,
    );
  }

  Future<CommentResponse> comment(int aid, String comment) async {
    return _decodeEntityResponse(
      await _invoke("comment", {
        "aid": aid,
        "comment": comment,
      }),
      "comment",
      CommentResponse.fromJson,
    );
  }

  Future<CommentResponse> childComment(
    int aid,
    String comment,
    int? commentId,
  ) async {
    return _decodeEntityResponse(
      await _invoke("child_comment", {
        "aid": aid,
        "comment": comment,
        "comment_id": commentId,
      }),
      "child_comment",
      CommentResponse.fromJson,
    );
  }

  Future<bool> likeComment(int commentId) async {
    final response = decodeMapResponse(
      await _invoke("like_comment", commentId),
      "like_comment",
    );
    await markCommentLiked(commentId);
    return response['upstream_limited'] == true;
  }

  Future<Set<int>> locallyLikedCommentIds() async {
    final cached = _locallyLikedCommentIdsCache;
    if (cached != null) return cached;
    final values = <int>{};
    try {
      final raw = await loadProperty(_locallyLikedCommentIdsProperty);
      if (raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Iterable) {
          for (final value in decoded) {
            final id = value is int ? value : int.tryParse('$value');
            if (id != null && id > 0) values.add(id);
          }
        }
      }
    } catch (error) {
      debugPrient("locally liked comments read failed: ${error.runtimeType}");
    }
    _locallyLikedCommentIdsCache = values;
    return values;
  }

  Future<void> markCommentLiked(int commentId) async {
    if (commentId <= 0) return;
    final values = Set<int>.from(await locallyLikedCommentIds());
    if (!values.add(commentId)) return;
    _locallyLikedCommentIdsCache = values;
    final sorted = values.toList()..sort();
    await saveProperty(
      _locallyLikedCommentIdsProperty,
      jsonEncode(sorted),
    );
  }

  Future<String> loadUsername() {
    return _invoke("load_username", "");
  }

  Future<String> loadLastLoginUsername() {
    return _invoke("loadLastLoginUsername", "");
  }

  Future<String> loadPassword() {
    return _invoke("load_password", "");
  }

  Future clearViewLog() {
    return _invoke("clear_view_log", "");
  }

  Future<List<SearchHistory>> lastSearchHistories(int count) async {
    if (count <= 0) {
      // 调用方用 0 表示不展示搜索历史；直接在 Dart 侧短路，避免一次无意义桥接调用。
      return const <SearchHistory>[];
    }
    return _decodeEntityListResponse(
      await _invoke("last_search_histories", "$count"),
      "last_search_histories",
      SearchHistory.fromJson,
    );
  }

  /// Download list
  Future<List<DownloadAlbum>> allDownloads() async {
    return _decodeEntityListResponse(
      await _invoke("all_downloads", ""),
      "all_downloads",
      DownloadAlbum.fromJson,
    );
  }

  Future<DownloadAlbum?> downloadAlbumById(int id) async {
    // 下载详情页轮询只需要摘要字段；后端单项接口复用 all_downloads 的 wire 形状。
    return _decodeNullableEntityResponse(
      await _invoke("download_album_by_id", "$id"),
      "download_album_by_id",
      DownloadAlbum.fromJson,
    );
  }

  /// Find download item
  Future<DownloadCreate?> downloadById(int id) async {
    return _decodeNullableEntityResponse(
      await _invoke("download_by_id", "$id"),
      "download_by_id",
      DownloadCreate.fromJson,
    );
  }

  /// Create download task
  Future<dynamic> createDownload(DownloadCreate create) async {
    return _invoke("create_download", create);
  }

  Future<dynamic> pauseDownload(int id) async {
    return _invoke("pause_download", id);
  }

  Future<dynamic> resumeDownload(int id) async {
    return _invoke("resume_download", id);
  }

  /// Download image list
  Future<List<DlImage>> dlImageByChapterId(int id) async {
    return _decodeEntityListResponse(
      await _invoke("dl_image_by_chapter_id", "$id"),
      "dl_image_by_chapter_id",
      DlImage.fromJson,
    );
  }

  /// Optional, read-only local availability probe. Older backends may not
  /// implement it; callers must treat errors/unknown payloads as unavailable.
  Future<List<DlImage>> dlImageLocalAvailability(int id) async {
    try {
      final raw = await _invoke("dl_image_local_availability", "$id");
      return _decodeEntityListResponse(
          raw, "dl_image_local_availability", DlImage.fromJson);
    } catch (_) {
      return const <DlImage>[];
    }
  }

  Future<dynamic> deleteDownload(int id) async {
    return _invoke("delete_download", id);
  }

  Future<dynamic> renewAllDownloads() async {
    return _invoke("renew_all_downloads", "");
  }

  /// Get Android refresh modes
  Future<List<String>> loadAndroidModes() async {
    try {
      final raw = await _channel.invokeMethod("androidGetModes");
      return _normalizePlatformStringList(raw, "androidGetModes");
    } on PlatformException catch (e, s) {
      // 刷新率模式只影响设置页展示；通道异常时降级为空列表，避免应用初始化被阻断。
      debugPrient(
          "androidGetModes fallback []: ${e.runtimeType}/${s.runtimeType}");
      return const <String>[];
    }
  }

  /// Get structured Android refresh modes on the UI thread.
  Future<List<Map<String, dynamic>>> loadAndroidRefreshModes() async {
    try {
      final raw = await _channel.invokeMethod("androidGetRefreshModes");
      dynamic decoded = raw;
      if (decoded is String && decoded.trim().startsWith('[')) {
        decoded = jsonDecode(decoded);
      }
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((mode) => Map<String, dynamic>.from(mode))
          .where((mode) {
        final id = mode['id'];
        final rate = mode['refresh_rate'];
        return id is num && id > 0 && rate is num && rate > 0;
      }).toList(growable: false);
    } on PlatformException catch (e, s) {
      debugPrient(
        "androidGetRefreshModes fallback []: ${e.runtimeType}/${s.runtimeType}",
      );
      return const [];
    }
  }

  /// Set Android refresh mode
  Future setAndroidMode(String androidDisplayMode) {
    final normalizedMode = androidDisplayMode.trim();
    return _channel.invokeMethod("androidSetMode", {"mode": normalizedMode});
  }

  /// Set preferred display mode by its Android mode ID.
  Future setAndroidRefreshMode(int? modeId) {
    return _channel.invokeMethod("androidSetRefreshMode", {
      "mode_id": modeId,
    });
  }

  /// Get Android SDK version
  Future<int> androidGetVersion() async {
    if (Platform.isAndroid) {
      return await _channel.invokeMethod("androidGetVersion", {});
    }
    return 0;
  }

  Future export_jm_jpegs(List<int> idList, String path, bool deleteExported) {
    return _invoke("export_jm_jpegs", {
      "comic_id": idList,
      "dir": path,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_zip(List<int> idList, String path, bool deleteExported) {
    return _invoke("export_jm_zip", {
      "comic_id": idList,
      "dir": path,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_zip_single(
      int id, String folder, String? rename, bool deleteExported) {
    return _invoke("export_jm_zip_single", {
      "id": id,
      "folder": folder,
      "rename": rename,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_jpegs_zip_single(
      int id, String folder, String? rename, bool deleteExported) {
    return _invoke("export_jm_jpegs_zip_single", {
      "id": id,
      "folder": folder,
      "rename": rename,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_jmi(List<int> idList, String path, bool deleteExported) {
    return _invoke("export_jm_jmi", {
      "comic_id": idList,
      "dir": path,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_jmi_single(
      int id, String folder, String? rename, bool deleteExported) {
    return _invoke("export_jm_jmi_single", {
      "id": id,
      "folder": folder,
      "rename": rename,
      "delete_exported": deleteExported,
    });
  }

  Future export_cbzs_zip_single(
      int id, String folder, String? rename, bool deleteExported) {
    return _invoke("export_cbzs_zip_single", {
      "id": id,
      "folder": folder,
      "rename": rename,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_pdf(int id, String folder, bool deleteExported) {
    return _invoke("export_jm_pdf", {
      "comic_id": [id],
      "dir": folder,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_pdf2(int id, String folder, bool deleteExported) {
    return _invoke("export_jm_pdf2", {
      "comic_id": [id],
      "dir": folder,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_epub(List<int> idList, String path, bool deleteExported) {
    return _invoke("export_jm_epub", {
      "comic_id": idList,
      "dir": path,
      "delete_exported": deleteExported,
    });
  }

  Future export_jm_epub_single(
      int id, String folder, String? rename, bool deleteExported) {
    return _invoke("export_jm_epub_single", {
      "id": id,
      "folder": folder,
      "rename": rename,
      "delete_exported": deleteExported,
    });
  }

  Future import_jm_zip(String path) {
    debugPrient('[import] type=zip pathProvided=${path.isNotEmpty}');
    return _invoke("import_jm_zip", path);
  }

  Future import_jm_jmi(String path) {
    debugPrient('[import] type=jmi pathProvided=${path.isNotEmpty}');
    return _invoke("import_jm_jmi", path);
  }

  Future import_jm_dir(String path) {
    debugPrient('[import] type=dir pathProvided=${path.isNotEmpty}');
    return _invoke("import_jm_dir", path);
  }

  Future<IsPro> isPro() async {
    return _decodeEntityResponse(
      await _invoke("is_pro", ""),
      "is_pro",
      IsPro.fromJson,
    );
  }

  Future<ProInfoAll> proInfoAll() async {
    return _decodeEntityResponse(
      await _invoke("pro_info_all", ""),
      "pro_info_all",
      ProInfoAll.fromJson,
    );
  }

  Future reloadPro() {
    return _invoke("reload_pro", "");
  }

  Future<JmPlusPaymentInfo> paymentInfo() async {
    return _decodeEntityResponse(
      await _invoke("payment_info", ""),
      "payment_info",
      JmPlusPaymentInfo.fromJson,
    );
  }

  Future<JmPlusCheckout> paymentCheckout(String key, int pid) async {
    return _decodeEntityResponse(
      await _invoke("payment_checkout", {
        "key": key,
        "pid": pid,
      }),
      "payment_checkout",
      JmPlusCheckout.fromJson,
    );
  }

  Future inputCdKey(String cdKey) {
    return _invoke("input_cd_key", cdKey);
  }

  Future checkPat(String accessKey) {
    return _invoke("check_pat", accessKey);
  }

  Future bindPatAccount(String accessKey, String username) {
    return _invoke(
        "bind_pat",
        jsonEncode({
          "access_key": accessKey,
          "username": username,
        }));
  }

  Future reloadPatAccount() {
    return _invoke("reload_pat_account", "");
  }

  Future clearPat() {
    return _invoke("clear_pat", "");
  }

  Future<int> load_download_thread() async {
    // 线程上下限由后端统一维护；前端只解析稳定的标量响应并提供桥接故障回退值。
    return _parseBackendInt(
      await _invoke("load_download_thread", ""),
      "load_download_thread",
      fallback: _downloadThreadFallback,
    );
  }

  Future set_download_thread(int count) {
    // 线程范围只在后端归一化，避免前后端维护两套容易漂移的边界常量。
    return _invoke("set_download_thread", "$count");
  }

  Future clearAllSearchLog() {
    return _invoke("clear_all_search_log", "");
  }

  Future clearASearchLog(String log) {
    return _invoke("clear_a_search_log", log);
  }

  Future setProxy(String url) {
    _clearResponseCaches();
    return _invoke("set_proxy", url);
  }

  Future<String> getProxy() {
    return _invoke("get_proxy", "");
  }

  Future<Map<String, dynamic>> getDohConfig() async {
    return _decodeMapResponse(
      await _invoke("get_doh_config", ""),
      "get_doh_config",
      nullAsEmpty: true,
    );
  }

  Future<Map<String, dynamic>> setDohConfig({
    required String mode,
    required String provider,
    String url = "",
    String bootstrapIps = "",
  }) async {
    _clearResponseCaches();
    return _decodeMapResponse(
      await _invoke("set_doh_config", {
        "mode": mode,
        "provider": provider,
        "url": url,
        "bootstrap_ips": bootstrapIps,
      }),
      "set_doh_config",
      nullAsEmpty: true,
    );
  }

  Future<Map<String, dynamic>> testDoh(String host) async {
    return _decodeMapResponse(
      await _invoke("test_doh", {"host": host}),
      "test_doh",
      nullAsEmpty: true,
    );
  }

  Future webDavSync(dynamic params) {
    return _invoke("sync_webdav", params);
  }

  Future<String> iosGetDocumentDir() async {
    return await _channel.invokeMethod("iosGetDocumentDir");
  }

  Future<String> androidDefaultExportsDir() async {
    return await _channel.invokeMethod("androidDefaultExportsDir");
  }

  Future<bool> androidDirectoryWritable(String path) async {
    if (!Platform.isAndroid) return true;
    return await _channel.invokeMethod<bool>(
          "androidDirectoryWritable",
          path,
        ) ??
        false;
  }

  Future<String?> androidPickDownloadDirectory() async {
    if (!Platform.isAndroid) return null;
    return _channel.invokeMethod<String>("androidPickDownloadDirectory");
  }

  Future<String?> androidPickImageFromGallery() async {
    if (!Platform.isAndroid) return null;
    return _channel.invokeMethod<String>("androidPickImageFromGallery");
  }

  Future<String?> saveTextDocument({
    required String fileName,
    required String content,
    String mimeType = "application/json",
  }) {
    if (!Platform.isAndroid) return Future<String?>.value(null);
    return _channel.invokeMethod<String>("saveTextDocument", {
      "file_name": fileName,
      "content": content,
      "mime_type": mimeType,
    });
  }

  Future<String?> openTextDocument({
    String mimeType = "application/json",
    int maxBytes = 0,
  }) {
    if (!Platform.isAndroid) return Future<String?>.value(null);
    return _channel.invokeMethod<String>("openTextDocument", {
      "mime_type": mimeType,
      "max_bytes": maxBytes,
    });
  }

  Future<bool> openExternalUrl(String url) async {
    if (!Platform.isAndroid) return false;
    return await _channel.invokeMethod<bool>(
          "openExternalUrl",
          {"url": url},
        ) ??
        false;
  }

  Future<String> getUpdateDownloadDir() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('In-app APK installation is Android-only');
    }
    final path = await _channel.invokeMethod<String>("getUpdateDownloadDir");
    if (path == null || path.trim().isEmpty) {
      throw StateError('Android update cache directory is unavailable');
    }
    return path;
  }

  Future<String> installUpdateApk(
    String path, {
    String? expectedSha256,
    int? expectedSize,
    String? expectedVersionName,
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('In-app APK installation is Android-only');
    }
    final result = await _channel.invokeMethod<String>(
      "installUpdateApk",
      {
        "path": path,
        "sha256": expectedSha256 ?? "",
        "size": expectedSize ?? 0,
        "version_name": expectedVersionName ?? "",
      },
    );
    return result ?? '';
  }

  Future<Map<String, dynamic>> verifyUpdateApk(
    String path, {
    required String expectedSha256,
    int? expectedSize,
    String? expectedVersionName,
  }) async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      "verifyUpdateApk",
      {
        "path": path,
        "sha256": expectedSha256,
        "size": expectedSize ?? 0,
        "version_name": expectedVersionName ?? "",
      },
    );
    return (result ?? const {}).map(
      (key, value) => MapEntry('$key', value),
    );
  }

  Future<String> getDownloadAndExportTo() async {
    return await _invoke("get_download_and_export_to", "");
  }

  Future<Map<String, dynamic>> getDownloadDirectoryInfo() async {
    return _decodeMapResponse(
      await _invoke("get_download_directory_info", ""),
      "get_download_directory_info",
      nullAsEmpty: true,
    );
  }

  Future<String> getHomeDir() async {
    return await _invoke("getHomeDir", "");
  }

  Future setDownloadAndExportTo(String path) async {
    return await _invoke("set_download_and_export_to", path);
  }

  Future<int> ping(
    String idx, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    debugPrient("PING API $idx");
    return _invokeProbeInt(
      "ping_server",
      {
        "host": idx,
        "timeout_ms": timeout.inMilliseconds,
      },
    );
  }

  Future<int> pingCdn(
    String idx, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    debugPrient("PING CDN $idx");
    return _invokeProbeInt(
      "ping_cdn",
      {
        "host": idx,
        "timeout_ms": timeout.inMilliseconds,
      },
    );
  }

  Future<HostProbeResponse> probeApiHost(
    String idx, {
    Duration timeout = const Duration(seconds: 2),
  }) {
    return _invokeProbeResult(
      "probe_server",
      {
        "host": idx,
        "timeout_ms": timeout.inMilliseconds,
      },
    );
  }

  Future<HostProbeResponse> probeCdnHost(
    String idx, {
    Duration timeout = const Duration(seconds: 2),
  }) {
    return _invokeProbeResult(
      "probe_cdn",
      {
        "host": idx,
        "timeout_ms": timeout.inMilliseconds,
      },
    );
  }

  Future<HostProbeResponse> _invokeProbeResult(
    String method,
    Map<String, dynamic> params,
  ) async {
    final response = _decodeInvokeResponse(await _invokeRaw(method, params));
    if (response.errorMessage.isNotEmpty) {
      throw StateError(response.errorMessage);
    }
    final decoded = jsonDecode(_stripJsonBom(response.responseData));
    if (decoded is! Map) {
      throw StateError('Invalid structured probe response');
    }
    return HostProbeResponse.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<int> _invokeProbeInt(
      String method, Map<String, dynamic> params) async {
    final response = _decodeInvokeResponse(await _invokeRaw(method, params));
    if (response.errorMessage.isNotEmpty) {
      throw StateError(response.errorMessage);
    }
    return _parseBackendInt(
      _stripJsonBom(response.responseData),
      method,
      fallback: 0,
    );
  }

  Future mkdirs(String path) {
    return _invoke("mkdirs", path);
  }

  Future androidMkdirs(String path) async {
    return await _channel.invokeMethod("androidMkdirs", path);
  }

  Future<String> getProServerName() async {
    final name = await _invoke("get_pro_server_name", "");
    if (name == "HK" || name == "US") {
      return name;
    }
    throw StateError("Pro server name is not configured");
  }

  Future setProServerName(String serverName) async {
    if (serverName != "HK" && serverName != "US") {
      throw ArgumentError.value(serverName, "serverName", "Unsupported route");
    }
    return await _invoke("set_pro_server_name", serverName);
  }

  Future<bool> verifyAuthentication() async {
    return await _channel.invokeMethod("verifyAuthentication");
  }

  Future<String> daily(int uid) {
    return _invoke("daily", uid);
  }

  Future<Map<String, dynamic>> dailyStatus(int uid) async {
    return _decodeMapResponse(
      await _invoke("daily_status", uid),
      "daily_status",
      nullAsEmpty: true,
    );
  }

  Future<WeekData> week(int page) async {
    return _decodeEntityResponse(
      await _invoke("week", {
        "page": page,
      }),
      "week",
      WeekData.fromJson,
    );
  }

  Future<WeekFilterResponse> weekFilter(
      String categoryId, String typeId, int page) async {
    return _decodeEntityResponse(
      await _invoke("week_filter", {
        "category_id": categoryId,
        "type_id": typeId,
        "page": page,
      }),
      "week_filter",
      WeekFilterResponse.fromJson,
    );
  }
}

class _Response {
  final String errorMessage;
  final String responseData;

  const _Response({
    required this.errorMessage,
    required this.responseData,
  });

  factory _Response.fromJson(dynamic json) {
    if (json is! Map) {
      throw FormatException(
        "Unexpected invoke response shape: ${json.runtimeType}",
      );
    }
    final errorMessage = json["error_message"];
    final responseData = json["response_data"];
    if (errorMessage is! String || responseData is! String) {
      throw const FormatException(
        "Unexpected invoke response payload: expect string fields",
      );
    }
    return _Response(
      errorMessage: errorMessage,
      responseData: responseData,
    );
  }
}

class _CacheEntry<T> {
  final T value;
  final int createdAtMs;

  const _CacheEntry(this.value, this.createdAtMs);
}
