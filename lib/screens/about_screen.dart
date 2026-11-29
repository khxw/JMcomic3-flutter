import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/commons.dart';
import 'package:jmcomic3/configs/versions.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/app_back_button.dart';
import 'package:jmcomic3/screens/components/app_icon.dart';
import 'package:jmcomic3/screens/components/badge.dart';
import 'package:jmcomic3/screens/components/right_click_pop.dart';
import 'package:jmcomic3/screens/open_source_license_screen.dart';
import 'package:jmcomic3/screens/update_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({Key? key}) : super(key: key);

  static const _projectUrl = 'https://github.com/khxw/JMcomic3-flutter';
  static const _upstreamUrl =
      'https://github.com/MrYu-JMComic/JMcomic3-flutter';
  static const _imageSearchServiceUrl = 'https://soutubot.moe/';

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: _buildScreen(context), context: context);
  }

  Widget _buildScreen(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      key: const ValueKey('about-page'),
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(context.l10n.about),
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AboutHeader(version: currentVersion()),
                  const SizedBox(height: 22),
                  const _AboutSectionTitle(
                    key: ValueKey('about-projects-section'),
                    icon: Icons.route_outlined,
                    titleZh: '项目与支持',
                    titleEn: 'Project and support',
                    subtitleZh: '查看源码、提交反馈与关注上游项目',
                    subtitleEn: 'Source, feedback, and the upstream project',
                  ),
                  const SizedBox(height: 12),
                  _AboutCardGrid(
                    children: [
                      _AboutActionCard(
                        key: const ValueKey('about-project-link'),
                        icon: Icons.code_rounded,
                        title: context.l10n.tr(
                          '项目主页',
                          en: 'Project homepage',
                        ),
                        subtitle: _projectUrl,
                        trailing: Icons.open_in_new_rounded,
                        onTap: () => openUrl(_projectUrl),
                      ),
                      _AboutActionCard(
                        key: const ValueKey('about-upstream-repository'),
                        icon: Icons.account_tree_outlined,
                        title: context.l10n.tr(
                          '上游作者仓库',
                          en: 'Upstream repository',
                        ),
                        subtitle: _upstreamUrl,
                        trailing: Icons.open_in_new_rounded,
                        onTap: () => openUrl(_upstreamUrl),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const _AboutSectionTitle(
                    key: ValueKey('about-resources-section'),
                    icon: Icons.tune_rounded,
                    titleZh: '应用信息',
                    titleEn: 'App information',
                    subtitleZh: '版本、许可与第三方数据处理',
                    subtitleEn: 'Version, licenses, and third-party processing',
                  ),
                  const SizedBox(height: 12),
                  _AboutCardGrid(
                    children: [
                      _AboutActionCard(
                        key: const ValueKey('about-update-entry'),
                        icon: Icons.system_update_alt_rounded,
                        title: context.l10n.tr(
                          '检查更新',
                          en: 'Check for updates',
                        ),
                        subtitle: context.l10n.tr(
                          '查看版本状态和更新日志',
                          en: 'View version status and release notes',
                        ),
                        trailing: Icons.chevron_right_rounded,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const UpdateScreen(),
                            ),
                          );
                        },
                      ),
                      _AboutActionCard(
                        key: const ValueKey('about-license-entry'),
                        icon: Icons.policy_outlined,
                        title: context.l10n.tr(
                          '开源许可',
                          en: 'Open-source licenses',
                        ),
                        subtitle: context.l10n.tr(
                          '查看应用和第三方组件许可证',
                          en: 'View app and third-party component licenses',
                        ),
                        trailing: Icons.chevron_right_rounded,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const OpenSourceLicenseScreen(),
                            ),
                          );
                        },
                      ),
                      _AboutActionCard(
                        key: const ValueKey('about-third-party-service'),
                        icon: Icons.cloud_upload_outlined,
                        title: context.l10n.tr(
                          '第三方服务与数据处理',
                          en: 'Third-party service and data processing',
                        ),
                        subtitle: context.l10n.tr(
                          '以图搜漫会将所选图片发送至 soutubot.moe',
                          en: 'Image search sends the selected image to soutubot.moe',
                        ),
                        trailing: Icons.open_in_new_rounded,
                        onTap: () => openUrl(_imageSearchServiceUrl),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    key: const ValueKey('about-disclaimer'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer.withValues(alpha: .38),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: .42),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: scheme.surface.withValues(alpha: .66),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.verified_user_outlined,
                            size: 20,
                            color: scheme.secondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.tr(
                                  '非官方修改分支',
                                  en: 'Unofficial modified fork',
                                ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                context.l10n.tr(
                                  '本应用与上游项目维护者无隶属关系，'
                                  '请仅从项目发布页获取安装包。',
                                  en: 'This app is not affiliated with the '
                                      'upstream maintainers. Get packages only '
                                      'from the project releases page.',
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                            ],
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
    );
  }
}

class _AboutHeader extends StatelessWidget {
  final String version;

  const _AboutHeader({required this.version});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const icon = AppIcon(size: 70, borderRadius: 19);
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stacked = constraints.maxWidth < 430 || textScale >= 1.45;
        final details = Column(
          crossAxisAlignment:
              stacked ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Text(
              'JMComic3 Mod',
              key: const ValueKey('about-app-title'),
              textAlign: stacked ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.tr(
                'Flutter + Rust 漫画阅读与管理客户端',
                en: 'Flutter + Rust comic reader and manager',
              ),
              key: const ValueKey('about-app-subtitle'),
              textAlign: stacked ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              key: const ValueKey('about-app-badges'),
              alignment: stacked ? WrapAlignment.center : WrapAlignment.start,
              spacing: 8,
              runSpacing: 7,
              children: [
                VersionBadged(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: .66),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      version,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Container(
                  key: const ValueKey('about-fork-badge'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: .46),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    context.l10n.tr('非官方修改版', en: 'Unofficial mod'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
        final content = stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(height: 14),
                  details,
                ],
              )
            : Row(
                children: [
                  icon,
                  const SizedBox(width: 17),
                  Expanded(child: details),
                ],
              );
        return ClipRRect(
          key: const ValueKey('about-app-info'),
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primaryContainer.withValues(alpha: .92),
                        scheme.tertiaryContainer.withValues(alpha: .62),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -34,
                top: -48,
                child: IgnorePointer(
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.surface.withValues(alpha: .14),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 72,
                bottom: -55,
                child: IgnorePointer(
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.primary.withValues(alpha: .08),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.all(19),
                  child: content,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AboutSectionTitle extends StatelessWidget {
  final IconData icon;
  final String titleZh;
  final String titleEn;
  final String subtitleZh;
  final String subtitleEn;

  const _AboutSectionTitle({
    required this.icon,
    required this.titleZh,
    required this.titleEn,
    required this.subtitleZh,
    required this.subtitleEn,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: scheme.primaryContainer.withValues(alpha: .68),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: scheme.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.tr(titleZh, en: titleEn),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                context.l10n.tr(subtitleZh, en: subtitleEn),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutCardGrid extends StatelessWidget {
  final List<Widget> children;

  const _AboutCardGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 640;
        if (!twoColumns) {
          return Column(
            children: [
              for (var index = 0; index < children.length; index++) ...[
                children[index],
                if (index != children.length - 1) const SizedBox(height: 10),
              ],
            ],
          );
        }
        final cardWidth = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var index = 0; index < children.length; index++)
              SizedBox(
                width: children.length.isOdd && index == children.length - 1
                    ? constraints.maxWidth
                    : cardWidth,
                child: children[index],
              ),
          ],
        );
      },
    );
  }
}

class _AboutActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final IconData trailing;
  final VoidCallback onTap;

  const _AboutActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: .46),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 92),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 21, color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  trailing,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
