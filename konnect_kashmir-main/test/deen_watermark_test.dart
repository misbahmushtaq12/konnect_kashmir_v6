import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/screens/deen/deen_art.dart';
import 'package:konnect_kashmir/screens/deen/deen_tab.dart';
import 'package:konnect_kashmir/screens/deen/weather_service.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/app_background.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Deen screen's big decorations must never get in the way of the words: the
/// greeting is read over the mosque, so every line of it is checked against the
/// darkest (light theme) or brightest (dark) bit of the drawing under it.

double _luminance(double r, double g, double b) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
}

double _contrast(Color ink, Color under) {
  final on = Color.alphaBlend(ink, under);
  final a = _luminance(on.r, on.g, on.b);
  final b = _luminance(under.r, under.g, under.b);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

Future<void> _loadRoboto() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    loader.addFont(File('$dir/Roboto-$w.ttf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

/// A signed-in person named [name], and a saved place with today's prayers.
Map<String, Object> _saved(String name) {
  final d = DateTime.now();
  return {
    'access_token': 'sample',
    'user_phone': '9000000000',
    'user_id': 'u1',
    'user_name': name,
    'user_role': 'user',
    'token_expires_at':
        d.add(const Duration(days: 30)).millisecondsSinceEpoch,
    'cust_lat': 34.1,
    'cust_lng': 74.8,
    'cust_loc_at': d.millisecondsSinceEpoch,
    'place_34.1_74.8': 'Srinagar, Jammu & Kashmir',
    'prayer_${d.year}${d.month}${d.day}_34.1_74.8_m1_s1': jsonEncode({
      'fajr': '05:15',
      'dhuhr': '12:16',
      'asr': '16:13',
      'maghrib': '17:52',
      'isha': '19:16',
      'hijri': '8 Jumada al-ula 1448',
    }),
  };
}

/// The worst contrast of each line of the greeting against the mosque.
Future<Map<String, double>> _greetingOverMosque(
  WidgetTester tester, {
  required ThemeData theme,
  required Locale locale,
  required double width,
  required double textScale,
  required String name,
}) async {
  SharedPreferences.setMockInitialValues(_saved(name));
  tester.view.physicalSize = Size(width, 820);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // No compass in tests.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('hemanthraj/flutter_compass'), (_) async => null);
  final auth = AuthProvider();
  await tester.runAsync(auth.restoreSession);

  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<LiveSync>.value(value: LiveSync(AuthProvider())),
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
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const Scaffold(body: DeenTab()),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }

  final art = find.byType(DeenMosqueArt);
  final artRect = tester.getRect(art);
  final greeting =
      find.ancestor(of: art, matching: find.byType(Stack)).first;
  final direction = Directionality.of(tester.element(art));

  // Each line of words in the greeting: where its letters are, and their colour.
  final lines = <({String words, Color ink, List<Rect> boxes})>[];
  for (final element in find
      .descendant(of: greeting, matching: find.byType(RichText))
      .evaluate()) {
    final p = element.renderObject! as RenderParagraph;
    final words = p.text.toPlainText();
    final to = p.getTransformTo(null);
    lines.add((
      words: words,
      ink: p.text.style!.color!,
      boxes: [
        for (final box in p.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: words.length)))
          MatrixUtils.transformRect(to, box.toRect()),
      ],
    ));
  }
  expect(lines, isNotEmpty);
  expect(tester.takeException(), isNull);

  // The mosque on its own, the same size, over the plain page.
  final boundary = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    home: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: AppColors.baseBg(theme),
            child: SizedBox(
              width: artRect.width,
              height: artRect.height,
              child: const DeenMosqueArt(),
            ),
          ),
        ),
      ),
    ),
  ));
  late ByteData pixels;
  late int w, h;
  await tester.runAsync(() async {
    final ui.Image image = await (boundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary)
        .toImage();
    w = image.width;
    h = image.height;
    pixels = (await image.toByteData())!;
    image.dispose();
  });

  final worst = <String, double>{};
  for (final line in lines) {
    var low = 21.0;
    for (final box in line.boxes) {
      final over = box.intersect(artRect).shift(-artRect.topLeft);
      // (Whole pixels only: the picture's last row and column may be half
      // covered, and read darker than they look.)
      for (var y = math.max(0, over.top.floor());
          y < math.min(artRect.height.floorToDouble(), over.bottom);
          y++) {
        for (var x = math.max(0, over.left.floor());
            x < math.min(artRect.width.floorToDouble(), over.right);
            x++) {
          final at = (y * w + x) * 4;
          assert(pixels.getUint8(at + 3) == 255);
          final under = Color.fromARGB(255, pixels.getUint8(at),
              pixels.getUint8(at + 1), pixels.getUint8(at + 2));
          low = math.min(low, _contrast(line.ink, under));
        }
      }
    }
    // A line clear of the drawing is read against the plain page.
    worst[line.words] =
        math.min(low, _contrast(line.ink, AppColors.baseBg(theme)));
  }
  return worst;
}

void main() {
  setUpAll(_loadRoboto);
  setUp(() {
    WeatherService.reset();
    WeatherService.get = (_) async => throw Exception('offline');
  });
  tearDown(WeatherService.reset);

  testWidgets('on the Deen screens the leaf is faded, and only the leaf: a '
      'plain page keeps its colour', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final page = AppColors.baseBg(theme);
      // The leaf at its strongest, as the background draws it.
      final leaf = Color.alphaBlend(
          AppColors.primary.withValues(
              alpha: theme.brightness == Brightness.dark
                  ? leafOpacityDark
                  : leafOpacityLight),
          page);
      final wash = page.withValues(alpha: deenLeafFade);
      // (To within far less than one of the 255 steps a screen can show.)
      final washed = Color.alphaBlend(wash, page);
      for (final (a, b) in [
        (washed.r, page.r),
        (washed.g, page.g),
        (washed.b, page.b),
      ]) {
        expect(a, closeTo(b, 0.0005));
      }
      final softened = Color.alphaBlend(wash, leaf);
      final before = _contrast(leaf, page), after = _contrast(softened, page);
      expect(after, lessThan(before), reason: '${theme.brightness}');
      expect(after, greaterThan(1.02), reason: 'the leaf is still there');
      // Even small grey words read where they cross it.
      expect(_contrast(theme.colorScheme.mutedInk, softened),
          greaterThan(4.5));

      await tester.pumpWidget(Theme(
        data: theme,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: DeenBackdrop(child: SizedBox.expand()),
        ),
      ));
      expect(
          tester.widget<ColoredBox>(find.byType(ColoredBox)).color, wash);
    }
  });

  testWidgets('nothing behind the screen shows through any of the five prayer '
      'boxes, while it still shows around them', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('hemanthraj/flutter_compass'), (_) async => null);
    SharedPreferences.setMockInitialValues(_saved('Sample'));
    final auth = AuthProvider();
    await tester.runAsync(auth.restoreSession);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      // The screen laid over [behind], which stands in for the Chinar leaf.
      Future<(ByteData, List<Rect>)> render(Color behind) async {
        final boundary = GlobalKey();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<LiveSync>.value(
                value: LiveSync(AuthProvider())),
          ],
          child: MaterialApp(
            theme: theme,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: behind,
                child: const Scaffold(body: DeenTab()),
              ),
            ),
          ),
        ));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        final boxes = [
          for (var i = 0; i < 5; i++)
            tester.getRect(find.byKey(ValueKey('deen-prayer-$i')))
        ];
        late ByteData pixels;
        await tester.runAsync(() async {
          final image = await (boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
          pixels = (await image.toByteData())!;
          image.dispose();
        });
        return (pixels, boxes);
      }

      final (plain, boxes) = await render(AppColors.baseBg(theme));
      final (loud, _) = await render(const Color(0xFFFF00FF));
      int at(ByteData d, int x, int y) => d.getUint32((y * 390 + x) * 4);

      for (var i = 0; i < 5; i++) {
        // All of the box but its outermost, smoothed, pixel: border included.
        final inside = RRect.fromRectAndRadius(
                boxes[i], const Radius.circular(AppRadius.sm))
            .deflate(1);
        var checked = 0, changed = 0;
        for (var y = boxes[i].top.floor(); y < boxes[i].bottom.ceil(); y++) {
          for (var x = boxes[i].left.floor(); x < boxes[i].right.ceil(); x++) {
            if (!inside.contains(Offset(x + 0.5, y + 0.5))) continue;
            checked++;
            if (at(plain, x, y) != at(loud, x, y)) changed++;
          }
        }
        expect(checked, greaterThan(3000), reason: 'prayer $i');
        expect(changed, 0,
            reason: '${theme.brightness.name}: prayer $i lets it through');
      }
      // Between two boxes the background is still there to be seen.
      final gapX = (boxes[0].right + 1.5).floor();
      final gapY = boxes[0].center.dy.floor();
      expect(at(loud, gapX, gapY), isNot(at(plain, gapX, gapY)),
          reason: theme.brightness.name);
    }
  });

  testWidgets('every line of the greeting reads over the mosque, in each '
      'language, on narrow phones and with large text', (tester) async {
    final report = <String>[];
    var lowest = 21.0;
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final (lang, width, scale, name) in [
        ('en', 390.0, 1.0, 'Sample'),
        ('en', 360.0, 1.0, 'Mohammadmusharraf'),
        ('en', 360.0, 1.3, 'Sample'),
        ('en', 320.0, 1.6, 'Mohammadmusharraf'),
        ('en', 412.0, 2.0, 'Sample'),
        ('hi', 360.0, 1.0, 'Sample'),
        ('hi', 320.0, 1.3, 'Sample'),
        ('ur', 360.0, 1.0, 'Sample'),
        ('ur', 320.0, 1.3, 'Sample'),
      ]) {
        final worst = await _greetingOverMosque(tester,
            theme: theme,
            locale: Locale(lang),
            width: width,
            textScale: scale,
            name: name);
        worst.forEach((words, ratio) {
          lowest = math.min(lowest, ratio);
          if (ratio < 4.5) {
            report.add('${theme.brightness.name} $lang ${width.toInt()} '
                'x$scale "$words": ${ratio.toStringAsFixed(2)}');
          }
        });
      }
    }
    debugPrint('lowest contrast: ${lowest.toStringAsFixed(2)}');
    expect(report, isEmpty, reason: report.join('\n'));
  });
}
