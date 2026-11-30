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
    _applyDohResponse(await methods.getDohConfig());
  } catch (_) {
    _currentDohSettings = const DohSettings();
    _currentDohStatus = const DohRuntimeStatus();
  }
  return null;
}

void _applyDohResponse(Map<String, dynamic> response) {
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

Widget dohSetting() {
  return StatefulBuilder(
    builder: (context, setState) {
      final config = _currentDohSettings;
      final provider = dohProviderLabel(context, config.provider);
      final mode = dohModeLabel(context, config.mode);
      return ListTile(
        key: const ValueKey('doh-setting'),
        leading: const Icon(Icons.enhanced_encryption_outlined),
        title: Text(context.l10n.tr('安全 DNS（DoH）', en: 'Secure DNS (DoH)')),
        subtitle: Text(
          config.mode == DohMode.off
              ? mode
              : '$mode · $provider · ${_currentDohStatus.endpoint}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          await showDialog<void>(
            context: context,
            builder: (_) => const _DohSettingsDialog(),
          );
          if (context.mounted) setState(() {});
        },
      );
    },
  );
}

class _DohSettingsDialog extends StatefulWidget {
  const _DohSettingsDialog();

  @override
  State<_DohSettingsDialog> createState() => _DohSettingsDialogState();
}

class _DohSettingsDialogState extends State<_DohSettingsDialog> {
  late DohMode _mode = _currentDohSettings.mode;
  late DohProvider _provider = _currentDohSettings.provider;
  late final TextEditingController _urlController =
      TextEditingController(text: _currentDohSettings.customUrl);
  late final TextEditingController _bootstrapController =
      TextEditingController(text: _currentDohSettings.bootstrapIps);
  bool _busy = false;
  String _error = '';
  DohTestResult? _testResult;

  @override
  void dispose() {
    _urlController.dispose();
    _bootstrapController.dispose();
    super.dispose();
  }

  Future<bool> _save({bool close = true}) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final response = await methods.setDohConfig(
        mode: _mode.id,
        provider: _provider.id,
        url: _urlController.text,
        bootstrapIps: _bootstrapController.text,
      );
      _applyDohResponse(response);
      if (!mounted) return false;
      setState(() => _busy = false);
      if (close) Navigator.of(context).pop();
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _busy = false;
        _error = '$error';
      });
      return false;
    }
  }

  Future<void> _test() async {
    if (_mode == DohMode.off) {
      setState(() {
        _error = context.l10n.tr(
          '请先启用自动或仅 DoH 模式',
          en: 'Enable Automatic or DoH only first',
        );
      });
      return;
    }
    if (!await _save(close: false) || !mounted) return;
    setState(() {
      _busy = true;
      _error = '';
      _testResult = null;
    });
    try {
      final response = await methods.testDoh('www.example.com');
      if (!mounted) return;
      final result = DohTestResult.fromJson(response);
      setState(() {
        _busy = false;
        _testResult = result;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final custom = _provider == DohProvider.custom;
    return AlertDialog(
      title: Text(context.l10n.tr('安全 DNS（DoH）', en: 'Secure DNS (DoH)')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<DohMode>(
                segments: [
                  ButtonSegment(
                    value: DohMode.off,
                    label: Text(dohModeLabel(context, DohMode.off)),
                  ),
                  ButtonSegment(
                    value: DohMode.auto,
                    label: Text(dohModeLabel(context, DohMode.auto)),
                  ),
                  ButtonSegment(
                    value: DohMode.strict,
                    label: Text(dohModeLabel(context, DohMode.strict)),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _busy
                    ? null
                    : (selection) {
                        setState(() {
                          _mode = selection.first;
                          _testResult = null;
                          _error = '';
                        });
                      },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<DohProvider>(
                initialValue: _provider,
                decoration: InputDecoration(
                  labelText: context.l10n.tr('DoH 服务', en: 'DoH service'),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final provider in DohProvider.values)
                    DropdownMenuItem(
                      value: provider,
                      child: Text(dohProviderLabel(context, provider)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (provider) {
                        if (provider == null) return;
                        setState(() {
                          _provider = provider;
                          _testResult = null;
                          _error = '';
                        });
                      },
              ),
              if (custom) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _urlController,
                  enabled: !_busy,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText:
                        context.l10n.tr('自定义 DoH 地址', en: 'Custom DoH URL'),
                    hintText: 'https://dns.example.com/dns-query',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bootstrapController,
                  enabled: !_busy,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: context.l10n.tr(
                      '引导 IP（可选，逗号分隔）',
                      en: 'Bootstrap IPs (optional, comma-separated)',
                    ),
                    hintText: '1.1.1.1, 8.8.8.8',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  context.l10n.tr(
                    '自动模式在 DoH 失败时会回退系统 DNS；仅 DoH 模式不会回退。'
                    '启用 HTTP 代理时，目标域名可能由代理服务器解析。',
                    en: 'Automatic mode falls back to system DNS when DoH fails. '
                        'DoH only mode never falls back. With an HTTP proxy, '
                        'the proxy may resolve destination domains.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                ),
              ),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  _error,
                  style: TextStyle(color: scheme.error),
                ),
              ],
              if (_testResult != null) ...[
                const SizedBox(height: 10),
                _DohTestStatus(result: _testResult!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(context.l10n.tr('取消', en: 'Cancel')),
        ),
        TextButton(
          key: const ValueKey('doh-test'),
          onPressed: _busy ? null : _test,
          child: Text(context.l10n.tr('测试', en: 'Test')),
        ),
        FilledButton(
          key: const ValueKey('doh-save'),
          onPressed: _busy ? null : _save,
          child: Text(context.l10n.tr('保存', en: 'Save')),
        ),
      ],
    );
  }
}

class _DohTestStatus extends StatelessWidget {
  final DohTestResult result;

  const _DohTestStatus({required this.result});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = result.stage == 'system_fallback';
    final color = result.ok
        ? fallback
            ? scheme.tertiary
            : scheme.primary
        : scheme.error;
    final text = result.ok
        ? fallback
            ? context.l10n.tr(
                'DoH 不可用，已回退系统 DNS · ${result.latencyMs ?? 0} ms',
                en: 'DoH unavailable; using system DNS · ${result.latencyMs ?? 0} ms',
              )
            : context.l10n.tr(
                'DoH 正常 · ${result.latencyMs ?? 0} ms · ${result.addresses.length} 个地址',
                en: 'DoH healthy · ${result.latencyMs ?? 0} ms · ${result.addresses.length} address(es)',
              )
        : context.l10n.tr(
            'DoH 测试失败（${result.stage}）',
            en: 'DoH test failed (${result.stage})',
          );
    return Row(
      key: const ValueKey('doh-test-result'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          result.ok ? Icons.check_circle_outline : Icons.error_outline,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            result.message.isEmpty ? text : '$text\n${result.message}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                ),
          ),
        ),
      ],
    );
  }
}
