import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:jmcomic3/configs/app_locale.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/compose_ui.dart';
import 'package:jmcomic3/screens/components/glass_ui.dart';
import 'package:jmcomic3/screens/components/mouse_and_touch_scroll_behavior.dart';
import 'package:jmcomic3/screens/components/theme_switch_veil.dart';
import 'package:jmcomic3/screens/init_screen.dart';
import 'basic/desktop.dart';
import 'basic/log.dart';
import 'basic/navigator.dart';
import 'configs/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initializeAppLogging();
  runApp(const Jenny());
}

class Jenny extends StatefulWidget {
  const Jenny({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _JennyState();
}

class _JennyState extends State<Jenny> {
  @override
  void initState() {
    onDesktopStart();
    themeEvent.subscribe(_setState);
    appLocaleEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void dispose() {
    onDesktopStop();
    themeEvent.unsubscribe(_setState);
    appLocaleEvent.unsubscribe(_setState);
    super.dispose();
  }

  _setState(_) {
    setState(() => {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scrollBehavior: mouseAndTouchScrollBehavior,
      debugShowCheckedModeBanner: false,
      theme: lightTheme.copyWith(pageTransitionsTheme: composePageTransitions),
      darkTheme: darkTheme.copyWith(
        pageTransitionsTheme: composePageTransitions,
      ),
      themeAnimationStyle: AnimationStyle.noAnimation,
      builder: (context, child) {
        final theme = Theme.of(context);
        final glass = theme.extension<AppGlassTheme>();
        return GlassThemeBackdrop(
          child: ThemeSwitchVeil(
            backgroundColor: glass?.baseColor ?? theme.scaffoldBackgroundColor,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      locale: currentAppLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      navigatorObservers: [routeObserver],
      home: const InitScreen(),
    );
  }
}
