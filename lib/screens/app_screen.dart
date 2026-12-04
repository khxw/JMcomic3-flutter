import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/web_dav_sync.dart';
import 'package:jmcomic3/configs/android_display_mode.dart';
import 'package:jmcomic3/configs/versions.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/bookshelf_screen.dart';
import 'package:jmcomic3/screens/browser_screen.dart';
import 'package:jmcomic3/screens/components/compose_ui.dart';
import 'package:jmcomic3/screens/search_screen.dart';
import 'package:jmcomic3/screens/user_screen.dart';

class AppScreen extends StatefulWidget {
  const AppScreen({Key? key}) : super(key: key);

  @override
  State<AppScreen> createState() => _AppScreenState();
}

class _AppScreenState extends State<AppScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pageMotionController;
  late final Animation<double> _pageMotion;
  var _selectedIndex = 0;
  int? _previousIndex;
  var _tabSwitchInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageMotionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 1,
    );
    _pageMotion = CurvedAnimation(
      parent: _pageMotionController,
      curve: Curves.easeInOutCubic,
    );
    Future<void>.delayed(Duration.zero, () async {
      if (!mounted) return;
      unawaited(webDavSyncAuto(context));
      versionPop(context);
      versionEvent.subscribe(_versionSub);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    versionEvent.unsubscribe(_versionSub);
    _pageMotionController.dispose();
    super.dispose();
  }

  void _versionSub(_) {
    versionPop(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      reapplyAndroidDisplayMode();
    }
  }

  void _onItemTapped(int index) {
    if (_selectedIndex == index || _tabSwitchInFlight) return;
    unawaited(_switchPage(index));
  }

  Future<void> _switchPage(int index) async {
    _tabSwitchInFlight = true;
    final previous = _selectedIndex;
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pageMotionController.value = 1;
        setState(() {
          _selectedIndex = index;
          _previousIndex = null;
        });
        return;
      }
      setState(() {
        _previousIndex = previous;
        _selectedIndex = index;
      });
      await _pageMotionController.forward(from: 0);
    } finally {
      if (mounted) {
        setState(() => _previousIndex = null);
      }
      _tabSwitchInFlight = false;
    }
  }

  List<Widget> _screens() {
    return [
      _withNavigationInset(
        BrowserScreenWrapper(onSearchRequested: _openSearch),
      ),
      _withNavigationInset(const BookshelfScreen()),
      _withNavigationInset(const UserScreen()),
    ];
  }

  Widget _withNavigationInset(Widget child) {
    final media = MediaQuery.of(context);
    const navigationInset = 76.0;
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(
          bottom: media.padding.bottom + navigationInset,
        ),
        viewPadding: media.viewPadding.copyWith(
          bottom: media.viewPadding.bottom + navigationInset,
        ),
      ),
      child: child,
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SearchScreen(),
      ),
    );
  }

  List<ComposeNavigationDestination> _destinations(BuildContext context) {
    final l10n = context.l10n;
    return [
      ComposeNavigationDestination(
        label: l10n.navBrowse,
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore_rounded,
      ),
      ComposeNavigationDestination(
        label: l10n.navLibrary,
        icon: Icons.collections_bookmark_outlined,
        selectedIcon: Icons.collections_bookmark_rounded,
      ),
      ComposeNavigationDestination(
        label: l10n.profile,
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardVisible = media.viewInsets.bottom > 0;
    final screens = _screens();
    final pageOrder = List<int>.generate(screens.length, (index) => index)
      ..sort((a, b) => _pageLayerRank(a).compareTo(_pageLayerRank(b)));

    return Scaffold(
      extendBody: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: Stack(
              key: const ValueKey('app-pages'),
              fit: StackFit.expand,
              children: [
                for (final index in pageOrder)
                  Positioned.fill(
                    key: ValueKey('app-page-layer-$index'),
                    child: Offstage(
                      offstage:
                          index != _selectedIndex && index != _previousIndex,
                      child: TickerMode(
                        enabled:
                            index == _selectedIndex || index == _previousIndex,
                        child: IgnorePointer(
                          ignoring: index != _selectedIndex,
                          child: ExcludeSemantics(
                            excluding: index != _selectedIndex,
                            child: FadeTransition(
                              key: index == _selectedIndex
                                  ? const ValueKey('app-page-motion')
                                  : index == _previousIndex
                                      ? const ValueKey('app-page-fade-out')
                                      : null,
                              opacity: index == _selectedIndex
                                  ? _pageMotion
                                  : index == _previousIndex
                                      ? ReverseAnimation(_pageMotion)
                                      : kAlwaysCompleteAnimation,
                              child: RepaintBoundary(child: screens[index]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ComposeFloatingNavigationBar(
              key: const ValueKey('compose-bottom-navigation'),
              destinations: _destinations(context),
              selectedIndex: _selectedIndex,
              visible: !keyboardVisible,
              onSelected: _onItemTapped,
            ),
          ),
        ],
      ),
    );
  }

  int _pageLayerRank(int index) {
    if (index == _selectedIndex) return 2;
    if (index == _previousIndex) return 1;
    return 0;
  }
}
