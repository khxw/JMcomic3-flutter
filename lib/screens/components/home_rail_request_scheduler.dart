import 'dart:async';
import 'dart:collection';

import 'package:jmcomic3/basic/entities.dart';

typedef HomeComicsLoader = Future<ComicsResponse> Function(
  String slug, {
  bool forceRefresh,
});

class _PendingHomeRailLoad {
  final String cacheKey;
  final String slug;
  final bool forceRefresh;
  final Completer<ComicsResponse> completer;

  const _PendingHomeRailLoad({
    required this.cacheKey,
    required this.slug,
    required this.forceRefresh,
    required this.completer,
  });
}

/// Keeps slow mobile networks from opening every home rail at once.
class HomeRailRequestScheduler {
  final HomeComicsLoader loader;
  final int maxConcurrent;
  final Queue<_PendingHomeRailLoad> _pending = Queue();
  final Map<String, Future<ComicsResponse>> _inflight = {};
  int _active = 0;

  HomeRailRequestScheduler({
    required this.loader,
    this.maxConcurrent = 2,
  }) : assert(maxConcurrent > 0);

  Future<ComicsResponse> load(
    String slug, {
    bool forceRefresh = false,
  }) {
    final normalizedSlug = slug.trim().isEmpty ? 'latest' : slug.trim();
    final cacheKey = '$normalizedSlug|$forceRefresh';
    final current = _inflight[cacheKey];
    if (current != null) return current;

    final completer = Completer<ComicsResponse>();
    final future = completer.future;
    _inflight[cacheKey] = future;
    _pending.add(_PendingHomeRailLoad(
      cacheKey: cacheKey,
      slug: normalizedSlug,
      forceRefresh: forceRefresh,
      completer: completer,
    ));
    _drain();
    return future;
  }

  void _drain() {
    while (_active < maxConcurrent && _pending.isNotEmpty) {
      _active++;
      unawaited(_run(_pending.removeFirst()));
    }
  }

  Future<void> _run(_PendingHomeRailLoad request) async {
    try {
      final response = await loader(
        request.slug,
        forceRefresh: request.forceRefresh,
      );
      if (!request.completer.isCompleted) {
        request.completer.complete(response);
      }
    } catch (error, stackTrace) {
      if (!request.completer.isCompleted) {
        request.completer.completeError(error, stackTrace);
      }
    } finally {
      _inflight.remove(request.cacheKey);
      _active--;
      _drain();
    }
  }
}
