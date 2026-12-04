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
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _pageMotionController;
  late Animation<double> _pageMotion;
  late final List<Widget> _pages;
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
    _pages = [
      _BottomNavigationInset(
        child: BrowserScreenWrapper(onSearchRequested: _openSearch),
      ),
      const _BottomNavigationInset(child: BookshelfScreen()),
      const _BottomNavigationInset(child: UserScreen()),
    ];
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
      final previousController = _pageMotionController;
      final nextController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 180),
      );
      final nextMotion = CurvedAnimation(
        parent: nextController,
        curve: Curves.easeInOutCubic,
      );
      setState(() {
        _previousIndex = previous;
        _selectedIndex = index;
        _pageMotionController = nextController;
        _pageMotion = nextMotion;
      });
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      previousController.dispose();
      if (!mounted) return;
      await _pageMotionController.forward();
    } finally {
      if (mounted) {
        setState(() => _previousIndex = null);
      }
      _tabSwitchInFlight = false;
    }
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
    final screens = _pages;
    final previousIndex = _previousIndex;
    final advancesForward =
        previousIndex == null || _selectedIndex > previousIndex;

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
                for (var index = 0; index < screens.length; index++)
                  Positioned.fill(
                    key: ValueKey('app-page-layer-$index'),
                    child: Offstage(
                      offstage:
                          index != _selectedIndex && index != _previousIndex,
                      child: TickerMode(
                        enabled: index == _selectedIndex,
                        child: IgnorePointer(
                          ignoring: index != _selectedIndex,
                          child: ExcludeSemantics(
                            excluding: index != _selectedIndex,
                            child: FadeTransition(
                              key: index == _selectedIndex
                                  ? const ValueKey('app-page-motion')
                                  : null,
                              opacity: index == _selectedIndex
                                  ? advancesForward
                                      ? _pageMotion
                                      : kAlwaysCompleteAnimation
                                  : advancesForward
                                      ? kAlwaysCompleteAnimation
                                      : ReverseAnimation(_pageMotion),
                              child: screens[index],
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
}

class _BottomNavigationInset extends StatelessWidget {
  final Widget child;

  const _BottomNavigationInset({required this.child});

  @override
  Widget build(BuildContext context) {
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
}
