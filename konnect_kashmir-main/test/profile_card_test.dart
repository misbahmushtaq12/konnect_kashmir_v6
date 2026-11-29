import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/providers/locale_provider.dart';
import 'package:konnect_kashmir/providers/theme_provider.dart';
import 'package:konnect_kashmir/screens/ad_credits_screen.dart';
import 'package:konnect_kashmir/screens/profile_tab.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/profile_balance_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Profile tab's top card: the person and the balance in one.

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Real letter widths: the test font is far wider than any phone's.
Future<void> _loadRoboto() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes = File('$dir/Roboto-$f.ttf').readAsBytes();
    loader.addFont(bytes.then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(360, 780),
  Locale locale = const Locale('en'),
  ThemeData? theme,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final auth = AuthProvider();
  final lang = await tester.runAsync(LocaleProvider.load);
  final themes = await tester.runAsync(ThemeProvider.load);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LocaleProvider>.value(value: lang!),
        ChangeNotifierProvider<ThemeProvider>.value(value: themes!),
        ChangeNotifierProvider<LiveSync>.value(value: LiveSync(auth)),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

Widget _card({
  String name = 'Misbah',
  int? credits = 16,
  VoidCallback? onEdit,
}) =>
    Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ProfileBalanceCard(
          name: name,
          initial: name[0],
          phone: '9000000000',
          credits: credits,
          onEdit: onEdit ?? () {},
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('name, number and balance side by side; the pencil edits',
      (tester) async {
    await tester.runAsync(_loadRoboto);
    var edits = 0;
    await _pump(tester, _card(onEdit: () => edits++));

    expect(find.text('Misbah'), findsOneWidget);
    expect(find.text('9000000000'), findsOneWidget);
    expect(find.text('Your balance'), findsOneWidget);
    expect(find.text('16 credits'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('16 credits')).dx,
      greaterThan(tester.getTopRight(find.text('Misbah')).dx),
      reason: 'the balance is beside the name',
    );
    expect(
      tester.getBottomLeft(find.text('16 credits')).dy,
      closeTo(tester.getBottomLeft(find.text('9000000000')).dy, 8),
    );

    // Only the pencil edits, as before.
    await tester.tap(find.text('Misbah'), warnIfMissed: false);
    expect(edits, 0);
    await tester.tap(find.byIcon(Icons.edit_rounded));
    expect(edits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a balance not yet known shows no number', (tester) async {
    await _pump(tester, _card(credits: null));
    expect(find.textContaining('credits'), findsNothing);
    expect(find.text('Your balance'), findsOneWidget);
  });

  testWidgets('on a very narrow screen or with large text the balance goes '
      'underneath, and nothing overflows', (tester) async {
    await tester.runAsync(_loadRoboto);
    for (final (width, scale, locale, theme, below) in [
      (320.0, 1.0, 'en', AppTheme.light, true),
      (360.0, 1.0, 'hi', AppTheme.dark, false),
      (360.0, 1.2, 'ur', AppTheme.light, false),
      (360.0, 1.6, 'en', AppTheme.dark, true),
      (320.0, 2.0, 'hi', AppTheme.light, true),
      (900.0, 1.0, 'ur', AppTheme.dark, false),
    ]) {
      await _pump(
        tester,
        _card(name: 'Mohammad Abdul Rashid Wani', credits: 125000),
        size: Size(width, 780),
        locale: Locale(locale),
        theme: theme,
        textScale: scale,
      );
      final why = '$width x$scale $locale';
      expect(tester.takeException(), isNull, reason: why);
      final phone = tester.getRect(find.text('9000000000'));
      final balance = tester.getRect(find.textContaining('125000'));
      expect(balance.top > phone.bottom, below, reason: why);
      expect(balance.right, lessThanOrEqualTo(width - 16), reason: why);
      expect(phone.right, lessThanOrEqualTo(width - 16), reason: why);
    }
  });

  testWidgets('Profile shows the balance once, in the top card, and the pencil '
      'opens the same edit sheet', (tester) async {
    await _pump(tester, const Scaffold(body: ProfileTab()));
    final card = find.byType(ProfileBalanceCard);
    expect(card, findsOneWidget);
    expect(find.text('Your balance'), findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Your balance')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.edit_rounded));
    await _settle(tester);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('the Ad Credits screen keeps its own balance card',
      (tester) async {
    await _pump(tester, const AdCreditsScreen());
    expect(find.byType(ProfileBalanceCard), findsNothing);
    expect(find.text('Your balance'), findsOneWidget);
  });
}
