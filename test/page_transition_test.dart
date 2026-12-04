import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/screens/components/compose_ui.dart';

void main() {
  testWidgets('material page routes crossfade without positional movement',
      (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        theme: ThemeData(pageTransitionsTheme: composePageTransitions),
        home: const Scaffold(body: Text('previous page')),
      ),
    );
    await tester.pump();
    expect(find.text('previous page'), findsOneWidget);

    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('current page')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('current page'), findsOneWidget);
    expect(find.byType(SlideTransition), findsNothing);

    navigatorKey.currentState!.pop();
    await tester.pump();

    expect(find.text('current page'), findsOneWidget);
    expect(find.text('previous page'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 50));
    final reverseOpacities = tester
        .widgetList<FadeTransition>(find.byType(FadeTransition))
        .map((transition) => transition.opacity.value);
    expect(
      reverseOpacities.any((opacity) => opacity > .01 && opacity < .99),
      isTrue,
    );
    expect(find.byType(SlideTransition), findsNothing);

    await tester.pump(const Duration(milliseconds: 84));
    expect(find.text('current page'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('current page'), findsNothing);
    expect(find.text('previous page'), findsOneWidget);
  });
}
