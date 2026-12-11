import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/android_display_mode.dart';
import 'package:jmcomic3/configs/app_font_size.dart';
import 'package:jmcomic3/configs/app_locale.dart';
import 'package:jmcomic3/configs/app_orientation.dart';
import 'package:jmcomic3/configs/categories_sort.dart';
import 'package:jmcomic3/configs/display_jmcode.dart';
import 'package:jmcomic3/configs/download_and_export_to.dart';
import 'package:jmcomic3/configs/export_rename.dart';
import 'package:jmcomic3/configs/ignore_upgrade_pop.dart';
import 'package:jmcomic3/configs/ignore_view_log.dart';
import 'package:jmcomic3/configs/is_pro.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/configs/local_bookshelf_backup.dart';
import 'package:jmcomic3/configs/network_api_host.dart';
import 'package:jmcomic3/configs/network_cdn_host.dart';
import 'package:jmcomic3/configs/no_animation.dart';
import 'package:jmcomic3/configs/proxy.dart';
import 'package:jmcomic3/configs/search_title_words.dart';
import 'package:jmcomic3/configs/super_resolution.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/configs/using_right_click_pop.dart';
import 'package:jmcomic3/configs/versions.dart';
import 'package:jmcomic3/configs/volume_key_control.dart';
import 'package:jmcomic3/configs/web_dav_password.dart';
import 'package:jmcomic3/configs/web_dav_sync_switch.dart';
import 'package:jmcomic3/configs/web_dav_url.dart';
import 'package:jmcomic3/configs/web_dav_username.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/downloads_exports_screen2.dart';

import '../basic/commons.dart';
import '../basic/web_dav_sync.dart';
import '../configs/Authentication.dart';
import '../configs/disable_recommend_content.dart';
import 'about_screen.dart';
import 'components/app_back_button.dart';
import 'components/right_click_pop.dart';
import 'doh_settings_screen.dart';
import 'init_screen.dart';
import 'runtime_log_screen.dart';
import 'super_resolution_model_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsScreen> {
  bool _superResolutionLoading = true;
  bool _superResolutionEnabled = false;
  bool _superResolutionModelInstalled = false;
  bool _superResolutionPreloadEnabled = false;
  int _superResolutionTileSize = 256;
  bool _superResolutionVulkanAvailable = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshSuperResolution());
  }

  Future<void> _refreshSuperResolution() async {
    await loadSuperResolutionState(force: true);
    if (!mounted) return;
    setState(() {
      _superResolutionLoading = false;
      _superResolutionEnabled = superResolutionEnabled;
      _superResolutionModelInstalled = superResolutionModelInstalled;
      _superResolutionPreloadEnabled = currentSuperResolutionPreload;
      _superResolutionTileSize = currentSuperResolutionTileSize;
      _superResolutionVulkanAvailable = superResolutionVulkanAvailable;
    });
  }

  Future<void> _setSuperResolution(bool value) async {
    try {
      await setSuperResolutionEnabled(value);
      if (!mounted) return;
      setState(() => _superResolutionEnabled = value);
    } catch (error) {
      if (!mounted) return;
      defaultToast(
        context,
        context.l10n.tr(
          '请先下载超分模型。',
          en: 'Download a super-resolution model first.',
        ),
      );
    }
  }

  Future<void> _openSuperResolutionModels() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SuperResolutionModelScreen(),
      ),
    );
    if (!mounted) return;
    await _refreshSuperResolution();
  }

  Future<void> _chooseSuperResolutionThreads() async {
    if (await chooseSuperResolutionThreads(context) && mounted) {
      await _refreshSuperResolution();
    }
  }

  Future<void> _chooseSuperResolutionBackendMode() async {
    if (await chooseSuperResolutionBackendMode(context) && mounted) {
      await _refreshSuperResolution();
    }
  }

  Future<void> _chooseSuperResolutionTileSize() async {
    if (await chooseSuperResolutionTileSize(context) && mounted) {
      await _refreshSuperResolution();
    }
  }

  Future<void> _setSuperResolutionPreload(bool value) async {
    await setSuperResolutionPreloadEnabled(value);
    if (!mounted) return;
    setState(() => _superResolutionPreloadEnabled = value);
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  Widget buildScreen(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      key: const ValueKey('settings-page'),
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(l10n.settings),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              key: const ValueKey('settings-list'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _SettingsSection(
                  sectionKey: const ValueKey('settings-common'),
                  icon: Icons.tune_rounded,
                  title: l10n.tr('常用设置', en: 'Common settings'),
                  subtitle: l10n.tr(
                    '刷新率、外观、语言与显示',
                    en: 'Refresh rate, appearance, language and display',
                  ),
                  initiallyExpanded: true,
                  panelKey: const ValueKey('settings-common-expanded'),
                  children: [
                    androidDisplayModeSetting(),
                    themeSetting(context),
                    appLocaleSetting(context),
                    const Divider(height: 1),
                    ...fontSizeAdjustSettings(),
                  ],
                ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-reading'),
                  icon: Icons.menu_book_rounded,
                  title: l10n.sectionReading,
                  subtitle: l10n.tr(
                    '阅读操作与页面动画',
                    en: 'Reading controls and page animation',
                  ),
                  panelKey: const ValueKey('settings-reading-expanded'),
                  children: [
                    volumeKeyControlSetting(),
                    noAnimationSetting(),
                  ],
                ),
                if (superResolutionFeatureAvailable)
                  _SettingsSection(
                    sectionKey: const ValueKey('settings-super-resolution'),
                    icon: Icons.auto_awesome_rounded,
                    title: l10n.tr(
                      '漫画超分（实验性）',
                      en: 'Comic upscaling (experimental)',
                    ),
                    subtitle: l10n.tr(
                      '实验性功能：按需下载模型，处理速度受设备性能影响',
                      en: 'Experimental: models are downloaded on demand and '
                          'performance depends on the device',
                    ),
                    panelKey:
                        const ValueKey('settings-super-resolution-expanded'),
                    children: [
                      SwitchListTile.adaptive(
                        key: const ValueKey(
                          'settings-super-resolution-enabled',
                        ),
                        secondary: const Icon(Icons.hd_rounded),
                        title: Text(
                          l10n.tr(
                            '2× 超分（实验性）',
                            en: '2× upscaling (experimental)',
                          ),
                        ),
                        subtitle: Text(
                          _superResolutionLoading
                              ? l10n.tr('正在检测模型…', en: 'Checking model…')
                              : !_superResolutionModelInstalled
                                  ? l10n.tr(
                                      '下载模型后可用于阅读页',
                                      en: 'Download a model to use it in the reader',
                                    )
                                  : l10n.tr(
                                      '首次处理较慢，失败时自动显示原图',
                                      en: 'First use is slower; failures fall back '
                                          'to the original image',
                                    ),
                        ),
                        value: _superResolutionEnabled,
                        onChanged: _superResolutionLoading ||
                                !_superResolutionModelInstalled
                            ? null
                            : _setSuperResolution,
                      ),
                      ListTile(
                        key: const ValueKey(
                          'settings-super-resolution-backend',
                        ),
                        leading: Icon(
                          _superResolutionVulkanAvailable
                              ? Icons.developer_board_rounded
                              : Icons.memory_rounded,
                        ),
                        title: Text(
                          l10n.tr('处理模式', en: 'Processing mode'),
                        ),
                        subtitle: Text(
                          superResolutionBackendModeName(context),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _chooseSuperResolutionBackendMode,
                      ),
                      ListTile(
                        key: const ValueKey(
                          'settings-super-resolution-threads',
                        ),
                        leading: const Icon(Icons.speed_rounded),
                        title: Text(
                          l10n.tr('推理线程', en: 'Inference threads'),
                        ),
                        subtitle: Text(superResolutionThreadsName(context)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _chooseSuperResolutionThreads,
                      ),
                      ListTile(
                        key: const ValueKey('settings-super-resolution-tile'),
                        leading: const Icon(Icons.grid_view_rounded),
                        title: Text(
                          l10n.tr('分块大小', en: 'Tile size'),
                        ),
                        subtitle: Text(
                          _superResolutionTileSize == 128
                              ? l10n.tr(
                                  '低内存 · 128',
                                  en: 'Low memory · 128',
                                )
                              : _superResolutionTileSize == 384
                                  ? l10n.tr('高速 · 384', en: 'Fast · 384')
                                  : l10n.tr(
                                      '均衡 · 256',
                                      en: 'Balanced · 256',
                                    ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _chooseSuperResolutionTileSize,
                      ),
                      SwitchListTile.adaptive(
                        key: const ValueKey(
                          'settings-super-resolution-preload',
                        ),
                        secondary: const Icon(Icons.fast_forward_rounded),
                        title: Text(
                          l10n.tr('超分预加载', en: 'Upscale preloading'),
                        ),
                        subtitle: Text(
                          l10n.tr(
                            '开启后会提前处理邻近页面，但当前页可能更慢',
                            en: 'Processes nearby pages early, but may delay the '
                                'current page',
                          ),
                        ),
                        value: _superResolutionPreloadEnabled,
                        onChanged: _superResolutionModelInstalled
                            ? _setSuperResolutionPreload
                            : null,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const ValueKey(
                          'settings-super-resolution-models',
                        ),
                        leading: const Icon(Icons.memory_rounded),
                        title: Text(
                          l10n.tr('超分模型管理', en: 'Upscale model manager'),
                        ),
                        subtitle: Text(
                          l10n.tr(
                            '查看、下载、校验或删除 2× 超分模型',
                            en: 'View, download, verify or delete 2× models',
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openSuperResolutionModels,
                      ),
                    ],
                  ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-storage'),
                  icon: Icons.download_for_offline_rounded,
                  title: l10n.tr('下载与存储', en: 'Downloads and storage'),
                  subtitle: l10n.tr(
                    '保存位置、导出命名与未完成任务',
                    en: 'Save location, export naming and unfinished tasks',
                  ),
                  panelKey: const ValueKey('settings-storage-expanded'),
                  children: [
                    downloadDirectorySetting(),
                    const Divider(height: 1),
                    exportRenameSetting(),
                    const Divider(height: 1),
                    ListTile(
                      key: const ValueKey('settings-export-incomplete'),
                      leading: const Icon(Icons.ios_share_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DownloadsExportScreen2(),
                          ),
                        );
                      },
                      title: Text(l10n.exportIncomplete),
                    ),
                  ],
                ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-update-download'),
                  icon: Icons.alt_route_rounded,
                  title: l10n.tr('更新下载', en: 'Update downloads'),
                  subtitle: l10n.tr(
                    '镜像加速与 GitHub 官方线路切换',
                    en: 'Mirror acceleration and GitHub routing',
                  ),
                  panelKey: const ValueKey('settings-update-download-expanded'),
                  children: [
                    updateDownloadMirrorSetting(),
                  ],
                ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-bookshelf-backup'),
                  icon: Icons.bookmarks_rounded,
                  title: l10n.tr('离线书架备份', en: 'Offline bookshelf backup'),
                  subtitle: l10n.tr(
                    '导出或恢复书架、分组和阅读进度',
                    en: 'Export or restore shelf items, groups and reading progress',
                  ),
                  panelKey:
                      const ValueKey('settings-bookshelf-backup-expanded'),
                  children: [
                    ListTile(
                      key: const ValueKey('settings-bookshelf-backup-export'),
                      leading: const Icon(Icons.upload_file_rounded),
                      title: Text(
                        l10n.tr(
                          '导出离线书架备份',
                          en: 'Export offline bookshelf backup',
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr(
                          '包含漫画、分组和阅读进度',
                          en: 'Includes comics, groups and reading progress',
                        ),
                      ),
                      onTap: () => exportOfflineBookshelfBackup(context),
                    ),
                    ListTile(
                      key: const ValueKey('settings-bookshelf-backup-import'),
                      leading: const Icon(Icons.file_download_outlined),
                      title: Text(
                        l10n.tr(
                          '导入离线书架备份',
                          en: 'Import offline bookshelf backup',
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr(
                          '合并书架并恢复最新章节和页码',
                          en: 'Merge the shelf and restore chapters and pages',
                        ),
                      ),
                      onTap: () =>
                          importOfflineBookshelfBackupFromFile(context),
                    ),
                  ],
                ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-account'),
                  icon: Icons.manage_accounts_rounded,
                  title: l10n.sectionUserNetwork,
                  subtitle: l10n.tr(
                    '接口、网络与账号收藏夹',
                    en: 'API, network and account favorites',
                  ),
                  panelKey: const ValueKey('settings-account-expanded'),
                  children: [
                    apiHostSetting(),
                    cdnHostSetting(),
                    dohSetting(),
                    proxySetting(),
                    const Divider(height: 1),
                    createFavoriteFolderItemTile(context),
                    deleteFavoriteFolderItemTile(context),
                    renameFavoriteFolderItemTile(context),
                    const Divider(height: 1),
                    ListTile(
                      key: const ValueKey('settings-clear-account'),
                      leading: const Icon(Icons.logout_rounded),
                      onTap: () async {
                        if (await confirmDialog(
                          context,
                          l10n.clearAccount,
                          l10n.clearAccountConfirm,
                        )) {
                          await methods.logout();
                          if (!mounted) return;
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (BuildContext context) =>
                                  const InitScreen(),
                            ),
                            (route) => false,
                          );
                        }
                      },
                      title: Text(l10n.clearAccount),
                    ),
                  ],
                ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-sync'),
                  icon: Icons.cloud_sync_rounded,
                  title: l10n.sectionSync,
                  subtitle: l10n.tr(
                    'WebDAV 备份与同步',
                    en: 'WebDAV backup and sync',
                  ),
                  panelKey: const ValueKey('settings-sync-expanded'),
                  children: [
                    webDavSyncSwitchSetting(),
                    webDavUrlSetting(),
                    webDavUserNameSetting(),
                    webDavPasswordSetting(),
                    webDavSyncClick(context),
                    webDavSyncUploadClick(context),
                    webDavSyncDownloadClick(context),
                  ],
                ),
                _SettingsSection(
                  sectionKey: const ValueKey('settings-system'),
                  icon: Icons.dashboard_customize_rounded,
                  title: l10n.tr('显示与应用', en: 'Display and app'),
                  subtitle: l10n.tr(
                    '内容显示、操作方式与高级选项',
                    en: 'Content display, interaction and advanced options',
                  ),
                  panelKey: const ValueKey('settings-system-expanded'),
                  children: [
                    displayJmcodeSetting(),
                    searchTitleWordsSetting(),
                    categoriesSortSetting(context),
                    appOrientationWidget(),
                    disableRecommendContentSetting(),
                    const Divider(height: 1),
                    usingRightClickPopSetting(),
                    authenticationSetting(),
                    ignoreVewLogSetting(),
                    const Divider(height: 1),
                    ListTile(
                      key: const ValueKey('settings-runtime-logs'),
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: Text(
                        l10n.tr('运行日志', en: 'Runtime logs'),
                      ),
                      subtitle: Text(
                        l10n.tr(
                          '查看、复制或导出本次运行记录',
                          en: 'View, copy or export this session',
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RuntimeLogScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    userAgreementSetting(context),
                    if (!updatesTemporarilyDisabled && hasProAccess) ...[
                      const Divider(height: 1),
                      autoUpdateCheckSetting(),
                      ignoreUpgradePopSetting(),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      key: const ValueKey('settings-about'),
                      leading: const Icon(Icons.info_outline_rounded),
                      title: Text(
                        l10n.tr('关于', en: 'About'),
                      ),
                      subtitle: Text(
                        l10n.tr(
                          '应用信息、版本、项目主页与开源许可',
                          en: 'App information, version, project links and '
                              'open-source licenses',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AboutScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final Key sectionKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool initiallyExpanded;
  final Key? panelKey;

  const _SettingsSection({
    required this.sectionKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
    this.initiallyExpanded = false,
    this.panelKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: sectionKey,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: theme.brightness == Brightness.dark ? .14 : .055,
            ),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          maintainState: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
          childrenPadding: const EdgeInsets.only(bottom: 6),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: scheme.primary, size: 20),
          ),
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          children: [
            _SettingsExpandedPanel(
              panelKey: panelKey,
              children: children,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsExpandedPanel extends StatelessWidget {
  final Key? panelKey;
  final List<Widget> children;

  const _SettingsExpandedPanel({
    this.panelKey,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final light = theme.brightness == Brightness.light;
    final titleStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.3,
    );
    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.35,
    );
    return Theme(
      data: theme.copyWith(
        dividerColor: Colors.transparent,
        listTileTheme: theme.listTileTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          minLeadingWidth: 32,
          minVerticalPadding: 10,
          titleTextStyle: titleStyle,
          subtitleTextStyle: subtitleStyle,
          iconColor: scheme.onSurfaceVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
        child: Column(
          key: panelKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final child in children)
              if (child is! Divider)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: light
                        ? Color.alphaBlend(
                            scheme.primary.withValues(alpha: .025),
                            scheme.surfaceContainerHigh,
                          )
                        : scheme.surfaceContainerHighest.withValues(alpha: .26),
                    elevation: light ? 1 : 0,
                    shadowColor: Colors.black.withValues(alpha: .10),
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: child,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
