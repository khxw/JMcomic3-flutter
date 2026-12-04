import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/update_screen.dart';
import 'package:jmcomic3/screens/comments_screen.dart';
import 'package:jmcomic3/screens/components/avatar.dart';
import 'package:jmcomic3/screens/pro_oh_screen.dart';
import 'package:jmcomic3/screens/pro_screen.dart';
import 'package:jmcomic3/screens/components/recommend_links_panel.dart';
import 'package:jmcomic3/screens/settings_screen.dart';
import 'package:jmcomic3/screens/view_log_screen.dart';

import '../basic/commons.dart';
import '../basic/platform.dart';
import '../configs/daily_sign.dart';
import '../configs/is_pro.dart';
import 'components/badge.dart';
import 'components/glass_ui.dart';
import 'downloads_screen.dart';
import 'favorites_screen.dart';

class UserScreen extends StatefulWidget {
  const UserScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen>
    with AutomaticKeepAliveClientMixin {
  bool _loggingOut = false;
  bool _accountRefreshInFlight = false;
  bool _profileActive = false;
  int? _dailySignAccountUid;
  DateTime? _lastManualRefreshAt;

  static const _manualRefreshCooldown = Duration(seconds: 30);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    loginEvent.subscribe(_loginChanged);
    proEvent.subscribe(_setState);
    dailySignEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.of(context);
    if (active && !_profileActive) {
      _profileActive = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_profileActive) return;
        unawaited(refreshDailySignStatus());
      });
    } else if (!active) {
      _profileActive = false;
    }
  }

  @override
  void dispose() {
    loginEvent.unsubscribe(_loginChanged);
    proEvent.unsubscribe(_setState);
    dailySignEvent.unsubscribe(_setState);
    super.dispose();
  }

  Future<bool> _refreshAccountInfo() async {
    if (!mounted ||
        !_profileActive ||
        ModalRoute.of(context)?.isCurrent == false ||
        loginStatus != LoginStatus.loginSuccess ||
        _accountRefreshInFlight) {
      return false;
    }
    _accountRefreshInFlight = true;
    try {
      final refreshed = await refreshSelfInfo();
      await refreshDailySignStatus();
      return refreshed;
    } finally {
      _accountRefreshInFlight = false;
    }
  }

  Future<void> _pullToRefresh() async {
    if (loginStatus != LoginStatus.loginSuccess) {
      await refreshDailySignStatus();
      return;
    }
    final now = DateTime.now();
    final lastRefresh = _lastManualRefreshAt;
    if (lastRefresh != null &&
        now.difference(lastRefresh) < _manualRefreshCooldown) {
      if (mounted) {
        defaultToast(
          context,
          context.l10n.tr(
            '刷新过于频繁，请稍后再试',
            en: 'Refreshing too often. Try again shortly.',
          ),
        );
      }
      return;
    }
    if (_accountRefreshInFlight) return;
    _lastManualRefreshAt = now;
    final refreshed = await _refreshAccountInfo();
    if (!refreshed && mounted) {
      defaultToast(
        context,
        context.l10n.tr('账号资料刷新失败', en: 'Could not refresh profile'),
      );
    }
  }

  void _loginChanged(_) {
    _setState(null);
    final accountUid =
        loginStatus == LoginStatus.loginSuccess ? selfInfo.uid : null;
    if (accountUid != _dailySignAccountUid) {
      _dailySignAccountUid = accountUid;
      resetDailySignStatus();
      if (accountUid != null) {
        unawaited(refreshDailySignStatus());
      }
    }
  }

  void _setState(_) {
    if (mounted) {
      setState(() {
        if (loginStatus != LoginStatus.loginSuccess) {
          _loggingOut = false;
        }
      });
    }
  }

  Future<void> _logoutAccount() async {
    if (_loggingOut) return;
    final confirmed = await confirmDialog(
      context,
      context.l10n.tr('退出账号', en: 'Log out'),
      context.l10n.tr(
        '退出后将切换到游客模式，收藏、评论等账号功能会被隐藏。',
        en: 'You will switch to guest mode and account features will be hidden.',
      ),
    );
    if (!confirmed || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      await logoutAccount();
      await reloadIsPro();
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr('已退出账号', en: 'Logged out'),
      );
    } catch (_) {
      if (mounted) {
        defaultToast(
          context,
          context.l10n.tr('退出账号失败', en: 'Could not log out'),
        );
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final glass = theme.extension<AppGlassTheme>();
    return Scaffold(
      backgroundColor: glass?.enabled == true
          ? Colors.transparent
          : dark
              ? const Color(0xFF0F1319)
              : null,
      appBar: AppBar(
          title: Text(context.l10n.profile),
          titleTextStyle:
              Theme.of(context).appBarTheme.titleTextStyle?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
          actions: [_buildProfileActions()]),
      body: SafeArea(
        child: RefreshIndicator(
          key: const ValueKey('profile-refresh-indicator'),
          onRefresh: _pullToRefresh,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 840;
              final spacing = constraints.maxWidth >= 600 ? 24.0 : 16.0;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.all(spacing),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 5, child: _buildCard()),
                                SizedBox(width: spacing),
                                Expanded(flex: 6, child: _buildLibrary()),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildCard(),
                                SizedBox(height: spacing),
                                _buildLibrary(),
                              ],
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLibrary() {
    if (MediaQuery.sizeOf(context).width < 600) {
      return _buildMobileLibrary();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            context.l10n.tr('常用功能', en: 'Quick access'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 560;
            final width = twoColumns
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _buildFavorites(),
                _buildViewLog(),
                _buildDownloads(),
                _buildComments(),
              ].map((child) => SizedBox(width: width, child: child)).toList(),
            );
          },
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: RecommendLinksPanel(
            padding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLibrary() {
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('profile-library-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Text(
            context.l10n.tr('常用功能', en: 'Quick access'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final twoColumns = constraints.maxWidth >= 300 && textScale <= 1.2;
            final tileWidth = twoColumns
                ? (constraints.maxWidth - 10) / 2
                : constraints.maxWidth;
            final actions = [
              _buildMobileLibraryAction(
                key: const ValueKey('profile-library-favorites'),
                icon: Icons.favorite_rounded,
                title: context.l10n.favorites,
                subtitle: context.l10n.tr(
                  '收藏与整理作品',
                  en: 'Saved comics',
                ),
                onTap: _openFavorites,
              ),
              _buildMobileLibraryAction(
                key: const ValueKey('profile-library-history'),
                icon: Icons.history_rounded,
                title: context.l10n.viewHistory,
                subtitle: context.l10n.tr(
                  '继续上次阅读',
                  en: 'Continue reading',
                ),
                onTap: _openViewLog,
              ),
              _buildMobileLibraryAction(
                key: const ValueKey('profile-library-downloads'),
                icon: Icons.download_rounded,
                title: context.l10n.downloadList,
                subtitle: context.l10n.tr(
                  '离线内容与任务',
                  en: 'Offline and tasks',
                ),
                onTap: _openDownloads,
              ),
              _buildMobileLibraryAction(
                key: const ValueKey('profile-library-comments'),
                icon: Icons.forum_rounded,
                title: context.l10n.comments,
                subtitle: context.l10n.tr(
                  '我的留言与讨论',
                  en: 'My comments',
                ),
                onTap: _openComments,
              ),
            ];
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final action in actions)
                  SizedBox(width: tileWidth, child: action),
              ],
            );
          },
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: RecommendLinksPanel(
            padding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLibraryAction({
    required Key key,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      key: key,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: .48),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 108),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color:
                          colors.surfaceContainerHighest.withValues(alpha: .7),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      color: colors.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color get _cardColor => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF17272E)
      : Theme.of(context).colorScheme.surfaceContainerLow;

  Color get _cardBorderColor => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF243940)
      : Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .6);

  Widget _buildAccountPrompt({
    required IconData icon,
    required String title,
    required Widget action,
    String? subtitle,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: .1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: theme.colorScheme.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: action),
      ],
    );
  }

  Widget _buildCard() {
    final glass = Theme.of(context).extension<AppGlassTheme>();
    final glassEnabled = glass?.enabled == true;
    late Widget child;
    switch (loginStatus) {
      case LoginStatus.notSet:
        child = _buildAccountPrompt(
          icon: Icons.account_circle_outlined,
          title: context.l10n.account,
          action: _buildLoginButton(context.l10n.loginRegister),
        );
        break;
      case LoginStatus.logging:
        child = _buildLoginLoading();
        break;
      case LoginStatus.loginSuccess:
        child = _buildSelfInfoCard();
        break;
      case LoginStatus.guest:
        child = _buildGuestCard();
        break;
      case LoginStatus.loginField:
        child = _buildAccountPrompt(
          icon: Icons.error_outline,
          title: context.l10n.loginFailed,
          action: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildLoginButton(context.l10n.login),
              _buildLoginErrorButton(),
            ],
          ),
        );
        break;
    }
    return GlassSurface(
      key: const ValueKey('profile-account-card'),
      padding: const EdgeInsets.all(12),
      borderRadius: BorderRadius.circular(21),
      color: glassEnabled ? null : _cardColor,
      gradient: glassEnabled
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF183640)
                    : Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: .42),
                _cardColor,
                Theme.of(context)
                    .colorScheme
                    .tertiaryContainer
                    .withValues(alpha: .16),
              ],
              stops: const [0, .58, 1],
            ),
      border: glassEnabled ? null : Border.all(color: _cardBorderColor),
      boxShadow: glassEnabled
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: .12),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
      child: child,
    );
  }

  Widget _buildLoginButton(String title) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      ),
      onPressed: () async {
        await loginDialog(context);
      },
      icon: const Icon(Icons.login, size: 18),
      label: Text(title, textAlign: TextAlign.center),
    );
  }

  Widget _buildLoginLoading() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(context.l10n.loggingIn)),
        ],
      ),
    );
  }

  Widget _buildLoginErrorButton() {
    return OutlinedButton.icon(
      onPressed: () async {
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(context.l10n.loginFailed),
              content: SelectableText(loginMessage),
              actions: [
                MaterialButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(context.l10n.confirm),
                ),
              ],
            );
          },
        );
      },
      icon: const Icon(Icons.error_outline, size: 18),
      label: Text(context.l10n.viewError),
    );
  }

  Widget _buildSelfInfoCard() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? const Color(0xFF28D1DC) : colors.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final signAtRight = constraints.maxWidth / textScale >= 300;
            final stackedIdentity = constraints.maxWidth / textScale < 200;
            final accountName = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selfInfo.username,
                  key: const ValueKey('profile-username'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'UID ${selfInfo.uid}',
                  key: const ValueKey('profile-uid'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  key: const ValueKey('profile-level-row'),
                  spacing: 7,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildIdentityBadge(
                      'Lv.${selfInfo.level}',
                      foreground: accent,
                      background: accent.withValues(alpha: .12),
                    ),
                    if (selfInfo.levelName.trim().isNotEmpty)
                      _buildIdentityBadge(
                        selfInfo.levelName,
                        foreground: dark
                            ? const Color(0xFFE1C668)
                            : colors.onTertiaryContainer,
                        background: dark
                            ? const Color(0xFF3C392B)
                            : colors.tertiaryContainer,
                      ),
                  ],
                ),
              ],
            );
            final identity = stackedIdentity
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Avatar(selfInfo.photo, size: 42),
                      const SizedBox(height: 8),
                      accountName,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Avatar(selfInfo.photo, size: 42),
                      const SizedBox(width: 10),
                      Expanded(child: accountName),
                    ],
                  );
            return signAtRight
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: identity),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 106),
                        child: _buildDailySign(),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      identity,
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _buildDailySign(),
                      ),
                    ],
                  );
          },
        ),
        _buildProfileDivider(),
        LayoutBuilder(
          builder: (context, constraints) {
            // Keep large accessibility text readable instead of shrinking the
            // account's numbers to fit three narrow columns.
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final horizontal = constraints.maxWidth / textScale >= 260;
            final stats = [
              _buildProfileStat(
                label: context.l10n.experience,
                value: '${_formatExpPercent(selfInfo.expPercent)}%',
                progress: _experienceProgress,
                accent: accent,
              ),
              _buildProfileStat(
                label: context.l10n.coin,
                value: '${selfInfo.coin}',
              ),
              _buildProfileStat(
                label: context.l10n.badges,
                value: '${selfInfo.badges.length}',
              ),
            ];
            if (!horizontal) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < stats.length; index++) ...[
                    if (index != 0) const SizedBox(height: 14),
                    stats[index],
                  ],
                ],
              );
            }
            return Row(
              key: const ValueKey('profile-statistics-row'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < stats.length; index++) ...[
                  if (index != 0)
                    Container(
                      width: 1,
                      height: 36,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: colors.outlineVariant.withValues(alpha: .22),
                    ),
                  Expanded(child: stats[index]),
                ],
              ],
            );
          },
        ),
        _buildProfileDivider(),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const ValueKey('profile-logout-account'),
            onPressed: _loggingOut ? null : _logoutAccount,
            style: TextButton.styleFrom(
              foregroundColor: colors.error,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            ),
            icon: _loggingOut
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_rounded, size: 18),
            label: Text(
              _loggingOut
                  ? context.l10n.tr('正在退出', en: 'Logging out')
                  : context.l10n.tr('退出账号', en: 'Log out'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIdentityBadge(
    String value, {
    required Color foreground,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        value,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w400,
            ),
      ),
    );
  }

  Widget _buildDailySign() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final signed = dailySignStatus == DailySignStatus.signed;
    final checking = dailySignStatus == DailySignStatus.checking;
    final error = dailySignStatus == DailySignStatus.error;
    final statusColor = signed
        ? (theme.brightness == Brightness.dark
            ? const Color(0xFF5CD49A)
            : Colors.green.shade700)
        : error
            ? colors.error
            : colors.onSurfaceVariant;
    final label = signed
        ? dailySignStatusLabel(context)
        : checking
            ? context.l10n.signing
            : context.l10n.manualSign;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.tonal(
          key: const ValueKey('profile-daily-sign'),
          onPressed: checking || signed
              ? null
              : () async {
                  await signInDaily(context);
                },
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            backgroundColor: colors.onSurface.withValues(alpha: .05),
            disabledBackgroundColor: colors.onSurface.withValues(alpha: .05),
            foregroundColor: statusColor,
            disabledForegroundColor: statusColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                  signed
                      ? Icons.check
                      : checking
                          ? Icons.sync
                          : Icons.check_circle_outline,
                  size: 17),
              const SizedBox(width: 5),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          ),
        ),
        if (!signed) ...[
          const SizedBox(height: 4),
          Text(
            dailySignStatusLabel(context),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(color: statusColor),
          ),
        ],
      ],
    );
  }

  Widget _buildProfileDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Divider(
        height: 1,
        color:
            Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .22),
      ),
    );
  }

  double get _experienceProgress {
    final raw = selfInfo.expPercent;
    final normalized = raw <= 1 ? raw : raw / 100;
    return normalized.isNaN ? 0 : normalized.clamp(0.0, 1.0).toDouble();
  }

  Widget _buildProfileStat({
    required String label,
    required String value,
    double? progress,
    Color? accent,
  }) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (progress != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            minHeight: 2,
            borderRadius: BorderRadius.circular(1),
            color: accent,
            backgroundColor: theme.colorScheme.onSurface.withValues(alpha: .12),
          ),
        ],
      ],
    );
  }

  String _formatExpPercent(double value) {
    final normalized = value <= 1 ? value * 100 : value;
    final safe = normalized.isNaN ? 0.0 : normalized.clamp(0, 100).toDouble();
    if (safe >= 10) {
      return safe.toStringAsFixed(0);
    }
    return safe.toStringAsFixed(1);
  }

  Widget _buildGuestCard() {
    return _buildAccountPrompt(
      icon: Icons.explore_outlined,
      title: context.l10n.guestMode,
      subtitle: context.l10n.guestModeSubtitle,
      action: _buildLoginButton(context.l10n.login),
    );
  }

  Widget _buildLibraryAction({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(icon, color: colors.primary, size: 24),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right,
                  color: colors.onSurfaceVariant, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFavorites() {
    return _buildLibraryAction(
      icon: Icons.favorite_border,
      title: context.l10n.favorites,
      onTap: _openFavorites,
    );
  }

  Widget _buildViewLog() {
    return _buildLibraryAction(
      icon: Icons.history,
      title: context.l10n.viewHistory,
      onTap: _openViewLog,
    );
  }

  Widget _buildDownloads() {
    return _buildLibraryAction(
      icon: Icons.download_outlined,
      title: context.l10n.downloadList,
      onTap: _openDownloads,
    );
  }

  Widget _buildComments() {
    return _buildLibraryAction(
      icon: Icons.chat_bubble_outline,
      title: context.l10n.comments,
      onTap: _openComments,
    );
  }

  Future<void> _openFavorites() async {
    if (!await ensureJwtAccess(
          context,
          feature: context.l10n.featureFavoritesFolder,
        ) ||
        !mounted) {
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (BuildContext context) {
        return const FavoritesScreen();
      },
    ));
  }

  void _openViewLog() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (BuildContext context) {
        return const ViewLogScreen();
      },
    ));
  }

  void _openDownloads() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (BuildContext context) {
        return const DownloadsScreen();
      },
    ));
  }

  void _openComments() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (BuildContext context) {
        return const CommentsScreen();
      },
    ));
  }

  Widget _buildProfileActions() {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final children = <Widget>[
      _buildProfileActionButton(
        key: const ValueKey('profile-pro-entry'),
        tooltip: 'Pro',
        foregroundColor:
            hasProAccess ? scheme.tertiary : scheme.onSurfaceVariant,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  normalPlatform ? const ProScreen() : const ProOhScreen(),
            ),
          );
        },
        icon: Icon(
          hasProAccess
              ? Icons.offline_bolt_rounded
              : Icons.offline_bolt_outlined,
          size: 20,
        ),
      ),
      _buildProfileActionButton(
        key: const ValueKey('profile-settings-entry'),
        tooltip: context.l10n.settings,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SettingsScreen(),
            ),
          );
        },
        icon: const Icon(Icons.settings_rounded, size: 20),
      ),
      if (normalPlatform) _buildUpdateIcon(),
    ];
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 8),
      child: Container(
        key: const ValueKey('profile-app-actions'),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(
            alpha: dark ? .34 : .5,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: .55),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0) const SizedBox(width: 1),
              children[index],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProfileActionButton({
    required Key key,
    required String tooltip,
    required VoidCallback onPressed,
    required Widget icon,
    Color? foregroundColor,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: foregroundColor ?? scheme.onSurfaceVariant,
        fixedSize: const Size.square(38),
        minimumSize: const Size.square(38),
        maximumSize: const Size.square(38),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
      icon: icon,
    );
  }

  Widget _buildUpdateIcon() {
    return _buildProfileActionButton(
      key: const ValueKey('profile-update-entry'),
      tooltip: context.l10n.tr('更新', en: 'Updates'),
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const UpdateScreen(),
          ),
        );
      },
      icon: const VersionBadged(
        child: Icon(
          Icons.info_outline_rounded,
          size: 20,
        ),
      ),
    );
  }
}
