import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/commons.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/is_pro.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'components/app_back_button.dart';
import 'components/pro_center_ui.dart';
import 'components/right_click_pop.dart';

typedef _CheckoutSelection = ({
  JmPlusPlan plan,
  JmPlusPayMethod method,
});

class ProScreen extends StatefulWidget {
  const ProScreen({super.key});

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> with WidgetsBindingObserver {
  JmPlusPaymentInfo? _paymentInfo;
  bool _paymentLoading = true;
  String? _paymentError;
  bool _awaitingPaymentReturn = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    proEvent.subscribe(_onProEvent);
    unawaited(_loadInitial());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    proEvent.unsubscribe(_onProEvent);
    super.dispose();
  }

  void _onProEvent(_) {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingPaymentReturn) {
      _awaitingPaymentReturn = false;
      unawaited(_refreshAfterOfficialPayment());
    }
  }

  Future<void> _loadInitial() async {
    await Future.wait<void>([
      reloadIsPro(),
      _loadPaymentInfo(),
    ]);
  }

  Future<void> _loadPaymentInfo() async {
    if (!mounted) return;
    setState(() {
      _paymentLoading = true;
      _paymentError = null;
    });
    try {
      final info = await methods.paymentInfo();
      if (!mounted) return;
      setState(() {
        _paymentInfo = info;
        _paymentLoading = false;
      });
    } catch (error, stackTrace) {
      debugPrient('$error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _paymentError = _friendlyPaymentError(error);
        _paymentLoading = false;
      });
    }
  }

  Future<void> _refreshAfterOfficialPayment() async {
    try {
      await Future.wait<void>([
        reloadIsPro(rethrowError: true),
        _loadPaymentInfo(),
      ]);
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr(
          '已重新同步 JM Plus 状态',
          en: 'JM Plus status refreshed',
        ),
      );
    } catch (_) {
      // The page already exposes the latest status or payment error.
    }
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: _buildScreen(context), context: context);
  }

  Widget _buildScreen(BuildContext context) {
    final l10n = context.l10n;
    return ProCenterBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          leading: const AppBackButton(),
          title: Text(l10n.tr('发电中心', en: 'Support center')),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: RefreshIndicator(
                onRefresh: _refreshPage,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    ProCenterHeroCard(
                      username: _accountLabel(context),
                      active: isPro,
                      expiry: _heroExpiryLabel(context),
                    ),
                    const SizedBox(height: 14),
                    _statusCard(context),
                    const SizedBox(height: 12),
                    ProCenterSectionCard(
                      icon: Icons.sync_rounded,
                      title: l10n.tr(
                        '同步发电状态',
                        en: 'Refresh support status',
                      ),
                      subtitle: l10n.tr(
                        '重新读取官方账号的 JM Plus 状态',
                        en: 'Reload JM Plus status from the official account',
                      ),
                      trailing: _refreshing
                          ? const SizedBox.square(
                              dimension: 22,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : null,
                      onTap: _refreshing ? null : _refreshStatus,
                    ),
                    const SizedBox(height: 18),
                    _sectionHeading(
                      context,
                      l10n.tr('JM Plus 方案', en: 'JM Plus plans'),
                      l10n.tr(
                        '方案、价格与支付渠道均来自 JM 官方接口',
                        en: 'Plans, prices and payment channels come from JM',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _plansCard(context),
                    if ((_paymentInfo?.orders ?? const []).isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _sectionHeading(
                        context,
                        l10n.tr('最近订单', en: 'Recent orders'),
                        l10n.tr(
                          '仅显示 JM 官方返回的账号订单',
                          en: 'Orders returned by the official JM account',
                        ),
                      ),
                      const SizedBox(height: 10),
                      _ordersCard(context),
                    ],
                    const SizedBox(height: 12),
                    _officialPaymentNotice(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _accountLabel(BuildContext context) {
    if (!proLoggedIn) {
      return context.l10n.tr('未登录账号', en: 'Not signed in');
    }
    if (proUsername.trim().isNotEmpty) return proUsername;
    return proAccountUid > 0 ? 'UID $proAccountUid' : 'JM';
  }

  String _heroExpiryLabel(BuildContext context) {
    if (proStatusError != null && !isPro) {
      return context.l10n.tr(
        '官方状态同步失败',
        en: 'Official status unavailable',
      );
    }
    if (!proLoggedIn) {
      return context.l10n.tr(
        '登录后可查看有效期限',
        en: 'Sign in to view validity',
      );
    }
    if (isPro) {
      return proCenterExpiryLabel(isProEx, text: proExpireText);
    }
    if (proExpireText.trim().isNotEmpty) {
      return context.l10n.tr(
        '已到期：${proExpireText.trim()}',
        en: 'Expired: ${proExpireText.trim()}',
      );
    }
    return context.l10n.tr(
      '当前未开通 JM Plus',
      en: 'JM Plus is not active',
    );
  }

  Widget _statusCard(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final hasError = proStatusError != null;
    final statusLabel = hasError
        ? l10n.tr('无法确认', en: 'Unavailable')
        : !proLoggedIn
            ? l10n.tr('未登录', en: 'Signed out')
            : isPro
                ? l10n.tr('JM Plus 生效中', en: 'JM Plus active')
                : l10n.tr('未开通', en: 'Inactive');
    final statusColor = hasError
        ? scheme.error
        : isPro
            ? scheme.primary
            : !proLoggedIn
                ? scheme.tertiary
                : scheme.onSurfaceVariant;

    return ProCenterSectionCard(
      icon: Icons.verified_user_outlined,
      title: l10n.tr('账号权益状态', en: 'Account benefits'),
      trailing: _statusBadge(context, statusLabel, statusColor),
      child: Column(
        children: [
          ProCenterInfoRow(
            icon: Icons.person_outline_rounded,
            label: l10n.tr('当前账号', en: 'Account'),
            value: proLoggedIn
                ? proUsername.trim().isNotEmpty
                    ? proUsername
                    : 'UID $proAccountUid'
                : l10n.tr('请先登录', en: 'Sign in first'),
          ),
          const Divider(height: 1),
          ProCenterInfoRow(
            icon: Icons.block_rounded,
            label: l10n.tr('全站去广告', en: 'Ad-free access'),
            value: statusLabel,
            valueColor: statusColor,
          ),
          if (proExpireText.trim().isNotEmpty) ...[
            const Divider(height: 1),
            ProCenterInfoRow(
              icon: Icons.event_available_outlined,
              label: l10n.tr('官方有效期', en: 'Official validity'),
              value: proExpireText.trim(),
            ),
          ],
          if (hasError) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                proStatusError!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                      height: 1.4,
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusBadge(BuildContext context, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _sectionHeading(
    BuildContext context,
    String title,
    String subtitle,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _plansCard(BuildContext context) {
    final l10n = context.l10n;
    if (_paymentLoading && _paymentInfo == null) {
      return ProCenterSectionCard(
        icon: Icons.shopping_bag_outlined,
        title: l10n.tr('正在读取官方方案', en: 'Loading official plans'),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    if (_paymentError != null && _paymentInfo == null) {
      return ProCenterSectionCard(
        icon: Icons.cloud_off_rounded,
        title: l10n.tr('官方方案读取失败', en: 'Could not load plans'),
        subtitle: _paymentError,
        child: FilledButton.tonalIcon(
          onPressed: _loadPaymentInfo,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.tr('重试', en: 'Retry')),
        ),
      );
    }
    final plans = _paymentInfo?.plans ?? const <JmPlusPlan>[];
    if (plans.isEmpty) {
      return ProCenterSectionCard(
        icon: Icons.info_outline_rounded,
        title: l10n.tr('暂无可用方案', en: 'No plans available'),
        subtitle: l10n.tr(
          '请刷新后重试',
          en: 'Refresh and try again',
        ),
      );
    }
    return Column(
      children: [
        for (var index = 0; index < plans.length; index++) ...[
          _planCard(context, plans[index]),
          if (index != plans.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _planCard(BuildContext context, JmPlusPlan plan) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = _formatMoney(plan.total);
    final months = plan.months == 12
        ? context.l10n.tr('12 个月', en: '12 months')
        : context.l10n.tr(
            '${plan.months} 个月',
            en: '${plan.months} months',
          );
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _choosePaymentMethod(plan),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            plan.name.isNotEmpty ? plan.name : months,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (plan.popular) ...[
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              context.l10n.tr('热门', en: 'Popular'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      plan.features.isEmpty
                          ? months
                          : plan.features.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '¥$total',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ordersCard(BuildContext context) {
    final orders = _paymentInfo?.orders ?? const <JmPlusOrder>[];
    final visible = orders.take(3).toList(growable: false);
    return ProCenterSectionCard(
      icon: Icons.receipt_long_outlined,
      title: context.l10n.tr('官网订单记录', en: 'Official order history'),
      child: Column(
        children: [
          for (var index = 0; index < visible.length; index++) ...[
            ProCenterInfoRow(
              icon: Icons.payments_outlined,
              label: visible[index].methodName.isEmpty
                  ? context.l10n.tr('订单', en: 'Order')
                  : visible[index].methodName,
              value: [
                if (visible[index].name.isNotEmpty) visible[index].name,
                if (visible[index].amount.isNotEmpty)
                  '¥${visible[index].amount}',
                if (visible[index].statusText.isNotEmpty)
                  visible[index].statusText,
              ].join(' · '),
            ),
            if (index != visible.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  Widget _officialPaymentNotice(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: .76),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.open_in_browser_rounded,
            size: 19,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.l10n.tr(
                '支付会在 JM 官网完成，本应用不会读取或保存银行卡信息。返回应用后会自动重新同步状态。',
                en: 'Payment is completed on the official JM website. This app does not read or store card details, and refreshes your status when you return.',
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshStatus() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await reloadIsPro(rethrowError: true);
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr('状态已同步', en: 'Status refreshed'),
      );
    } catch (error, stackTrace) {
      debugPrient('$error\n$stackTrace');
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr(
          '同步失败，请检查登录状态或网络',
          en: 'Refresh failed; check your login or network',
        ),
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _refreshPage() async {
    await Future.wait<void>([
      reloadIsPro(),
      _loadPaymentInfo(),
    ]);
  }

  Future<void> _choosePaymentMethod(JmPlusPlan plan) async {
    final info = _paymentInfo;
    if (info == null) return;
    final selection = await showModalBottomSheet<_CheckoutSelection>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _JmPlusCheckoutSheet(
        plan: plan,
        payMethods: info.payMethods,
      ),
    );
    if (selection == null || !mounted) return;
    await _purchase(selection);
  }

  Future<void> _purchase(_CheckoutSelection selection) async {
    if (!proLoggedIn) {
      await ensureJwtAccess(
        context,
        feature: context.l10n.tr('JM Plus 官网支付', en: 'JM Plus payment'),
      );
      await reloadIsPro();
      if (!mounted) return;
      if (!proLoggedIn) {
        defaultToast(
          context,
          context.l10n.tr(
            '登录完成后请再次点击方案',
            en: 'Tap the plan again after signing in',
          ),
        );
        return;
      }
    }

    try {
      final checkout = await methods.paymentCheckout(
        selection.plan.key,
        selection.method.pid,
      );
      final uid = checkout.uid > 0 ? checkout.uid : proAccountUid;
      final url = resolveJmPlusCheckoutUrl(
        checkout.checkoutTemplate,
        key: selection.plan.key,
        pid: selection.method.pid,
        uid: uid,
      );
      final opened = await openUrl(url);
      if (!opened) {
        throw StateError('Unable to open the official payment page');
      }
      _awaitingPaymentReturn = true;
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr(
          '请在 JM 官网完成支付，返回后会自动同步',
          en: 'Complete payment on the official JM page; status refreshes when you return',
        ),
      );
    } catch (error, stackTrace) {
      debugPrient('$error\n$stackTrace');
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr(
          '无法创建官网支付链接',
          en: 'Could not create the official payment link',
        ),
      );
    }
  }
}

class _JmPlusCheckoutSheet extends StatefulWidget {
  final JmPlusPlan plan;
  final List<JmPlusPayMethod> payMethods;

  const _JmPlusCheckoutSheet({
    required this.plan,
    required this.payMethods,
  });

  @override
  State<_JmPlusCheckoutSheet> createState() => _JmPlusCheckoutSheetState();
}

class _JmPlusCheckoutSheetState extends State<_JmPlusCheckoutSheet> {
  int _selectedPid = 0;

  List<JmPlusPayMethod> get _availableMethods => widget.payMethods
      .where((method) => method.supports(widget.plan.total))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    final available = _availableMethods;
    if (available.isNotEmpty) {
      _selectedPid = available.first.pid;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final methods = _availableMethods;
    final selected = methods.where((method) => method.pid == _selectedPid);
    return Material(
      color: scheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          12,
          18,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.plan.name.isNotEmpty
                    ? widget.plan.name
                    : context.l10n.tr('JM Plus 方案', en: 'JM Plus plan'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '¥${_formatMoney(widget.plan.total)}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (widget.plan.features.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final feature in widget.plan.features)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            feature,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              Text(
                context.l10n.tr('支付方式', en: 'Payment method'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (methods.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    context.l10n.tr(
                      '当前金额没有可用的官方支付方式',
                      en: 'No official payment method supports this amount',
                    ),
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                )
              else
                for (final method in methods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: method.pid == _selectedPid
                          ? scheme.primaryContainer.withValues(alpha: .72)
                          : scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          setState(() => _selectedPid = method.pid);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                method.pid == _selectedPid
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  method.name.isNotEmpty
                                      ? method.name
                                      : method.type,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: methods.isEmpty || selected.isEmpty
                    ? null
                    : () {
                        Navigator.of(context).pop<_CheckoutSelection>((
                          plan: widget.plan,
                          method: selected.first,
                        ));
                      },
                icon: const Icon(Icons.open_in_browser_rounded),
                label: Text(
                  context.l10n.tr(
                    '前往 JM 官网支付',
                    en: 'Continue on the official JM site',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatMoney(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}

String _friendlyPaymentError(Object error) {
  final message = '$error'.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (message.length <= 180) return message;
  return '${message.substring(0, 180)}…';
}
