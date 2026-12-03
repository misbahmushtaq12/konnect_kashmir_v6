import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/screens/customer_screen.dart';
import 'package:konnect_kashmir/screens/deen/deen_art.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/app_background.dart';

/// The Chinar leaf behind the screens: plainly there, but never in the way of
/// the words.

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('the light leaf is clearly stronger than the old faint one', () {
    expect(leafOpacityLight, greaterThanOrEqualTo(0.12));
    expect(leafOpacityDark, 0.30, reason: 'the dark leaf was not changed');
  });

  test('behind Home and Deen, where it is softened, it is still plainly there',
      () {
    // What is left of the leaf after the screen's own fade.
    for (final fade in [homeLeafFade, deenLeafFade]) {
      expect(leafOpacityLight * (1 - fade), greaterThanOrEqualTo(0.1));
    }
  });

  test('small grey words still read where they cross the leaf at its '
      'strongest', () {
    final leaf = Color.alphaBlend(
        AppColors.primary.withValues(alpha: leafOpacityLight),
        AppColors.lightBg);
    final cs = AppTheme.light.colorScheme;
    for (final (name, ink) in [
      ('muted', cs.mutedInk),
      ('body', cs.bodyInk),
      ('heading', cs.onSurface),
    ]) {
      expect(_contrast(ink, leaf), greaterThanOrEqualTo(4.5), reason: name);
    }
  });

  testWidgets('the background draws the leaf with exactly those strengths',
      (tester) async {
    for (final (theme, strength) in [
      (AppTheme.light, leafOpacityLight),
      (AppTheme.dark, leafOpacityDark),
    ]) {
      await tester.pumpWidget(Theme(
        data: theme,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: AppBackground(child: SizedBox.expand()),
        ),
      ));
      final leaf = tester.widget<Image>(find.byType(Image));
      expect(leaf.opacity!.value, strength, reason: '${theme.brightness}');
    }
  });
}
