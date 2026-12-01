import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How Home's grid of services is laid out: in the room there is, with these
/// names, at the user's text size.
///
/// A card is its photo across the card's whole width, a little shorter than it
/// is wide, and under it a strip for the name. Every card is the same size.
class CategoryGridLayout {
  const CategoryGridLayout._(this.columns, this.cardWidth, this.nameHeight);

  final int columns;
  final double cardWidth;

  /// The strip under the photo: tall enough for the longest name, in full.
  final double nameHeight;

  /// The photo's height for each unit of width. The photos are square, so 12% of
  /// a photo's height is trimmed (never squashed): the cards are shorter and the
  /// list quicker to scroll.
  static const double photoHeightPerWidth = 0.88;

  double get photoHeight => cardWidth * photoHeightPerWidth;
  double get cardHeight => photoHeight + nameHeight;

  /// Between cards, across and down.
  static const double spacing = 8;

  /// Around a name: at its sides (a name is centred, so only its longest word
  /// ever comes this near the edge), and above and below it.
  static const double nameSidePadding = 2;
  static const double nameEndPadding = 8;

  /// Where there is much room (a tablet) a card is about this wide.
  static const double _comfortableWidth = 130;

  /// A phone has three cards to a row only where that leaves each this wide. A
  /// narrower one has two, so that the photos are not shrunk to fit it.
  static const double _narrowestForThree = 100;
  static const int _mostColumns = 6;

  static const int _nameLines = 2;

  /// The layout for [width], showing [names] in [style] (the whole style the
  /// names are drawn with). There are fewer, wider cards than the room asks for
  /// whenever that is what it takes (a long name, a small phone, large text): to
  /// keep every word in one piece, and to keep every name to two lines. For two
  /// lines alone it does not go below two across; the name strip grows instead.
  factory CategoryGridLayout.fit({
    required double width,
    required Iterable<String> names,
    required TextStyle style,
    required TextScaler textScaler,
    required TextDirection textDirection,
    Locale? locale,
    TextHeightBehavior? textHeightBehavior,
  }) {
    final painter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: textDirection,
      textScaler: textScaler,
      locale: locale,
      textHeightBehavior: textHeightBehavior,
    );
    double measure(String text, [double maxWidth = double.infinity]) {
      painter.text = TextSpan(text: text, style: style);
      painter.layout(maxWidth: maxWidth);
      return painter.height;
    }

    // The widest piece of any name that cannot be broken: its longest word.
    var longestWord = 0.0;
    for (final name in names) {
      measure(name);
      longestWord = math.max(longestWord, painter.minIntrinsicWidth);
    }

    double cardWidth(int columns) =>
        math.max(0, (width - spacing * (columns - 1)) / columns);
    double nameWidth(int columns) =>
        math.max(0, cardWidth(columns) - 2 * nameSidePadding);
    var columns = ((width + spacing) / (_comfortableWidth + spacing))
        .floor()
        .clamp(2, _mostColumns);
    if (columns == 2 && cardWidth(3) >= _narrowestForThree) columns = 3;

    while (columns > 1 && nameWidth(columns) < longestWord + 1) {
      columns--;
    }
    bool tooManyLines(String name) {
      measure(name, nameWidth(columns));
      return painter.computeLineMetrics().length > _nameLines;
    }

    while (columns > 2 && names.any(tooManyLines)) {
      columns--;
    }

    // Room for two lines at least, so that the cards look alike.
    var tallest = measure('A\nA');
    for (final name in names) {
      tallest = math.max(tallest, measure(name, nameWidth(columns)));
    }
    painter.dispose();

    return CategoryGridLayout._(columns, cardWidth(columns),
        tallest.ceilToDouble() + 2 * nameEndPadding);
  }
}
