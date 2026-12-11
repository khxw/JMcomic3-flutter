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
  static const _pageFadeDuration = Duration(milliseconds: 110);

  late AnimationController _pageFadeController;
  late Animation<double> _pageFade;
  late final List<Widget> _pages;
  var _selectedIndex = 0;
  var _tabSwitchInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageFadeController = AnimationController(
      vsync: this,
      duration: _pageFadeDuration,
      value: 1,
    );
    _pageFade = _pageFadeController.drive<double>(
      CurveTween(curve: Curves.easeInOutCubic),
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
    _pageFadeController.dispose();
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
    final outgoingController = _pageFadeController;
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pageFadeController.value = 1;
        setState(() {
          _selectedIndex = index;
        });
        return;
      }

      // Complete the outgoing fade before exposing the next page. A crossfade
      // renders both page trees at once and leaves their contents visually
      // superimposed while the incoming page is translucent.
      await outgoingController.reverse(from: 1);
      if (!mounted) return;

      final incomingController = AnimationController(
        vsync: this,
        duration: _pageFadeDuration,
      );
      final incomingFade = incomingController.drive<double>(
        CurveTween(curve: Curves.easeInOutCubic),
      );
      setState(() {
        _selectedIndex = index;
        _pageFadeController = incomingController;
        _pageFade = incomingFade;
      });
      outgoingController.dispose();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await incomingController.forward();
    } finally {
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
                      offstage: index != _selectedIndex,
                      child: TickerMode(
                        enabled: index == _selectedIndex,
                        child: IgnorePointer(
                          ignoring: index != _selectedIndex,
                          child: ExcludeSemantics(
                            excluding: index != _selectedIndex,
                            child: FadeTransition(
                              key: const ValueKey('app-page-fade'),
                              opacity: _pageFade,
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
              showBackground: _selectedIndex == 0,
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
