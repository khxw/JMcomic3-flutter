import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

enum DohMode {
  off('off'),
  auto('auto'),
  strict('strict');

  final String id;

  const DohMode(this.id);

  static DohMode parse(Object? value) {
    return DohMode.values.firstWhere(
      (mode) => mode.id == '$value'.trim().toLowerCase(),
      orElse: () => DohMode.off,
    );
  }
}

enum DohProvider {
  alidns('alidns'),
  tencent('tencent'),
  cloudflare('cloudflare'),
  google('google'),
  custom('custom');

  final String id;

  const DohProvider(this.id);

  static DohProvider parse(Object? value) {
    return DohProvider.values.firstWhere(
      (provider) => provider.id == '$value'.trim().toLowerCase(),
      orElse: () => DohProvider.alidns,
    );
  }
}

class DohSettings {
  final DohMode mode;
  final DohProvider provider;
  final String customUrl;
  final String bootstrapIps;

  const DohSettings({
    this.mode = DohMode.off,
    this.provider = DohProvider.alidns,
    this.customUrl = '',
    this.bootstrapIps = '',
  });

  factory DohSettings.fromJson(Map<String, dynamic> json) {
    final rawIps = json['bootstrap_ips'];
    final ips = rawIps is Iterable
        ? rawIps.map((value) => '$value').join(',')
        : '${rawIps ?? ''}';
    return DohSettings(
      mode: DohMode.parse(json['mode']),
      provider: DohProvider.parse(json['provider']),
      customUrl: '${json['url'] ?? ''}',
      bootstrapIps: ips,
    );
  }

  DohSettings copyWith({
    DohMode? mode,
    DohProvider? provider,
    String? customUrl,
    String? bootstrapIps,
  }) {
    return DohSettings(
      mode: mode ?? this.mode,
      provider: provider ?? this.provider,
      customUrl: customUrl ?? this.customUrl,
      bootstrapIps: bootstrapIps ?? this.bootstrapIps,
    );
  }
}

class DohRuntimeStatus {
  final String endpoint;
  final int? lastLatencyMs;
  final String? lastError;
  final bool fallbackUsed;

  const DohRuntimeStatus({
    this.endpoint = '',
    this.lastLatencyMs,
    this.lastError,
    this.fallbackUsed = false,
  });

  factory DohRuntimeStatus.fromJson(Map<String, dynamic> json) {
    return DohRuntimeStatus(
      endpoint: '${json['endpoint'] ?? ''}',
      lastLatencyMs: (json['last_latency_ms'] as num?)?.toInt(),
      lastError: '${json['last_error'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['last_error']}'.trim(),
      fallbackUsed: json['fallback_used'] == true,
    );
  }
}

class DohTestResult {
  final bool ok;
  final String stage;
  final int? latencyMs;
  final List<String> addresses;
  final String message;

  const DohTestResult({
    required this.ok,
    required this.stage,
    this.latencyMs,
    this.addresses = const [],
    this.message = '',
  });

  factory DohTestResult.fromJson(Map<String, dynamic> json) {
    return DohTestResult(
      ok: json['ok'] == true,
      stage: '${json['stage'] ?? 'unknown'}',
      latencyMs: (json['latency_ms'] as num?)?.toInt(),
      addresses: List<dynamic>.from(json['addresses'] ?? const [])
          .map((value) => '$value')
          .toList(growable: false),
      message: '${json['message'] ?? ''}',
    );
  }
}

DohSettings _currentDohSettings = const DohSettings();
DohRuntimeStatus _currentDohStatus = const DohRuntimeStatus();

DohSettings get currentDohSettings => _currentDohSettings;
DohRuntimeStatus get currentDohStatus => _currentDohStatus;

Future<String?> initDoh() async {
  try {
    applyDohResponse(await methods.getDohConfig());
  } catch (_) {
    _currentDohSettings = const DohSettings();
    _currentDohStatus = const DohRuntimeStatus();
  }
  return null;
}

void applyDohResponse(Map<String, dynamic> response) {
  final config = response['config'];
  final status = response['status'];
  if (config is Map) {
    _currentDohSettings =
        DohSettings.fromJson(Map<String, dynamic>.from(config));
  }
  if (status is Map) {
    _currentDohStatus =
        DohRuntimeStatus.fromJson(Map<String, dynamic>.from(status));
  }
}

String dohModeLabel(BuildContext context, DohMode mode) {
  switch (mode) {
    case DohMode.off:
      return context.l10n.tr('关闭', en: 'Off');
    case DohMode.auto:
      return context.l10n.tr('自动', en: 'Automatic');
    case DohMode.strict:
      return context.l10n.tr('仅 DoH', en: 'DoH only');
  }
}

String dohProviderLabel(BuildContext context, DohProvider provider) {
  switch (provider) {
    case DohProvider.alidns:
      return context.l10n.tr('阿里 DoH', en: 'AliDNS');
    case DohProvider.tencent:
      return context.l10n.tr('腾讯 DoH', en: 'Tencent DoH');
    case DohProvider.cloudflare:
      return 'Cloudflare';
    case DohProvider.google:
      return 'Google';
    case DohProvider.custom:
      return context.l10n.tr('自定义', en: 'Custom');
  }
}
