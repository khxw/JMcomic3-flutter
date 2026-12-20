import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/tag_block.dart';
import 'package:jmcomic3/configs/login.dart' as account;
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'components/app_back_button.dart';
import 'components/right_click_pop.dart';

Widget tagBlockSetting(BuildContext context) {
  return ListTile(
    key: const ValueKey('settings-tag-block'),
    leading: const Icon(Icons.filter_alt_outlined),
    title: Text(context.l10n.tr('标签屏蔽', en: 'Blocked tags')),
    subtitle: Text(
      context.l10n.tr(
        '账号内容偏好 · 修改次数受限',
        en: 'Account preferences · limited changes',
      ),
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TagBlockScreen()),
      );
    },
  );
}

class TagBlockScreen extends StatefulWidget {
  const TagBlockScreen({super.key});

  @override
  State<TagBlockScreen> createState() => _TagBlockScreenState();
}

class _TagBlockScreenState extends State<TagBlockScreen> {
  TagBlockState? _form;
  Set<String> _selected = {};
  int? _uid;
  int _request = 0;
  bool _loading = false;
  bool _saving = false;
  bool _reviewing = false;
  bool _mustRefresh = false;
  bool _saved = false;
  Object? _saveOperation;
  String? _error;

  int? get _currentUid => account.hasJwtAccess ? account.selfInfo.uid : null;
  bool get _busy => _loading || _saving || _reviewing;
  bool get _canEdit => !_busy && !_mustRefresh && _form?.editable == true;
  bool get _changed => _form != null && !setEquals(_selected, _form!.savedTags);

  @override
  void initState() {
    super.initState();
    _uid = _currentUid;
    account.loginEvent.subscribe(_accountChanged);
    _load();
  }

  @override
  void dispose() {
    account.loginEvent.unsubscribe(_accountChanged);
    _request++;
    super.dispose();
  }

  void _accountChanged(dynamic _) {
    if (!mounted) return;
    setState(() {
      _request++;
      _uid = _currentUid;
      _form = null;
      _selected = {};
      _saving = false;
      _saveOperation = null;
      _saved = false;
      _mustRefresh = false;
      _error = null;
    });
    _load();
  }

  bool _isCurrent(int request, int? uid) =>
      mounted && request == _request && uid == _currentUid;

  Future<void> _load({bool afterSave = false}) async {
    final uid = _currentUid;
    final request = ++_request;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final form = await methods.tagBlock();
      if (!_isCurrent(request, uid)) return;
      setState(() {
        _form = form;
        _selected = {...form.savedTags};
        _mustRefresh = false;
      });
    } catch (_) {
      if (!_isCurrent(request, uid)) return;
      setState(() {
        _mustRefresh = true;
        _error = afterSave ? 'refreshAfterSave' : 'load';
      });
    } finally {
      if (_isCurrent(request, uid)) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_canEdit || !_changed) return;
    final form = _form!;
    final selected = Set<String>.of(_selected);
    final uid = _uid;
    final request = _request;
    setState(() => _reviewing = true);
    final l10n = context.l10n;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tr('确认屏蔽标签', en: 'Review blocked tags')),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.tr(
                  '保存后将消耗本次修改机会，冷却结束前无法再次修改。请核对全部标签。',
                  en: 'Saving uses this edit opportunity. You cannot change it again until the cooldown ends. Review every tag.',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                selected.isEmpty
                    ? l10n.tr('不屏蔽任何标签', en: 'No tags blocked')
                    : form.options
                        .where((option) => selected.contains(option.tag))
                        .map((option) => option.label)
                        .join(' · '),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              if (form.confirmNextPreview.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.tr(
                    '保存后下次可修改：${form.confirmNextPreview}',
                    en: 'Next edit after saving: ${form.confirmNextPreview}',
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.tr('取消', en: 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.tr('确认保存', en: 'Confirm save')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _reviewing = false);
    if (approved != true || !_isCurrent(request, uid)) return;
    final operation = Object();
    setState(() {
      _saveOperation = operation;
      _saving = true;
      _error = null;
      _saved = false;
    });
    try {
      await methods.setTagBlock(
        selected,
        accountGeneration: form.accountGeneration,
      );
      if (!_isCurrent(request, uid)) return;
      setState(() {
        _saved = true;
        _mustRefresh = true;
      });
      // A confirmed write is never repeated because the follow-up read failed.
      await _load(afterSave: true);
    } catch (_) {
      if (!_isCurrent(request, uid)) return;
      setState(() {
        _mustRefresh = true;
        _error = 'save';
      });
    } finally {
      if (mounted && identical(_saveOperation, operation)) {
        setState(() {
          _saveOperation = null;
          _saving = false;
        });
      }
    }
  }

  String _errorText() => switch (_error) {
        'save' => context.l10n.tr(
            '保存结果未确认。请先重新读取官方状态，避免重复提交。',
            en: 'The save was not confirmed. Reload the service state before trying again.',
          ),
        'refreshAfterSave' => context.l10n.tr(
            '已保存，但暂时无法读取最新状态。请重新读取。',
            en: 'Saved, but the updated state could not be loaded. Reload to check it.',
          ),
        _ => context.l10n.tr(
            '无法读取标签屏蔽设置，请重试。',
            en: 'Unable to load blocked tags. Please retry.',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final form = _form;
    return rightClickPop(
      context: context,
      child: Scaffold(
        key: const ValueKey('tag-block-page'),
        backgroundColor: colors.surface,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: Text(l10n.tr('标签屏蔽', en: 'Blocked tags')),
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            key: const ValueKey('tag-block-list'),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TagBlockSection(
                        icon: Icons.filter_alt_outlined,
                        title: l10n.tr('账号标签屏蔽', en: 'Account tag blocking'),
                        subtitle: l10n.tr(
                          '设置同步到当前账号，每月可修改一次；资格和日期以官方返回为准',
                          en: 'Preferences sync to this account and can be changed once per month. The service determines eligibility and dates.',
                        ),
                        children: [
                          if (_currentUid == null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      l10n.tr(
                                        '登录官方账号后即可查看可屏蔽标签。',
                                        en: 'Sign in to view the official blockable tags.',
                                      ),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    key: const ValueKey('tag-block-login'),
                                    onPressed: () => account.ensureJwtAccess(
                                      context,
                                      feature: l10n.tr(
                                        '标签屏蔽',
                                        en: 'Blocked tags',
                                      ),
                                    ),
                                    icon: const Icon(Icons.login_rounded),
                                    label: Text(
                                      l10n.tr('登录', en: 'Sign in'),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else ...[
                            if (_loading)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 18),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            if (_error != null)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: colors.errorContainer,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _errorText(),
                                      style: TextStyle(
                                        color: colors.onErrorContainer,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextButton.icon(
                                      key: const ValueKey('tag-block-reload'),
                                      onPressed: _busy ? null : _load,
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: Text(
                                        l10n.tr(
                                          '重新读取',
                                          en: 'Reload state',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (_saved && _error == null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  l10n.tr(
                                    '标签屏蔽已保存',
                                    en: 'Blocked tags saved',
                                  ),
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            if (form != null)
                              Container(
                                key: const ValueKey('tag-block-status'),
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          form.editable
                                              ? Icons.tune_rounded
                                              : Icons.lock_outline_rounded,
                                          size: 20,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Text(
                                            form.editable
                                                ? l10n.tr(
                                                    '当前可修改',
                                                    en: 'Ready to edit',
                                                  )
                                                : l10n.tr(
                                                    '当前不可修改',
                                                    en: 'Editing is locked',
                                                  ),
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          l10n.tr(
                                            '已选 ${_selected.length}',
                                            en: '${_selected.length} selected',
                                          ),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!form.levelOk)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          l10n.tr(
                                            '官方要求等级达到 8。当前等级：${form.level}',
                                            en: 'The service requires level 8. Current level: ${form.level}',
                                          ),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ),
                                    if (!form.editable && form.levelOk)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          l10n.tr(
                                            '官方暂未开放本账号的修改机会。',
                                            en: 'The service has not opened an edit opportunity for this account.',
                                          ),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ),
                                    if (form.updatedAt.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 7),
                                        child: Text(
                                          l10n.tr(
                                            '上次保存：${form.updatedAt}',
                                            en: 'Last saved: ${form.updatedAt}',
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    if (form.nextEditableAt.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 7),
                                        child: Text(
                                          l10n.tr(
                                            '下次可修改：${form.nextEditableAt}',
                                            en: 'Next edit: ${form.nextEditableAt}',
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 9),
                                    Text(
                                      l10n.tr(
                                        '启用标签屏蔽后，接口可能返回重复漫画。应用会自动去重，因此已加载漫画数可能与接口提供的总数不一致。',
                                        en: 'With tag blocking enabled, the service may return duplicate comics. Duplicates are hidden, so the loaded item count may differ from the reported total.',
                                      ),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                        height: 1.42,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (!_loading && _error == null && form == null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  l10n.tr(
                                    '暂未读取到标签设置。',
                                    en: 'Tag settings are not loaded.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                      if (form != null && _currentUid != null) ...[
                        const SizedBox(height: 14),
                        _TagBlockSection(
                          icon: Icons.label_outline_rounded,
                          title: l10n.tr('可选择标签', en: 'Available tags'),
                          subtitle: l10n.tr(
                            '已选择 ${_selected.length} 个，请一次选好全部标签',
                            en: '${_selected.length} selected. Choose all tags carefully.',
                          ),
                          children: [
                            if (form.options.isEmpty)
                              Text(
                                l10n.tr(
                                  '官方暂无可屏蔽标签',
                                  en: 'No blockable tags are available.',
                                ),
                              ),
                            Wrap(
                              spacing: 9,
                              runSpacing: 9,
                              children: [
                                for (final option in form.options)
                                  FilterChip(
                                    label: Text(option.label),
                                    selected: _selected.contains(option.tag),
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    selectedColor: colors.primaryContainer,
                                    backgroundColor:
                                        colors.surfaceContainerHighest,
                                    onSelected: _canEdit
                                        ? (selected) => setState(() {
                                              if (selected) {
                                                _selected.add(option.tag);
                                              } else {
                                                _selected.remove(option.tag);
                                              }
                                              _saved = false;
                                            })
                                        : null,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: form != null && _currentUid != null
            ? SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _canEdit && _changed ? _save : null,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(
                          _saving
                              ? l10n.tr('正在保存…', en: 'Saving…')
                              : l10n.tr('核对并保存', en: 'Review and save'),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _TagBlockSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _TagBlockSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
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
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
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
