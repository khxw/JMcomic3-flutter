import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/images.dart';

void main() {
  testWidgets('reader image error icon stays compact on a full page',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => buildError(context, 1080, 1920),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(
      find.byIcon(Icons.error_outline_rounded),
    );
    expect(icon.size, lessThanOrEqualTo(32));
    expect(icon.size, greaterThanOrEqualTo(22));
    expect(tester.takeException(), isNull);
  });

  testWidgets('expired reader image offers a login action', (tester) async {
    var loginTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => pathFutureImage(
              context,
              Future<String>.error(
                const LoginRecoveryRequiredException('请先登录'),
              ),
              320,
              240,
              onLoginRequired: () {
                loginTapped = true;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('image-login-required')),
      findsOneWidget,
    );
    expect(find.textContaining('Login expired'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('image-login-required')));
    expect(loginTapped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
