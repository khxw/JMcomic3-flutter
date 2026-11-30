import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/doh.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'components/app_back_button.dart';

Widget dohSetting() {
  return StatefulBuilder(
    builder: (context, setState) {
      final config = currentDohSettings;
      final provider = dohProviderLabel(context, config.provider);
      final mode = dohModeLabel(context, config.mode);
      return ListTile(
        key: const ValueKey('doh-setting'),
        leading: const Icon(Icons.enhanced_encryption_outlined),
        title: const Text('DoH'),
        subtitle: Text(
          config.mode == DohMode.off ? mode : '$mode · $provider',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const DohSettingsScreen(),
            ),
          );
          if (context.mounted) setState(() {});
        },
      );
    },
  );
}

class DohSettingsScreen extends StatefulWidget {
  const DohSettingsScreen({super.key});

  @override
  State<DohSettingsScreen> createState() => _DohSettingsScreenState();
}

class _DohSettingsScreenState extends State<DohSettingsScreen> {
  late DohMode _mode = currentDohSettings.mode;
  late DohProvider _provider = currentDohSettings.provider;
  late final TextEditingController _urlController =
      TextEditingController(text: currentDohSettings.customUrl);
  late final TextEditingController _bootstrapController =
      TextEditingController(text: currentDohSettings.bootstrapIps);
  bool _busy = false;
  String _error = '';
  DohTestResult? _testResult;

  @override
  void dispose() {
    _urlController.dispose();
    _bootstrapController.dispose();
    super.dispose();
  }

  Future<bool> _save({bool close = false}) async {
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
      applyDohResponse(response);
      if (!mounted) return false;
      setState(() => _busy = false);
      if (close && mounted) {
        Navigator.of(context).pop();
      }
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
    if (!await _save() || !mounted) return;
    setState(() {
      _busy = true;
      _error = '';
      _testResult = null;
    });
    try {
      final response = await methods.testDoh('www.example.com');
      if (!mounted) return;
      applyDohResponse(response);
      setState(() {
        _busy = false;
        _testResult = DohTestResult.fromJson(response);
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
    return Scaffold(
      key: const ValueKey('doh-settings-page'),
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('DoH'),
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        key: const ValueKey('doh-settings-list'),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Intentional non-const: the card reads mutable runtime status.
                  // ignore: prefer_const_constructors
                  _DohWorkingStatusCard(),
                  const SizedBox(height: 14),
                  _DohSection(
                    icon: Icons.shield_outlined,
                    title: context.l10n.tr('工作模式', en: 'Operating mode'),
                    subtitle: context.l10n.tr(
                      '选择 DoH 与系统 DNS 的关系',
                      en: 'Choose how DoH relates to system DNS',
                    ),
                    children: [
                      _DohModeOption(
                        key: const ValueKey('doh-mode-off'),
                        selected: _mode == DohMode.off,
                        icon: Icons.dns_outlined,
                        title: dohModeLabel(context, DohMode.off),
                        subtitle: context.l10n.tr(
                          '继续使用系统 DNS，不发送 DoH 查询。',
                          en: 'Continue using system DNS without DoH queries.',
                        ),
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                  _mode = DohMode.off;
                                  _testResult = null;
                                  _error = '';
                                }),
                      ),
                      _DohModeOption(
                        key: const ValueKey('doh-mode-auto'),
                        selected: _mode == DohMode.auto,
                        icon: Icons.security_rounded,
                        title: dohModeLabel(context, DohMode.auto),
                        subtitle: context.l10n.tr(
                          '优先使用 DoH；查询失败时回退系统 DNS。',
                          en: 'Prefer DoH and fall back to system DNS on failure.',
                        ),
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                  _mode = DohMode.auto;
                                  _testResult = null;
                                  _error = '';
                                }),
                      ),
                      _DohModeOption(
                        key: const ValueKey('doh-mode-strict'),
                        selected: _mode == DohMode.strict,
                        icon: Icons.lock_rounded,
                        title: dohModeLabel(context, DohMode.strict),
                        subtitle: context.l10n.tr(
                          '禁止回退明文 DNS；DoH 不可用时直接报错。',
                          en: 'Disable plaintext fallback and fail when DoH is unavailable.',
                        ),
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                  _mode = DohMode.strict;
                                  _testResult = null;
                                  _error = '';
                                }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _DohSection(
                    icon: Icons.cloud_queue_rounded,
                    title: context.l10n.tr('DoH 服务', en: 'DoH service'),
                    subtitle: context.l10n.tr(
                      '选择内置服务，或连接自己的 HTTPS DNS',
                      en: 'Use a built-in service or your own HTTPS DNS endpoint',
                    ),
                    children: [
                      _DohProviderOption(
                        key: const ValueKey('doh-provider-alidns'),
                        selected: _provider == DohProvider.alidns,
                        title: dohProviderLabel(context, DohProvider.alidns),
                        endpoint: 'https://dns.alidns.com/dns-query',
                        onTap: _dohProviderTap(DohProvider.alidns),
                      ),
                      _DohProviderOption(
                        key: const ValueKey('doh-provider-tencent'),
                        selected: _provider == DohProvider.tencent,
                        title: dohProviderLabel(context, DohProvider.tencent),
                        endpoint: 'https://doh.pub/dns-query',
                        onTap: _dohProviderTap(DohProvider.tencent),
                      ),
                      _DohProviderOption(
                        key: const ValueKey('doh-provider-cloudflare'),
                        selected: _provider == DohProvider.cloudflare,
                        title:
                            dohProviderLabel(context, DohProvider.cloudflare),
                        endpoint: 'https://cloudflare-dns.com/dns-query',
                        onTap: _dohProviderTap(DohProvider.cloudflare),
                      ),
                      _DohProviderOption(
                        key: const ValueKey('doh-provider-google'),
                        selected: _provider == DohProvider.google,
                        title: dohProviderLabel(context, DohProvider.google),
                        endpoint: 'https://dns.google/dns-query',
                        onTap: _dohProviderTap(DohProvider.google),
                      ),
                      _DohProviderOption(
                        key: const ValueKey('doh-provider-custom'),
                        selected: _provider == DohProvider.custom,
                        title: dohProviderLabel(context, DohProvider.custom),
                        endpoint: context.l10n.tr(
                          '使用自定义 HTTPS DoH 地址',
                          en: 'Use a custom HTTPS DoH endpoint',
                        ),
                        onTap: _dohProviderTap(DohProvider.custom),
                      ),
                      if (_provider == DohProvider.custom) ...[
                        const SizedBox(height: 12),
                        TextField(
                          key: const ValueKey('doh-custom-url'),
                          controller: _urlController,
                          enabled: !_busy,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: context.l10n.tr(
                              '自定义 DoH 地址',
                              en: 'Custom DoH URL',
                            ),
                            hintText: 'https://dns.example.com/dns-query',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const ValueKey('doh-bootstrap-ips'),
                          controller: _bootstrapController,
                          enabled: !_busy,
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
                    ],
                  ),
                  const SizedBox(height: 14),
                  _DohSection(
                    icon: Icons.network_ping_rounded,
                    title: context.l10n.tr('连接测试', en: 'Connection test'),
                    subtitle: context.l10n.tr(
                      '保存当前参数并解析 www.example.com',
                      en: 'Save current settings and resolve www.example.com',
                    ),
                    children: [
                      if (_testResult != null) ...[
                        _DohTestStatus(result: _testResult!),
                        const SizedBox(height: 10),
                      ],
                      if (_error.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error,
                          key: const ValueKey('doh-error'),
                          style: TextStyle(color: scheme.error),
                        ),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('doh-test'),
                        onPressed: _busy ? null : _test,
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          context.l10n.tr('测试连接', en: 'Test connection'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer.withValues(alpha: .35),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: .4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: scheme.tertiary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.l10n.tr(
                              'DoH 只加密 DNS 查询，不会隐藏 HTTPS 访问的目标域名和服务器地址。'
                              '启用 HTTP 代理时，目标域名可能由代理服务器解析。',
                              en: 'DoH encrypts DNS queries but does not hide the '
                                  'destination hostname and server address from '
                                  'HTTPS requests. With an HTTP proxy, destination '
                                  'domains may be resolved by the proxy.',
                            ),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      height: 1.45,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          key: const ValueKey('doh-save'),
          onPressed: _busy ? null : () => _save(close: true),
          icon: _busy
              ? const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(context.l10n.tr('保存设置', en: 'Save settings')),
        ),
      ),
    );
  }

  VoidCallback? _dohProviderTap(DohProvider provider) {
    if (_busy) return null;
    return () => setState(() {
          _provider = provider;
          _testResult = null;
          _error = '';
        });
  }
}

class _DohProviderOption extends StatelessWidget {
  final bool selected;
  final String title;
  final String endpoint;
  final VoidCallback? onTap;

  const _DohProviderOption({
    required this.selected,
    required this.title,
    required this.endpoint,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? scheme.primaryContainer.withValues(alpha: .46)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(
            color: selected
                ? scheme.primary.withValues(alpha: .55)
                : scheme.outlineVariant.withValues(alpha: .42),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 20,
                  color: selected ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        endpoint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DohWorkingStatusCard extends StatelessWidget {
  const _DohWorkingStatusCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = currentDohSettings;
    final status = currentDohStatus;
    final disabled = config.mode == DohMode.off;
    final hasError = status.lastError != null && status.lastError!.isNotEmpty;
    final fallback = status.fallbackUsed;
    final healthy = !disabled && !hasError && !fallback;
    final color = disabled
        ? scheme.onSurfaceVariant
        : hasError
            ? scheme.error
            : fallback
                ? scheme.tertiary
                : scheme.primary;
    final icon = disabled
        ? Icons.dns_outlined
        : hasError
            ? Icons.error_outline_rounded
            : fallback
                ? Icons.alt_route_rounded
                : Icons.shield_rounded;
    final badge = disabled
        ? context.l10n.tr('未启用', en: 'Disabled')
        : hasError
            ? context.l10n.tr('异常', en: 'Error')
            : fallback
                ? context.l10n.tr('已回退', en: 'Fallback')
                : context.l10n.tr('正常', en: 'Healthy');
    final detail = disabled
        ? context.l10n.tr('当前使用系统 DNS', en: 'Using system DNS')
        : status.lastLatencyMs != null
            ? context.l10n.tr(
                '最近查询 ${status.lastLatencyMs} ms',
                en: 'Last query ${status.lastLatencyMs} ms',
              )
            : context.l10n.tr(
                '已启用，等待首次查询',
                en: 'Enabled, waiting for the first query',
              );
    return Container(
      key: const ValueKey('doh-working-status'),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: scheme.surface.withValues(alpha: .72),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.l10n.tr('工作状态', en: 'Working status'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        badge,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${dohModeLabel(context, config.mode)} · '
                  '${dohProviderLabel(context, config.provider)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  status.endpoint.isEmpty
                      ? dohProviderLabel(context, config.provider)
                      : status.endpoint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  hasError ? status.lastError! : detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: hasError ? scheme.error : color,
                        fontWeight: healthy ? FontWeight.w600 : FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DohSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _DohSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: .42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: .58),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: scheme.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ...children,
        ],
      ),
    );
  }
}

class _DohModeOption extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _DohModeOption({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? scheme.primaryContainer.withValues(alpha: .48)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(
            color: selected
                ? scheme.primary.withValues(alpha: .58)
                : scheme.outlineVariant.withValues(alpha: .42),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
            child: Row(
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? scheme.primary : scheme.outline,
                ),
              ],
            ),
          ),
        ),
      ),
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
