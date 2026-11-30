import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';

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

      test('body and secondary text read on every background', () {
        backgrounds.forEach((where, bg) {
          expect(_contrast(cs.onSurface, bg), greaterThan(7),
              reason: 'text on $where');
          final muted = _on(cs.onSurface.withValues(alpha: 0.66), bg);
          expect(_contrast(muted, bg), greaterThan(4.5),
              reason: 'secondary text on $where');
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
      });

      test('text on what the green itself fills', () {
        // Material controls (switch, checkbox...) draw onPrimary on primary.
        expect(_contrast(cs.onPrimary, cs.primary), greaterThan(4.5));
      });
    });
  }

  test('white reads on the forest buttons and cards, from end to end', () {
    for (final fill in [AppColors.primary, AppColors.primaryDark]) {
      expect(_contrast(Colors.white, fill), greaterThan(4.5));
    }
    // The Quran card: its words begin about two fifths of the way across.
    final underWords =
        Color.lerp(AppColors.sageDeep, AppColors.primary, 0.38 / 0.5)!;
    expect(_contrast(Colors.white, underWords), greaterThan(4.5));
  });

  test('forest ink reads on the pale sage of what is picked out', () {
    expect(_contrast(AppColors.lightText, AppColors.sageTint), greaterThan(7));
    expect(_contrast(AppColors.primary, AppColors.sageTint), greaterThan(4.5));
  });

  test('nothing of the old teal is left in the theme', () {
    for (final c in [
      AppColors.primary,
      AppColors.primaryDark,
      AppColors.primaryLight,
      AppColors.lightBg,
      AppColors.darkBg,
      AppColors.darkSurface,
    ]) {
      // Teal leans to blue; forest, sage and ivory do not.
      expect(c.b, lessThan(c.g), reason: '$c');
    }
  });
}
