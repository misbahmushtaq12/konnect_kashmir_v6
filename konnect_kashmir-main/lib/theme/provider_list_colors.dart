import 'package:flutter/material.dart';

import 'app_theme.dart';

/// The colours of the provider listing: its cards, chips, search box and
/// filters. On the light theme they are fresh mint on warm white; the dark theme
/// keeps the app's own forest greens (the same shapes, no mint).
///
///     final p = ProviderListColors.of(Theme.of(context).colorScheme);
@immutable
class ProviderListColors {
  ProviderListColors.of(this._cs) : _dark = _cs.brightness == Brightness.dark;

  final ColorScheme _cs;
  final bool _dark;

  // ── The light theme's palette ────────────────────────────────────────────────

  /// Warm white: where a card's gradient starts, and the search box.
  static const Color warmWhite = Color(0xFFFFFDF7);

  /// Soft mint: the middle of a card's gradient, and the district and locality
  /// filters.
  static const Color mintSoft = Color(0xFFE8F6E9);

  /// Fresh mint green: where a card's gradient ends.
  static const Color mintFresh = Color(0xFFC9EDCF);

  /// Forest green: the selected filter, the pin and "See more".
  static const Color forest = Color(0xFF145B40);

  /// The Unlock Contact button.
  static const Color buttonGreen = Color(0xFF086344);

  /// The small chips on a card (Home visit, Online pay...).
  static const Color chipMint = Color(0xFFD8EEDB);

  /// The category's name on a card: what stands out of its line.
  static const Color emerald = Color(0xFF287A55);

  /// The pin beside the locality: softer than the category.
  static const Color pinGreyGreen = Color(0xFF668575);

  /// The locality's name.
  static const Color locationGreen = Color(0xFF526D5E);

  /// The "Contact" label.
  static const Color secondaryGrey = Color(0xFF607568);

  /// The thin line round a card and an unselected filter.
  static const Color border = Color(0xFFD5E7D7);

  /// The line round a district or locality filter, on its mint.
  static const Color mintLine = Color(0xFFB4D6BA);

  /// Every provider card's background: warm white, soft mint, fresh mint, from
  /// the top left to the bottom right. The same on every card.
  static const LinearGradient lightCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [warmWhite, mintSoft, mintFresh],
    stops: [0.0, 0.5, 1.0],
  );

  /// The dark theme's card: the page's own green, a little lighter towards the
  /// bottom right.
  static LinearGradient get darkCardGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_dusk(0.04), _dusk(0.09), _dusk(0.15)],
        stops: const [0.0, 0.5, 1.0],
      );

  static Color _dusk(double sage) => Color.alphaBlend(
      AppColors.primaryLight.withValues(alpha: sage), AppColors.darkSurface);

  // ── What the screens use, for the theme they are on ─────────────────────────

  LinearGradient get cardGradient =>
      _dark ? darkCardGradient : lightCardGradient;

  Color get cardBorder => _dark ? _cs.cardLine : border;

  Color get chipFill =>
      _dark ? AppColors.primaryLight.withValues(alpha: 0.14) : chipMint;
  Color get chipInk => _dark ? AppColors.primaryLight : forest;

  Color get category => _dark ? AppColors.secondaryLight : emerald;

  /// The pin beside the locality, and the locality's name.
  Color get pin => _dark ? _cs.iconSoft : pinGreyGreen;
  Color get locationInk => _dark ? _cs.bodyInk : locationGreen;

  Color get secondaryInk => _dark ? _cs.mutedInk : secondaryGrey;
  Color get seeMore => _dark ? _cs.primary : forest;
  Color get unlockFill => _dark ? AppColors.primary : buttonGreen;

  /// The search box.
  Color get searchFill => _dark ? _cs.surface : warmWhite;

  /// A district or locality filter: mint with a mint line and dark green words;
  /// once something is chosen, a deeper mint with a forest line.
  Color filterFill(bool chosen) => _dark
      ? (chosen
          ? _cs.primary.withValues(alpha: 0.12)
          : AppColors.primaryLight.withValues(alpha: 0.08))
      : (chosen ? chipMint : mintSoft);
  Color filterLine(bool chosen) => _dark
      ? (chosen ? _cs.primary : _cs.cardLine)
      : (chosen ? forest : mintLine);
  Color filterIcon(bool chosen) => _dark
      ? (chosen ? _cs.primary : _cs.iconSoft)
      : forest;
  Color filterText(bool chosen) => _dark
      ? (chosen ? _cs.primary : _cs.onSurface)
      : forest;

  /// The quick choices (All, Verified, Most experienced): solid forest when
  /// selected, otherwise light with a thin green-grey line.
  Color quickFill(bool selected) => selected
      ? (_dark ? AppColors.primary : forest)
      : (_dark ? _cs.surface : warmWhite);
  Color quickLine(bool selected) => selected
      ? (_dark ? AppColors.primary : forest)
      : (_dark ? _cs.cardLine : border);
}
