import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/screens/components/home_rail_request_scheduler.dart';

ComicsResponse _emptyResponse() => ComicsResponse.fromJson({
      'content': <Object>[],
    });

void main() {
  test('home rail requests are capped and queued in build order', () async {
    final started = <String>[];
    final gates = <String, Completer<ComicsResponse>>{};
    final scheduler = HomeRailRequestScheduler(
      maxConcurrent: 2,
      loader: (slug, {forceRefresh = false}) {
        started.add(slug);
        return (gates[slug] = Completer<ComicsResponse>()).future;
      },
    );

    final alpha = scheduler.load('alpha');
    final beta = scheduler.load('beta');
    final gamma = scheduler.load('gamma');

    expect(started, ['alpha', 'beta']);

    gates['alpha']!.complete(_emptyResponse());
    await alpha;
    await Future<void>.delayed(Duration.zero);

    expect(started, ['alpha', 'beta', 'gamma']);

    gates['beta']!.complete(_emptyResponse());
    gates['gamma']!.complete(_emptyResponse());
    await Future.wait([beta, gamma]);
  });

  test('duplicate in-flight home rails share one request', () async {
    var calls = 0;
    final gate = Completer<ComicsResponse>();
    final scheduler = HomeRailRequestScheduler(
      loader: (slug, {forceRefresh = false}) {
        calls++;
        return gate.future;
      },
    );

    final first = scheduler.load('alpha');
    final second = scheduler.load('alpha');

    expect(identical(first, second), isTrue);
    expect(calls, 1);

    gate.complete(_emptyResponse());
    await Future.wait([first, second]);
  });
}
