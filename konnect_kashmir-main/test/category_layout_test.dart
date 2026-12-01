import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/providers/locale_provider.dart';
import 'package:konnect_kashmir/providers/theme_provider.dart';
import 'package:konnect_kashmir/screens/customer_screen.dart';
import 'package:konnect_kashmir/screens/main_shell.dart';
import 'package:konnect_kashmir/services/category_catalog.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/app_widgets.dart';
import 'package:konnect_kashmir/widgets/category_grid_layout.dart';
import 'package:konnect_kashmir/widgets/category_thumbnail.dart';
import 'package:konnect_kashmir/widgets/floating_nav_bar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every service of the catalog on Home, on phones and tablets, at normal and
/// large text: each photo whole, each name in full with no word broken, and
/// every card the same size.

Map<String, dynamic> _catalog() => jsonDecode(
    File('test/fixtures/service_category_catalog_sample.json')
        .readAsStringSync()) as Map<String, dynamic>;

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

/// Opens Home with the whole catalog, "Show all" pressed (unless [expand] is
/// false). With [shell] it is inside the app's tabs, under the floating bar,
/// above [inset] of the phone's own navigation area.
Future<void> _home(
  WidgetTester tester, {
  required double width,
  double textScale = 1,
  String language = 'en',
  bool bold = false,
  double density = 1,
  ThemeData? theme,
  // Tall enough for every card to be laid out.
  double height = 60000,
  bool shell = false,
  double inset = 0,
  bool expand = true,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  SharedPreferences.setMockInitialValues({
    'service_catalog_cache': jsonEncode(_catalog()),
  });
  tester.view.physicalSize = Size(width, height) * density;
  tester.view.devicePixelRatio = density;
  tester.view.padding = FakeViewPadding(bottom: inset * density);
  tester.view.viewPadding = FakeViewPadding(bottom: inset * density);
  addTearDown(tester.view.reset);
  final auth = AuthProvider();
  final lang = await tester.runAsync(LocaleProvider.load);
  final themes = await tester.runAsync(ThemeProvider.load);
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
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale), boldText: bold),
          child: child!,
        ),
        home: shell ? const MainShell() : const CustomerScreen(),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  if (!expand) return;
  final showAll = find.descendant(
      of: find.byType(SectionHeader), matching: find.byType(TextButton));
  await tester.ensureVisible(showAll);
  await tester.pump();
  await tester.tap(showAll);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Every card on screen can be scrolled to where all of it is in view: nothing
/// of the bar at the bottom, or of the search pinned at the top, lies over its
/// photo or its name. And at the very end of the page none is left under the bar.
Future<int> _checkNoCardStaysHidden(WidgetTester tester, String why) async {
  final position = tester
      .state<ScrollableState>(find
          .descendant(
              of: find.byType(CustomerScreen),
              matching: find.byType(Scrollable))
          .first)
      .position;
  position.jumpTo(0);
  await tester.pump();
  final bar = tester.getRect(find.byKey(FloatingNavBar.pillKey));
  final cards = tester
      .widgetList<CardLift>(find.byWidgetPredicate(
          (w) => w is CardLift && '${w.key}'.contains('service-')))
      .toList();
  // Where each card is on the page, taken once, from its top.
  final onPage = [
    for (final c in cards) tester.getRect(find.byWidget(c)),
  ];
  for (var i = 0; i < cards.length; i++) {
    // Bring the card's foot to just above the bar.
    position.jumpTo((onPage[i].bottom - (bar.top - 12))
        .clamp(0.0, position.maxScrollExtent));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final card = find.byWidget(cards[i]);
    final at = tester.getRect(card);
    final what = '$why ${cards[i].key}';
    expect(at.bottom, lessThanOrEqualTo(bar.top + 0.5), reason: what);
    final target = tester.renderObject(card);
    for (final point in [
      at.topCenter + const Offset(0, 2),
      at.center,
      at.bottomCenter - const Offset(0, 2),
    ]) {
      expect(
          tester.hitTestOnBinding(point).path.any((e) => e.target == target),
          isTrue,
          reason: '$what: something lies over it at $point');
    }
  }
  for (var i = 0; i < 4; i++) {
    position.jumpTo(position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 100));
  }
  for (final c in cards) {
    final card = find.byWidget(c);
    if (card.evaluate().isEmpty) continue;
    expect(tester.getRect(card).bottom, lessThanOrEqualTo(bar.top + 0.5),
        reason: '$why ${c.key}: under the bar at the end of the page');
  }
  expect(tester.takeException(), isNull, reason: why);
  return cards.length;
}

/// The lines [paragraph] is drawn on.
List<String> _lines(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: paragraph.text,
    textAlign: paragraph.textAlign,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    locale: paragraph.locale,
    strutStyle: paragraph.strutStyle,
    textWidthBasis: paragraph.textWidthBasis,
    textHeightBehavior: paragraph.textHeightBehavior,
  )..layout(
      minWidth: paragraph.constraints.minWidth,
      maxWidth: paragraph.constraints.maxWidth);
  final text = paragraph.text.toPlainText();
  final lines = <String>[];
  var at = 0;
  while (at < text.length) {
    final end = painter.getLineBoundary(TextPosition(offset: at)).end;
    final to = end > at ? end : at + 1;
    lines.add(text.substring(at, to));
    at = to;
  }
  painter.dispose();
  return lines;
}

/// Whether a word is split between two lines.
bool _brokeAWord(List<String> lines) {
  for (var i = 0; i + 1 < lines.length; i++) {
    final a = lines[i], b = lines[i + 1];
    if (!(a.endsWith(' ') ||
        b.startsWith(' ') ||
        a.endsWith('/') ||
        a.endsWith('-'))) {
      return true;
    }
  }
  return false;
}

/// Checks every card on screen; returns what the grid came out as.
({int columns, Size card, int mostLines}) _checkEveryCard(
    WidgetTester tester, double width, String why) {
  expect(tester.takeException(), isNull, reason: why);
  final cards = find.byWidgetPredicate((w) =>
      w is CardLift && '${w.key}'.contains('service-'));
  final all = tester.widgetList<CardLift>(cards).toList();
  expect(all.length, CategoryCatalog.parse(_catalog())!.categories.length,
      reason: '$why: every service has its card');

  final sizes = <String>{};
  final photoSizes = <String>{};
  final nameStrips = <String>{};
  // The heights of the cards in each row (a row is the cards with one top).
  final rows = <String, List<double>>{};
  final lefts = <int>{};
  var mostLines = 0;
  late Size size;
  for (final widget in all) {
    final card = find.byWidget(widget);
    final at = tester.getRect(card);
    final what = '$why ${widget.key}';
    size = at.size;
    sizes.add('${at.width.toStringAsFixed(2)}x${at.height.toStringAsFixed(2)}');
    lefts.add(at.left.round());
    // Nothing off the sides of the screen.
    expect(at.left, greaterThanOrEqualTo(0), reason: what);
    expect(at.right, lessThanOrEqualTo(width + 0.01), reason: what);
    // Never shrunk small to fit.
    expect(at.width, greaterThanOrEqualTo(100), reason: what);
    // The same rounded corners on all, clipping the photo; a solid card.
    final surface = tester.widget<Material>(
        find.descendant(of: card, matching: find.byType(Material)).first);
    expect(surface.borderRadius, BorderRadius.circular(AppRadius.sm),
        reason: what);
    expect(surface.clipBehavior, Clip.antiAlias, reason: what);
    expect(surface.color!.a, 1.0, reason: '$what: nothing shows through');

    // The photo: edge to edge at the top, the same shape on every card.
    final photo = tester.getRect(
        find.descendant(of: card, matching: find.byType(CategoryThumbnail)));
    expect(photo.left, closeTo(at.left, 0.01), reason: what);
    expect(photo.top, closeTo(at.top, 0.01), reason: what);
    expect(photo.right, closeTo(at.right, 0.01), reason: what);
    expect(photo.height, closeTo(photo.width * 0.88, 0.01), reason: what);
    photoSizes.add(
        '${photo.width.toStringAsFixed(2)}x${photo.height.toStringAsFixed(2)}');
    nameStrips.add((at.bottom - photo.bottom).toStringAsFixed(2));
    (rows[at.top.toStringAsFixed(1)] ??= []).add(at.height);

    // The name: all of it, under the photo, inside the card.
    final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: card, matching: find.byType(RichText)));
    final name = paragraph.localToGlobal(Offset.zero) & paragraph.size;
    expect(name.top, greaterThanOrEqualTo(photo.bottom + 4), reason: what);
    expect(name.bottom, lessThanOrEqualTo(at.bottom - 4), reason: what);
    expect(name.left, greaterThanOrEqualTo(at.left + 1.99), reason: what);
    expect(name.right, lessThanOrEqualTo(at.right - 1.99), reason: what);
    // In the middle of the strip, up and down and across, on one line or two.
    expect(name.top - photo.bottom, closeTo(at.bottom - name.bottom, 1),
        reason: '$what: not centred up and down');
    expect(name.center.dx, closeTo(at.center.dx, 0.5),
        reason: '$what: not centred across');
    expect(paragraph.textAlign, TextAlign.center, reason: what);
    expect(paragraph.maxLines, isNull, reason: '$what: no line limit');
    expect(paragraph.size.height + 0.01,
        greaterThanOrEqualTo(paragraph.getMinIntrinsicHeight(name.width)),
        reason: '$what: nothing clipped');
    final lines = _lines(paragraph);
    expect(_brokeAWord(lines), isFalse,
        reason: '$what: a word is split: ${lines.join(' | ')}');
    final drawn = lines.where((l) => l.trim().isNotEmpty).length;
    if (drawn > mostLines) mostLines = drawn;
  }
  expect(sizes.length, 1, reason: '$why: every card the same size: $sizes');
  expect(photoSizes.length, 1,
      reason: '$why: every photo the same size: $photoSizes');
  expect(nameStrips.length, 1,
      reason: '$why: every name strip the same height: $nameStrips');
  for (final row in rows.entries) {
    expect(row.value.toSet().length, 1,
        reason: '$why: row at ${row.key} is uneven: ${row.value}');
    expect(row.value.length, lessThanOrEqualTo(lefts.length), reason: why);
  }
  return (columns: lefts.length, card: size, mostLines: mostLines);
}

const _phones = [320.0, 360.0, 375.0, 393.0, 411.0, 430.0];
const _tablets = [600.0, 768.0, 800.0, 1024.0, 1280.0];

void main() {
  testWidgets('the check itself notices a word split in two', (tester) async {
    await tester.runAsync(_loadRoboto);
    Future<List<String>> at(double width) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Material(
          child: Center(
            child: SizedBox(
              width: width,
              child:
                  const Text('Waterproofing', style: TextStyle(fontSize: 12)),
            ),
          ),
        ),
      ));
      return _lines(tester.renderObject<RenderParagraph>(find.byType(RichText)));
    }

    expect(_brokeAWord(await at(60)), isTrue);
    expect(_brokeAWord(await at(120)), isFalse);
  });

  testWidgets('cards are never shrunk to fit a narrow phone, a word split, or '
      'a name pushed to a third line while there is another way',
      (tester) async {
    await tester.runAsync(_loadRoboto);
    // 328: the room on a phone 360 wide; 288: on one 320 wide.
    CategoryGridLayout fit(String name,
            {double width = 328, double scale = 1}) =>
        CategoryGridLayout.fit(
          width: width,
          names: ['Plumber', name],
          style: const TextStyle(
              fontFamily: 'Roboto',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.15),
          textScaler: TextScaler.linear(scale),
          textDirection: TextDirection.ltr,
        );

    expect(fit('Waterproofing').columns, 3);
    // Three on the narrowest phone would be 91 wide each: two, much larger.
    final narrow = fit('Waterproofing', width: 288);
    expect(narrow.columns, 2);
    expect(narrow.cardWidth, 140);
    // A word too long for a third of the room, or large text.
    expect(fit('Waterproofingservices').columns, 2);
    expect(fit('Waterproofing', scale: 1.5).columns, 2);
    // A name that would take three lines gets wider cards...
    const long = 'Insurance and Property Agents or Brokers';
    expect(fit(long).columns, 2);
    expect(fit(long).nameHeight, fit('Plumber').nameHeight);
    // ...and one too long even for those keeps two across and grows down.
    final veryLong =
        fit('Home and office deep cleaning, sanitising and pest control '
            'service for every room');
    expect(veryLong.columns, 2);
    expect(veryLong.nameHeight, greaterThan(fit('Plumber').nameHeight));
  });

  for (final scale in [1.0, 1.15, 1.3, 1.5, 2.0]) {
    testWidgets('all services on every phone and tablet width, text x$scale',
        (tester) async {
      await tester.runAsync(_loadRoboto);
      final out = <String>[];
      final columns = <double, int>{};
      for (final width in [..._phones, ..._tablets]) {
        await _home(tester, width: width, textScale: scale);
        final grid = _checkEveryCard(tester, width, 'x$scale ${width.round()}');
        columns[width] = grid.columns;
        out.add('${width.round()}: ${grid.columns} across, card '
            '${grid.card.width.round()}x${grid.card.height.round()}, '
            'names up to ${grid.mostLines} lines');
        // Two lines at most, up to text half as large again. (At double size
        // a few names take three: the cards stay two or more across.)
        expect(grid.mostLines, lessThanOrEqualTo(scale <= 1.5 ? 2 : 3),
            reason: '${width.round()}');
      }
      debugPrint('LAYOUT x$scale\n  ${out.join('\n  ')}');
      if (scale == 1) {
        expect(columns, {
          for (final w in _phones) w: w == 320 ? 2 : 3,
          600: 4,
          768: 4,
          800: 4,
          1024: 5,
          1280: 6,
        });
      }
    });
  }

  for (final language in ['hi', 'ur']) {
    testWidgets('all services in $language, light and dark, normal and large '
        'text', (tester) async {
      await tester.runAsync(_loadRoboto);
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final width in [320.0, 411.0, 800.0]) {
          await _home(tester,
              width: width,
              textScale: scale,
              language: language,
              theme: scale > 1 ? AppTheme.dark : null);
          _checkEveryCard(tester, width, '$language x$scale ${width.round()}');
        }
      }
    });
  }

  // The phone's own navigation area: none, a gesture handle, an iPhone's home
  // indicator, three buttons.
  for (final (width, height, textScale, inset) in [
    (320.0, 640.0, 1.0, 0.0),
    (360.0, 740.0, 1.0, 48.0),
    (411.0, 915.0, 1.0, 24.0),
    (390.0, 844.0, 1.3, 34.0),
    (360.0, 640.0, 2.0, 48.0),
    (800.0, 1280.0, 1.0, 16.0),
  ]) {
    testWidgets(
        'no service stays hidden behind the bottom bar: '
        '${width.round()}x${height.round()}, text x$textScale, '
        'navigation area ${inset.round()}', (tester) async {
      await tester.runAsync(_loadRoboto);
      for (final expand in [false, true]) {
        await _home(tester,
            width: width,
            height: height,
            textScale: textScale,
            inset: inset,
            shell: true,
            expand: expand);
        final n = await _checkNoCardStaysHidden(
            tester, expand ? 'all services' : 'collapsed');
        expect(n, expand ? 92 : greaterThanOrEqualTo(2));
      }
    });
  }

  testWidgets('with the phone\'s bold text setting, and at other screen '
      'densities', (tester) async {
    await tester.runAsync(_loadRoboto);
    for (final width in [320.0, 411.0, 800.0]) {
      await _home(tester, width: width, bold: true);
      _checkEveryCard(tester, width, 'bold ${width.round()}');
    }
    Size? first;
    for (final density in [1.0, 2.0, 2.625, 3.0, 3.5]) {
      await _home(tester, width: 411, density: density);
      final grid = _checkEveryCard(tester, 411, 'density $density');
      first ??= grid.card;
      expect(grid.card.width, closeTo(first.width, 0.01));
      expect(grid.card.height, closeTo(first.height, 0.01));
    }
  });
}
