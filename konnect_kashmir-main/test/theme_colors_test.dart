import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/category_meta.dart';

/// The forest-and-cream palette, checked for readability. Ratios follow WCAG:
/// 4.5 for ordinary text, 3 for large text, icons and lines that matter.

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a), y = _luminance(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// [top] as it looks over [under].
Color _on(Color top, Color under) => Color.alphaBlend(top, under);

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    group('$name theme', () {
      final cs = theme.colorScheme;
      final page = AppColors.baseBg(theme);
      final card = _on(cs.surface, page);
      final solid = AppColors.solid(cs);
      final backgrounds = {'page': page, 'card': card, 'sheet': solid};
      // What is picked out sits on a card or on the page.
      final picked = {
        'picked card': _on(cs.selectedFill, card),
        'picked on the page': _on(cs.selectedFill, page),
      };

      test('headings, body text and secondary text read, in that order', () {
        final everywhere = {...backgrounds, ...picked};
        everywhere.forEach((where, bg) {
          final heading = _contrast(cs.onSurface, bg);
          final body = _contrast(cs.bodyInk, bg);
          final muted = _contrast(cs.mutedInk, bg);
          expect(heading, greaterThan(7), reason: 'headings on $where');
          expect(body, greaterThan(6.5), reason: 'body text on $where');
          expect(muted, greaterThan(4.5), reason: 'secondary text on $where');
          expect(heading, greaterThan(body), reason: where);
          expect(body, greaterThan(muted), reason: where);
        });
      });

      test('the green of links, labels and icons reads on every background, '
          'and on its own pale tint', () {
        backgrounds.forEach((where, bg) {
          expect(_contrast(cs.primary, bg), greaterThan(4.5),
              reason: 'green on $where');
          final chip = _on(cs.primary.withValues(alpha: 0.15), bg);
          expect(_contrast(cs.primary, chip), greaterThan(4.5),
              reason: 'green on its tint over $where');
        });
        picked.forEach((where, bg) {
          expect(_contrast(cs.primary, bg), greaterThan(4.5), reason: where);
        });
      });

      test('three levels of icon: all can be made out', () {
        backgrounds.forEach((where, bg) {
          // The medium green also labels the outlined buttons.
          expect(_contrast(cs.iconSoft, bg), greaterThan(4.5),
              reason: 'supporting green on $where');
          expect(_contrast(cs.iconFaint, bg), greaterThan(3),
              reason: 'faint icons on $where');
        });
        expect(cs.iconSoft, isNot(cs.primary));
        expect(cs.iconFaint, isNot(cs.iconSoft));
      });

      test('a card stands a little off the page, with a line and a lift', () {
        expect(_luminance(card), greaterThan(_luminance(page)));
        expect(cs.cardLine.a, greaterThan(0));
        expect(cs.cardShadow, isNotEmpty);
      });

      test('text on what the green itself fills', () {
        // Material controls (switch, checkbox...) draw onPrimary on primary.
        expect(_contrast(cs.onPrimary, cs.primary), greaterThan(4.5));
      });
    });
  }

  test('white reads on the forest buttons and cards, from end to end', () {
    for (final fill in [
      ...AppGradients.feature.colors,
      ...AppGradients.action.colors,
    ]) {
      expect(_contrast(Colors.white, fill), greaterThan(4.5), reason: '$fill');
    }
    // The Quran card: its words begin about two fifths of the way across.
    final underWords =
        Color.lerp(AppColors.sageDeep, AppColors.primary, 0.38 / 0.5)!;
    expect(_contrast(Colors.white, underWords), greaterThan(4.5));
  });

  testWidgets('the main button gradient is only on forest-filled buttons',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(children: [
            ElevatedButton(
                key: const Key('main'),
                onPressed: () {},
                child: const Text('a')),
            const ElevatedButton(
                key: Key('off'), onPressed: null, child: Text('b')),
            // Colours of their own, which the theme's gradient must not cover.
            ElevatedButton(
                key: const Key('red'),
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.danger),
                child: const Text('c')),
            ElevatedButton(
                key: const Key('done'),
                onPressed: () {},
                style: AppButtons.withBg(AppButtons.primary, AppColors.success),
                child: const Text('d')),
            ElevatedButton(
                key: const Key('outline'),
                onPressed: () {},
                style: AppButtons.secondaryOf(context),
                child: const Text('e')),
          ]),
        ),
      ),
    ));

    Decoration? sheenOf(String key) => tester
        .widget<Ink>(find.descendant(
            of: find.byKey(Key(key)), matching: find.byType(Ink)))
        .decoration;

    final sheen = sheenOf('main')! as ShapeDecoration;
    expect(sheen.gradient, AppGradients.action);
    // In the button's rounded shape, so no square corners show; no side, which
    // would push the label.
    final shape = sheen.shape as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(AppRadius.md));
    expect(shape.side, BorderSide.none);
    for (final flat in ['off', 'red', 'done', 'outline']) {
      expect(sheenOf(flat), const BoxDecoration(), reason: flat);
    }
  });

  testWidgets('a card is lifted only outside it, so a see-through card is not '
      'dimmed', (tester) async {
    debugDisableShadows = false;
    final boundary = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: boundary,
          child: const ColoredBox(
            color: Colors.white,
            child: SizedBox(
              width: 200,
              height: 200,
              child: Center(
                child: SizedBox(
                  width: 120,
                  height: 120,
                  child: DecoratedBox(
                    decoration: LiftedBoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(22)),
                      lift: [
                        BoxShadow(
                            color: Colors.black,
                            blurRadius: 16,
                            offset: Offset(0, 4)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));

    late ByteData pixels;
    await tester.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage();
      pixels = (await image.toByteData())!;
      image.dispose();
    });
    int red(int x, int y) => pixels.getUint8((y * 200 + x) * 4);

    // The card runs from 40 to 160: all of its inside is untouched...
    for (var x = 44; x <= 156; x += 8) {
      for (var y = 62; y <= 138; y += 4) {
        expect(red(x, y), 255, reason: 'inside at $x,$y');
      }
    }
    expect(red(100, 44), 255);
    expect(red(100, 156), 255);
    // ...and just below it there is a shadow.
    expect(red(100, 163), lessThan(235));
    debugDisableShadows = true;
  });

  test('every service colour can be made out on a card, light and dark', () {
    // The colours new services are given, whatever their names.
    final colours = {
      for (var c = 97; c < 123; c++)
        CategoryMeta.dynamicColor(String.fromCharCode(c)),
    };
    expect(colours.length, greaterThan(8), reason: 'services stay distinct');
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final card =
          _on(theme.colorScheme.surface, AppColors.baseBg(theme));
      for (final colour in colours) {
        final ink = CategoryMeta(Icons.circle, colour)
            .inkOn(theme.brightness);
        expect(_contrast(ink, card), greaterThan(3),
            reason: '$colour, ${theme.brightness.name}');
      }
    }
  });

  test('forest ink reads on the pale sage of what is picked out', () {
    expect(_contrast(AppColors.lightText, AppColors.sageTint), greaterThan(7));
    expect(_contrast(AppColors.primary, AppColors.sageTint), greaterThan(4.5));
  });

  test('nothing of the old teal is left in the theme', () {
    for (final c in [
      AppColors.primary,
      AppColors.primaryDark,
      AppColors.primaryLift,
      AppColors.primaryLight,
      AppColors.secondary,
      AppColors.secondaryLight,
      AppColors.lightBg,
      AppColors.darkBg,
      AppColors.darkSurface,
    ]) {
      // Teal leans to blue; forest, sage and ivory do not.
      expect(c.b, lessThan(c.g), reason: '$c');
    }
  });
}
