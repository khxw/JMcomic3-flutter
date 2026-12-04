import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/screens/components/theme_switch_veil.dart';

void main() {
  testWidgets('theme changes use a composited background fade', (tester) async {
    await tester.pumpWidget(const _ThemeSwitchHarness());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeAnimationStyle, AnimationStyle.noAnimation);
    expect(
      tester
          .widget<FadeTransition>(
            find.byKey(const ValueKey('theme-switch-veil')),
          )
          .opacity
          .value,
      0,
    );

    await tester.tap(find.byKey(const ValueKey('toggle-theme')));
    await tester.pump();

    final veilFinder = find.byKey(const ValueKey('theme-switch-veil'));
    expect(tester.widget<FadeTransition>(veilFinder).opacity.value, 1);

    // The first tick establishes the animation timestamp; advance again to
    // sample an intermediate opacity instead of the initial value of one.
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 70));
    final middle = tester.widget<FadeTransition>(veilFinder).opacity.value;
    expect(middle, greaterThan(0));
    expect(middle, lessThan(1));

    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(veilFinder).opacity.value, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion switches theme without a veil animation',
      (tester) async {
    await tester.pumpWidget(const _ThemeSwitchHarness(reduceMotion: true));

    await tester.tap(find.byKey(const ValueKey('toggle-theme')));
    await tester.pump();

    expect(
      tester
          .widget<FadeTransition>(
            find.byKey(const ValueKey('theme-switch-veil')),
          )
          .opacity
          .value,
      0,
    );
    expect(tester.takeException(), isNull);
  });
}

class _ThemeSwitchHarness extends StatefulWidget {
  final bool reduceMotion;

  const _ThemeSwitchHarness({this.reduceMotion = false});

  @override
  State<_ThemeSwitchHarness> createState() => _ThemeSwitchHarnessState();
}

class _ThemeSwitchHarnessState extends State<_ThemeSwitchHarness> {
  var _dark = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.white,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
      ),
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationStyle: AnimationStyle.noAnimation,
      builder: (context, child) {
        final theme = Theme.of(context);
        final veil = ThemeSwitchVeil(
          backgroundColor: theme.scaffoldBackgroundColor,
          child: child ?? const SizedBox.shrink(),
        );
        if (!widget.reduceMotion) return veil;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: veil,
        );
      },
      home: Scaffold(
        body: Center(
          child: FilledButton(
            key: const ValueKey('toggle-theme'),
            onPressed: () => setState(() => _dark = !_dark),
            child: const Text('Toggle'),
          ),
        ),
      ),
    );
  }
}
