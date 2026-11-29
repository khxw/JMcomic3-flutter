import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/host_probe.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

class HostPingResult {
  final int coldMilliseconds;
  final int bestMilliseconds;
  final int samples;

  const HostPingResult({
    required this.coldMilliseconds,
    required this.bestMilliseconds,
    required this.samples,
  });
}

class HostPingFailure {
  final String stage;
  final int? httpStatus;
  final int elapsedMilliseconds;
  final String message;

  const HostPingFailure({
    required this.stage,
    required this.elapsedMilliseconds,
    this.httpStatus,
    this.message = '',
  });

  factory HostPingFailure.fromProbe(HostProbeResponse probe) {
    return HostPingFailure(
      stage: probe.stage,
      elapsedMilliseconds: probe.milliseconds,
      httpStatus: probe.httpStatus,
      message: probe.message,
    );
  }
}

class HostPingMeasurement {
  final HostPingResult? result;
  final HostPingFailure? failure;

  const HostPingMeasurement._({this.result, this.failure});

  factory HostPingMeasurement.success(HostPingResult result) {
    return HostPingMeasurement._(result: result);
  }

  factory HostPingMeasurement.failed(HostPingFailure failure) {
    return HostPingMeasurement._(failure: failure);
  }
}

class HostLatencyProbe {
  final String host;
  final int milliseconds;

  const HostLatencyProbe({
    required this.host,
    required this.milliseconds,
  });
}

Future<HostLatencyProbe?> selectFastestHost(
  Iterable<String> hosts,
  Future<int> Function(String host, Duration timeout) ping, {
  Duration timeout = const Duration(milliseconds: 1800),
  bool returnOnFirstSuccess = false,
}) async {
  final candidates = <String>[];
  final seen = <String>{};
  for (final host in hosts) {
    final normalized = host.trim();
    if (normalized.isNotEmpty && seen.add(normalized.toLowerCase())) {
      candidates.add(normalized);
    }
  }
  if (candidates.isEmpty) return null;

  if (returnOnFirstSuccess) {
    final completer = Completer<HostLatencyProbe?>();
    var pending = candidates.length;
    for (final host in candidates) {
      unawaited(() async {
        HostLatencyProbe? result;
        try {
          final milliseconds = await ping(host, timeout)
              .timeout(timeout + const Duration(milliseconds: 150));
          if (milliseconds > 0) {
            result = HostLatencyProbe(
              host: host,
              milliseconds: milliseconds,
            );
          }
        } catch (_) {
          // Another route may still answer before the timeout.
        }
        if (result != null && !completer.isCompleted) {
          completer.complete(result);
          return;
        }
        pending--;
        if (pending == 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      }());
    }
    return completer.future;
  }

  final results = await Future.wait(candidates.map((host) async {
    try {
      final milliseconds = await ping(host, timeout)
          .timeout(timeout + const Duration(milliseconds: 150));
      if (milliseconds <= 0) return null;
      return HostLatencyProbe(host: host, milliseconds: milliseconds);
    } catch (_) {
      return null;
    }
  }));
  final available = results.whereType<HostLatencyProbe>().toList();
  if (available.isEmpty) return null;
  available.sort((left, right) {
    final latency = left.milliseconds.compareTo(right.milliseconds);
    if (latency != 0) return latency;
    return left.host.toLowerCase().compareTo(right.host.toLowerCase());
  });
  return available.first;
}

Future<HostLatencyProbe?> selectStartupHost(
  Iterable<String> hosts,
  Future<int> Function(String host, Duration timeout) ping, {
  required Iterable<String> preferredHosts,
  Duration fastTimeout = const Duration(milliseconds: 800),
  Duration fallbackTimeout = const Duration(seconds: 3),
  Duration slowFallbackTimeout = const Duration(seconds: 3),
}) async {
  final fastest = await selectFastestHost(
    hosts,
    ping,
    timeout: fastTimeout,
  );
  if (fastest != null) return fastest;
  final preferred = await selectFastestHost(
    preferredHosts,
    ping,
    timeout: fallbackTimeout,
  );
  if (preferred != null) return preferred;
  return selectFastestHost(
    hosts,
    ping,
    timeout: slowFallbackTimeout,
    returnOnFirstSuccess: true,
  );
}

/// The first request creates DNS/TCP/TLS state; the second measures the route
/// after that cold-start cost has been paid.
Future<HostPingResult> measureHostPing(
  Future<int> Function() request,
) async {
  final cold = await request();
  if (cold <= 0) {
    throw StateError('invalid ping result');
  }
  var best = cold;
  var samples = 1;
  try {
    final warm = await request();
    if (warm > 0) {
      best = math.min(best, warm);
      samples++;
    }
  } catch (_) {
    // Keep the successful cold sample when the warm-up retry fails.
  }
  return HostPingResult(
    coldMilliseconds: cold,
    bestMilliseconds: best,
    samples: samples,
  );
}

Future<HostPingMeasurement> measureHostPingDetailed(
  Future<HostProbeResponse> Function() request,
) async {
  HostProbeResponse cold;
  try {
    cold = await request();
  } catch (error) {
    return HostPingMeasurement.failed(HostPingFailure(
      stage: 'unknown',
      elapsedMilliseconds: 0,
      message: '$error',
    ));
  }
  if (!cold.ok) {
    return HostPingMeasurement.failed(HostPingFailure.fromProbe(cold));
  }
  var best = cold.milliseconds;
  var samples = 1;
  try {
    final warm = await request();
    if (warm.ok && warm.milliseconds > 0) {
      best = math.min(best, warm.milliseconds);
      samples++;
    }
  } catch (_) {
    // Keep the successful cold sample when the warm-up retry fails.
  }
  return HostPingMeasurement.success(HostPingResult(
    coldMilliseconds: cold.milliseconds,
    bestMilliseconds: best,
    samples: samples,
  ));
}

String formatPingDuration(int milliseconds) {
  if (milliseconds < 1000) {
    return '$milliseconds ms';
  }
  final seconds = milliseconds / 1000;
  return '${seconds.toStringAsFixed(seconds < 10 ? 1 : 0)} s';
}

class NetworkPingStatus extends StatelessWidget {
  final HostPingResult? result;
  final HostPingFailure? failure;
  final bool loading;
  final bool failed;

  const NetworkPingStatus.loading({Key? key})
      : result = null,
        failure = null,
        loading = true,
        failed = false,
        super(key: key);

  const NetworkPingStatus.failed({Key? key, this.failure})
      : result = null,
        loading = false,
        failed = true,
        super(key: key);

  const NetworkPingStatus.result(this.result, {Key? key})
      : loading = false,
        failure = null,
        failed = false,
        super(key: key);

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 10,
            height: 10,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          ),
          const SizedBox(width: 5),
          Text(context.l10n.tr('测速中', en: 'Testing')),
        ],
      );
    }
    if (failed || result == null) {
      final label = _failureLabel(context);
      return _status(
        context,
        label,
        Colors.red,
      );
    }

    final ping = result!;
    final color = ping.bestMilliseconds <= 200
        ? Colors.green
        : ping.bestMilliseconds <= 500
            ? Colors.amber
            : Colors.orange;
    return Tooltip(
      message: context.l10n.tr(
        '首次 ${formatPingDuration(ping.coldMilliseconds)}，'
        '热连接最快 ${formatPingDuration(ping.bestMilliseconds)}，'
        '共 ${ping.samples} 次',
        en: 'First ${formatPingDuration(ping.coldMilliseconds)}, '
            'best warm ${formatPingDuration(ping.bestMilliseconds)}, '
            '${ping.samples} sample(s)',
      ),
      child: _status(
        context,
        'HTTP ${formatPingDuration(ping.bestMilliseconds)}',
        color,
      ),
    );
  }

  String _failureLabel(BuildContext context) {
    final probe = failure;
    if (probe == null) {
      return context.l10n.tr('失败', en: 'Failed');
    }
    switch (probe.stage) {
      case 'dns':
        return context.l10n.tr('DNS 失败', en: 'DNS failed');
      case 'timeout':
        return context.l10n.tr('连接超时', en: 'Timed out');
      case 'tls':
        return context.l10n.tr('TLS 错误', en: 'TLS error');
      case 'http':
        if (probe.httpStatus != null) {
          return 'HTTP ${probe.httpStatus}';
        }
        return context.l10n.tr('HTTP 错误', en: 'HTTP error');
      case 'connect':
        return context.l10n.tr('连接失败', en: 'Connection failed');
      case 'response':
        return context.l10n.tr('响应异常', en: 'Invalid response');
      case 'invalid_host':
        return context.l10n.tr('地址无效', en: 'Invalid address');
      case 'network':
        return context.l10n.tr('网络错误', en: 'Network error');
      default:
        return context.l10n.tr('失败', en: 'Failed');
    }
  }

  Widget _status(BuildContext context, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('•', style: TextStyle(color: color)),
        const SizedBox(width: 4),
        Text(label),
      ],
    );
  }
}
