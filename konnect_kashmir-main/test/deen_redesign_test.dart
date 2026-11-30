import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/screens/deen/deen_art.dart';
import 'package:konnect_kashmir/screens/deen/deen_tab.dart';
import 'package:konnect_kashmir/screens/deen/prayer_service.dart';
import 'package:konnect_kashmir/screens/deen/weather_service.dart';
import 'package:konnect_kashmir/screens/main_shell.dart';
import 'package:konnect_kashmir/widgets/floating_nav_bar.dart';
import 'package:konnect_kashmir/services/prayer_alarm/prayer_alarm_service.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/app_header.dart';
import 'package:konnect_kashmir/widgets/app_widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A saved place and today's saved prayer times for it, so the screen shows real
// (cached) data without a network or a GPS.
const _lat = 34.1, _lng = 74.8;

Map<String, Object> _saved() {
  final d = DateTime.now();
  return {
    'cust_lat': _lat,
    'cust_lng': _lng,
    'cust_loc_at': d.millisecondsSinceEpoch,
    'place_${_lat.toStringAsFixed(1)}_${_lng.toStringAsFixed(1)}':
        'Srinagar, Jammu & Kashmir',
    'prayer_${d.year}${d.month}${d.day}_34.1_74.8_m1_s1': jsonEncode({
      'fajr': '05:15',
      'dhuhr': '12:16',
      'asr': '16:13',
      'maghrib': '17:52',
      'isha': '19:16',
      'hijri': '8 Jumādá al-ūlá 1448',
    }),
  };
}

Widget _app(Widget home,
    {ThemeData? theme,
    double textScale = 1.0,
    Locale? locale,
    AuthProvider? auth}) {
  // A signed-in [auth] is only for what the screen reads from it: LiveSync stays
  // signed out, as it would otherwise need a real backend.
  final live = LiveSync(AuthProvider());
  auth ??= AuthProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<LiveSync>.value(value: live),
    ],
    child: MaterialApp(
      theme: theme,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: home),
    ),
  );
}

void _phone(WidgetTester tester, {double w = 360, double h = 800}) {
  tester.view.physicalSize = Size(w * 2, h * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

// Roboto from the Flutter SDK, so text is as wide as on a phone (the default test
// font is far wider and would report overflows that do not happen).
Future<void> _loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return;
  final loader = FontLoader('Roboto');
  for (final name in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']) {
    final file = File('${dir.path}/$name.ttf');
    if (file.existsSync()) {
      loader.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
    }
  }
  await loader.load();
}

void main() {
  setUpAll(_loadRoboto);

  setUp(() {
    SharedPreferences.setMockInitialValues(_saved());
    MainShell.tabRequest.value = null;
    // No weather reading is saved here and there is no network: the card stays away.
    WeatherService.reset();
    WeatherService.get = (_) async => throw Exception('offline');
  });

  tearDown(WeatherService.reset);

  group('the Deen screen shows the real saved data in the new layout', () {
    testWidgets('light theme', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      // The app's header with the logo, then the greeting (nobody is signed in
      // here, so no name), the blessing and the mosque. With no weather card, the
      // place (first part of the saved name) is named by the prayer times.
      expect(
          find.descendant(of: find.byType(AppHeader), matching: find.byType(Image)),
          findsOneWidget);
      expect(find.text('Assalamu Alaikum'), findsOneWidget);
      expect(find.text('May Allah accept your deeds.'), findsOneWidget);
      expect(find.byType(DeenMosqueArt), findsOneWidget);
      expect(find.text('Deen'), findsNothing);
      expect(find.text('Srinagar'), findsOneWidget);

      // Qibla card with the angle worked out from the saved place.
      final qibla = qiblaBearing(_lat, _lng).toStringAsFixed(1);
      expect(find.text('Qibla Direction'), findsOneWidget);
      expect(find.text('$qibla°'), findsOneWidget);
      expect(find.text('from North'), findsOneWidget);
      expect(find.text('Turn towards Qibla'), findsOneWidget);
      expect(
          find.byWidgetPredicate((w) =>
              w is Semantics && w.properties.label == 'Qibla: $qibla° from North'),
          findsOneWidget);
      // The big dial is no longer on the page itself.
      expect(find.textContaining('Hold your phone flat'), findsNothing);

      // Prayer times: five prayers with the saved times, the countdown, Filter.
      for (final n in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
        expect(find.text(n), findsWidgets, reason: n);
      }
      for (final t in ['5:15 AM', '12:16 PM', '4:13 PM', '5:52 PM', '7:16 PM']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.textContaining('Next:'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('View All'), findsNothing);

      // The Quran banner: nothing has been read yet.
      expect(find.text('Read the Quran'), findsOneWidget);
      expect(find.text('Get closer to Allah'), findsOneWidget);
      expect(find.byType(DeenQuranArt), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('dark theme', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.dark));
      await _settle(tester);
      expect(find.text('Srinagar'), findsOneWidget);
      expect(find.text('5:15 AM'), findsOneWidget);
      expect(find.text('Read the Quran'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the sections come in order: greeting, Qibla, prayer times, '
        'Quran, shortcuts', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      final tops = [
        for (final f in [
          find.text('Assalamu Alaikum'),
          find.byKey(const ValueKey('deen-qibla')),
          find.text('Prayer Times'),
          find.byKey(const ValueKey('deen-quran-banner')),
          find.text('Duas'),
        ])
          tester.getTopLeft(f).dy,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: 'section $i');
      }
    });

    for (final (w, scale) in [(360.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
      testWidgets('the five prayers share one row in equal columns '
          '(${w.toInt()} wide, text x$scale)', (tester) async {
        _phone(tester, w: w, h: 1400);
        await tester.pumpWidget(
            _app(const DeenTab(), theme: AppTheme.light, textScale: scale));
        await _settle(tester);

        final columns = [
          for (var i = 0; i < 5; i++)
            tester.getRect(find.byKey(ValueKey('deen-prayer-$i')))
        ];
        for (final c in columns) {
          expect(c.width, closeTo(columns.first.width, 0.1), reason: 'equal');
          expect(c.top, closeTo(columns.first.top, 0.1), reason: 'one row');
          expect(c.left, greaterThanOrEqualTo(0));
          expect(c.right, lessThanOrEqualTo(w), reason: 'inside the screen');
        }
        // Each time is drawn inside its own column.
        final times = ['5:15 AM', '12:16 PM', '4:13 PM', '5:52 PM', '7:16 PM'];
        for (var i = 0; i < 5; i++) {
          final text = tester.getRect(find.text(times[i]));
          expect(text.left, greaterThanOrEqualTo(columns[i].left - 0.5), reason: times[i]);
          expect(text.right, lessThanOrEqualTo(columns[i].right + 0.5), reason: times[i]);
        }
        expect(tester.takeException(), isNull);
      });
    }

    for (final (mode, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
      testWidgets('$mode: every prayer has a slight border, sage round the next one',
          (tester) async {
        _phone(tester);
        await tester.pumpWidget(_app(const DeenTab(), theme: theme));
        await _settle(tester);

        // What the see-through card shows over a bare page, as one solid
        // colour; and the sage highlight laid on it.
        final plain = Color.alphaBlend(
            AppColors.seeThrough(theme.colorScheme), AppColors.baseBg(theme));
        final picked = Color.alphaBlend(
            theme.colorScheme.primary
                .withValues(alpha: mode == 'dark' ? 0.20 : 0.12),
            plain);
        var next = 0;
        for (var i = 0; i < 5; i++) {
          final box = tester
              .widget<AnimatedContainer>(find.byKey(ValueKey('deen-prayer-$i')))
              .decoration! as BoxDecoration;
          final border = box.border! as Border;
          expect(border.top.width, 1, reason: 'prayer $i');
          expect(box.color!.a, 1, reason: 'prayer $i is solid');
          expect(box.gradient, isNull, reason: 'prayer $i');
          if (box.color == picked) {
            next++;
            expect(border.top.color, AppColors.sageLine);
          } else {
            expect(box.color, plain, reason: 'prayer $i');
            expect(border.top.color, theme.colorScheme.cardLine,
                reason: 'prayer $i');
          }
        }
        expect(next, 1);
        // The boxes stand apart, so their borders do not run together.
        for (var i = 1; i < 5; i++) {
          expect(
              tester.getRect(find.byKey(ValueKey('deen-prayer-$i'))).left -
                  tester.getRect(find.byKey(ValueKey('deen-prayer-${i - 1}'))).right,
              closeTo(3, 0.1));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('only the next prayer is highlighted', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      Color fillOf(int i) => (tester
              .widget<AnimatedContainer>(
                  find.byKey(ValueKey('deen-prayer-$i')))
              .decoration! as BoxDecoration)
          .color!;
      // The plain fill is the one most boxes have; the lit one differs.
      final fills = [for (var i = 0; i < 5; i++) fillOf(i)];
      final lit = [
        for (var i = 0; i < 5; i++)
          if (fills.where((f) => f == fills[i]).length == 1) i
      ];
      expect(lit, hasLength(1));
      // It is the one the countdown names.
      final name = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'][lit.single];
      expect(find.textContaining('Next: $name in'), findsOneWidget);
    });

    testWidgets("greets the signed-in user by their first name", (tester) async {
      SharedPreferences.setMockInitialValues({
        ..._saved(),
        'access_token': 'test-token',
        'user_phone': '+910000000000',
        'user_id': 'test-user',
        'user_name': 'Misbah Test',
        'token_expires_at':
            DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch,
      });
      final auth = AuthProvider()..blockLookup = (_, _) async => null;
      await auth.restoreSession();
      _phone(tester);
      await tester.pumpWidget(
          _app(const DeenTab(), theme: AppTheme.light, auth: auth));
      await _settle(tester);

      expect(find.text('Assalamu Alaikum,'), findsOneWidget);
      expect(find.text('Misbah'), findsOneWidget);
      expect(find.textContaining('Test'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      auth.dispose(); // stops its refresh timer
    });

    testWidgets('after some reading, the Quran banner offers to carry on',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        ..._saved(),
        'quran_last_surah': 2,
        'quran_last_ayah': 12,
        'quran_surahs': jsonEncode([
          {
            'number': 2,
            'name': 'البقرة',
            'englishName': 'Al-Baqara',
            'englishNameTranslation': 'The Cow',
            'numberOfAyahs': 286,
          },
        ]),
      });
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      expect(find.text('Continue Reading'), findsOneWidget);
      expect(find.text('Al-Baqara · Verse 12'), findsOneWidget);
      expect(find.text('Read the Quran'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the prayer bell', () {
    tearDown(() => PrayerAlarmService.instance.status.value = PrayerAlarmStatus.idle);

    testWidgets('shows a warning mark while the beep is on but cannot ring, and clears it', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        ..._saved(),
        'prayer_alarm_enabled': true,
      });
      PrayerAlarmService.instance.status.value = const PrayerAlarmStatus(
        enabled: true,
        issues: {PrayerAlarmIssue.exactAlarmsOff},
      );
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      Badge mark() => tester.widget<Badge>(find.byType(Badge));
      expect(mark().isLabelVisible, isTrue);
      expect(find.byTooltip('Prayer alarms need permission'), findsOneWidget);

      // The permission is given back: the mark goes without anything else.
      PrayerAlarmService.instance.status.value = const PrayerAlarmStatus(enabled: true);
      await tester.pump();
      expect(mark().isLabelVisible, isFalse);
      expect(find.byTooltip('Prayer alarms'), findsOneWidget);
    });

    testWidgets('shows the mark, with its own tooltip, when the alarms could not be set', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        ..._saved(),
        'prayer_alarm_enabled': true,
      });
      PrayerAlarmService.instance.status.value = const PrayerAlarmStatus(
        enabled: true,
        issues: {PrayerAlarmIssue.noLocation},
      );
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
      expect(find.byTooltip('Prayer alarms could not be set'), findsOneWidget);

      // Set after all (the place is known now): the mark goes.
      PrayerAlarmService.instance.status.value = const PrayerAlarmStatus(
        enabled: true,
        scheduled: 49,
      );
      await tester.pump();
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    });

    testWidgets('has no mark when the beep is off', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    });
  });

  group('the three shortcuts', () {
    testWidgets('sit in one row, in order, inside the screen', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      final icons = [
        Icons.menu_book_rounded, // Quran
        Icons.headphones_rounded, // Audio
        Icons.volunteer_activism_rounded, // Duas
      ];
      final centers = [for (final i in icons) tester.getCenter(find.byIcon(i))];
      for (final c in centers) {
        expect((c.dy - centers.first.dy).abs(), lessThan(1), reason: 'one row');
        expect(c.dx, inInclusiveRange(0, 360));
      }
      for (var i = 1; i < centers.length; i++) {
        expect(centers[i].dx, greaterThan(centers[i - 1].dx), reason: 'in order');
      }
      for (final label in ['Quran', 'Audio', 'Duas']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Islamic Audio has been taken off this screen.
      expect(find.text('Islamic Audio'), findsNothing);
      expect(find.byIcon(Icons.library_music_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fit a small screen with big text', (tester) async {
      _phone(tester, w: 320, h: 640);
      await tester.pumpWidget(
          _app(const DeenTab(), theme: AppTheme.light, textScale: 1.6));
      await _settle(tester);
      // The shortcuts are below the fold on this screen: scroll to them.
      await tester.scrollUntilVisible(find.text('Quran'), 200);
      expect(find.text('Quran'), findsOneWidget);
      // Nothing overflowed (an overflow would be reported as an exception).
      expect(tester.takeException(), isNull);
    });

    testWidgets('fit a small screen in Hindi, to the very bottom', (tester) async {
      _phone(tester, w: 320, h: 640);
      await tester.pumpWidget(_app(const DeenTab(),
          theme: AppTheme.dark, textScale: 1.3, locale: const Locale('hi')));
      await _settle(tester);
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('the Qibla banner', () {
    testWidgets('has the original round dial, at its original size', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      final dial = find.byWidgetPredicate((w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_MiniCompassPainter');
      expect(dial, findsOneWidget);
      expect(tester.getSize(dial), const Size(104, 104));
      // The card around it keeps its words, with the turn prompt on one line.
      expect(find.text('Qibla Direction'), findsOneWidget);
      expect(tester.getSize(find.text('Turn towards Qibla')).height, lessThan(20));
      expect(tester.takeException(), isNull);
    });

    /// A stand-in for the phone's compass: what it is sent is what the app hears.
    MockStreamHandlerEventSink? compass;
    void fakeCompass(WidgetTester tester) {
      const channel = EventChannel('hemanthraj/flutter_compass');
      final messenger = tester.binding.defaultBinaryMessenger;
      compass = null;
      messenger.setMockStreamHandler(channel,
          MockStreamHandler.inline(onListen: (_, events) {
        compass = events;
      }));
      addTearDown(() => messenger.setMockStreamHandler(channel, null));
    }

    testWidgets('says to turn towards the Qibla until the phone faces it',
        (tester) async {
      fakeCompass(tester);
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);
      final qibla = qiblaBearing(_lat, _lng);

      void point(double heading) =>
          compass!.success(<double>[heading, heading, 1]);

      point((qibla + 90) % 360);
      await _settle(tester);
      expect(find.text('Turn towards Qibla'), findsOneWidget);
      expect(find.text('You are facing the Qibla'), findsNothing);

      // (The readings are smoothed, so it takes a few.)
      for (var i = 0; i < 25; i++) {
        point(qibla);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await _settle(tester);
      expect(find.text('You are facing the Qibla'), findsOneWidget);
      expect(find.text('Turn towards Qibla'), findsNothing);
      expect(find.text('from North'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox()); // lets go of the compass
    });

    testWidgets('has nothing to say about turning without a compass',
        (tester) async {
      fakeCompass(tester);
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);
      compass!.error(code: 'none');
      await _settle(tester);
      expect(find.text('Turn towards Qibla'), findsNothing);
      expect(find.text('from North'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('opens the full compass when tapped', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);

      final qibla = qiblaBearing(_lat, _lng).toStringAsFixed(1);
      await tester.tap(find.byKey(const ValueKey('deen-qibla')));
      await tester.pumpAndSettle();

      // The sheet has the angle line and the hint of the old dial card.
      expect(find.text('Qibla angle: $qibla° from North'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('no back arrow', () {
    testWidgets('the header has none; the logo starts at the page margin', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DeenTab(), theme: AppTheme.light));
      await _settle(tester);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
      expect(find.byTooltip('Home'), findsNothing);
      final logo = find.descendant(of: find.byType(AppHeader), matching: find.byType(Image));
      expect(tester.getTopLeft(logo).dx, closeTo(16, 1));
      expect(tester.getTopLeft(find.text('Assalamu Alaikum')).dx, closeTo(16, 1));
      // The mosque runs to the far edge of the screen, past the margin.
      expect(tester.getRect(find.byType(DeenMosqueArt)).right, closeTo(360, 0.5));
      expect(tester.takeException(), isNull);
    });
  });

  group("the app's own design", () {
    testWidgets('the logo sits exactly where Home has it', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MainShell(), theme: AppTheme.light));
      await _settle(tester);

      // The logo of whichever tab is showing (hidden tabs are skipped).
      Rect logo() => tester.getRect(find.descendant(
          of: find.byType(AppHeader), matching: find.byType(Image)));
      Rect header() => tester.getRect(find.byType(AppHeader));
      final homeHeader = header();
      final homeLogo = logo();

      MainShell.tabRequest.value = MainShell.tabDeen;
      await _settle(tester);
      expect(header(), homeHeader);
      expect(logo().topLeft, homeLogo.topLeft);
      expect(logo().height, homeLogo.height);
    });

    for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
      testWidgets('$name: the shared background, card and gradient, no colours '
          'of its own', (tester) async {
        _phone(tester, h: 1400);
        await tester.pumpWidget(_app(const DeenTab(), theme: theme));
        await _settle(tester);

        // Nothing paints over the app's background (and its Chinar leaf).
        expect(
            find.descendant(
                of: find.byType(DeenTab),
                matching: find.byWidgetPredicate((w) =>
                    w is ColoredBox && w.color.a == 1)),
            findsNothing);
        // The prayer times sit on the app's standard card.
        expect(
            find.ancestor(
                of: find.text('Prayer Times'), matching: find.byType(AppCard)),
            findsOneWidget);
        // The cards cover the middle of the page, where the leaf is, so they are
        // thin enough for it to show through.
        for (final card in tester.widgetList<AppCard>(find.descendant(
            of: find.byType(DeenTab), matching: find.byType(AppCard)))) {
          expect(card.color, AppColors.seeThrough(theme.colorScheme));
          expect(card.color!.a, lessThan(0.25));
        }
        // The Qibla card and the Quran banner use the app's forest gradient; the
        // banner's begins in sage.
        for (final (key, colours) in [
          ('deen-qibla', AppGradients.feature.colors),
          ('deen-quran-banner', AppGradients.sageToForest.colors),
        ]) {
          final box = tester.widget<Container>(find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byWidgetPredicate((w) =>
                  w is Container &&
                  (w.decoration as BoxDecoration?)?.gradient != null)));
          final decoration = box.decoration! as BoxDecoration;
          expect((decoration.gradient! as LinearGradient).colors, colours,
              reason: key);
          expect(decoration.borderRadius, BorderRadius.circular(AppRadius.lg),
              reason: key);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the bottom bar', () {
    // The bar's own item (the Deen screen has a "Deen" title too).
    // (Every item carries its name as a tooltip; the selected one shows it too.)
    Finder item(String label) =>
        find.descendant(of: find.byType(FloatingNavBar), matching: find.byTooltip(label));

    int selected(WidgetTester tester) =>
        tester.widget<FloatingNavBar>(find.byType(FloatingNavBar)).selectedIndex;

    Finder items() =>
        find.descendant(of: find.byType(FloatingNavBar), matching: find.byType(Tooltip));

    testWidgets('is on every tab, Deen included', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MainShell(), theme: AppTheme.light));
      await _settle(tester);

      // Home: the bar is there, with its four items.
      expect(find.byType(FloatingNavBar), findsOneWidget);
      expect(items(), findsNWidgets(4));
      expect(selected(tester), MainShell.tabHome);

      // Open Deen as a tapped notification or link would: the bar stays.
      MainShell.tabRequest.value = MainShell.tabDeen;
      await _settle(tester);
      expect(find.byType(DeenTab), findsOneWidget);
      expect(find.byType(FloatingNavBar), findsOneWidget);
      expect(items(), findsNWidgets(4));
      expect(selected(tester), MainShell.tabDeen, reason: 'Deen is the selected item');
      for (final label in ['Home', 'My Business', 'Deen', 'Profile']) {
        expect(item(label), findsOneWidget, reason: label);
      }
      expect(find.text('Prayer Times'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing, reason: 'no back arrow on Deen');
      expect(tester.takeException(), isNull);
    });

    testWidgets('on Deen: the page runs behind the floating bar, with its last item '
        'scrollable clear of it', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MainShell(), theme: AppTheme.light));
      MainShell.tabRequest.value = MainShell.tabDeen;
      await _settle(tester);

      final screenH = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final bar = tester.getRect(find.byType(FloatingNavBar));
      final deen = tester.getRect(find.byType(DeenTab));
      expect(deen.bottom, closeTo(screenH, 0.5), reason: 'no blank strip is held back for the bar');
      expect(bar.bottom, closeTo(screenH, 0.5));
      expect(bar.height, lessThan(80), reason: 'a slim bar, not a big container');

      // Scrolled to its end, the last card sits above the capsule.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await _settle(tester);
      final capsule = tester.getRect(find.byKey(FloatingNavBar.pillKey));
      expect(tester.getBottomLeft(find.text('Duas')).dy, lessThanOrEqualTo(capsule.top));
    });

    testWidgets("the bar's Home takes you home from Deen, and its Deen item comes back",
        (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MainShell(), theme: AppTheme.light));
      MainShell.tabRequest.value = MainShell.tabDeen;
      await _settle(tester);

      await tester.tap(item('Home'));
      await _settle(tester);
      expect(selected(tester), MainShell.tabHome);

      await tester.tap(item('Deen'));
      await _settle(tester);
      expect(selected(tester), MainShell.tabDeen);
      expect(find.text('Prayer Times'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("Android's back button on Deen goes to Home", (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MainShell(), theme: AppTheme.light));
      MainShell.tabRequest.value = MainShell.tabDeen;
      await _settle(tester);

      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(selected(tester), MainShell.tabHome);
    });

    for (final (name, w, h, scale, dark) in [
      ('a small phone with large text', 320.0, 568.0, 1.6, false),
      ('the dark theme', 360.0, 800.0, 1.0, true),
      ('very large text', 360.0, 800.0, 2.0, true),
    ]) {
      testWidgets('Deen with the bar fits: $name', (tester) async {
        _phone(tester, w: w, h: h);
        await tester.pumpWidget(_app(const MainShell(),
            theme: dark ? AppTheme.dark : AppTheme.light, textScale: scale));
        MainShell.tabRequest.value = MainShell.tabDeen;
        await _settle(tester);
        expect(find.byType(FloatingNavBar), findsOneWidget);
        expect(find.byType(DeenTab), findsOneWidget);
        // The page scrolls to its end above the bar.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
        await _settle(tester);
        expect(find.text('Duas'), findsOneWidget);
        expect(tester.getBottomLeft(find.text('Duas')).dy,
            lessThanOrEqualTo(tester.getRect(find.byType(FloatingNavBar)).top));
        expect(tester.takeException(), isNull, reason: 'no overflow');
      });
    }
  });
}
