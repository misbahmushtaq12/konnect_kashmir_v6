import 'package:flutter/material.dart';
import '../widgets/app_background.dart';

/// Central place for all brand colors and ThemeData: deep forest green, muted
/// sage and warm ivory. Change a color here and it updates across every screen
/// that uses the theme.
class AppColors {
  AppColors._();

  /// Deep forest green. Solid fills with white on them (buttons, the chosen
  /// filter, the prominent cards) in both themes, and the light theme's accent.
  /// For text, icons, tints and lines use `context.brand`, which follows the
  /// theme.
  static const Color primary = Color(0xFF2F6A4C);

  /// The deeper end of the forest gradients.
  static const Color primaryDark = Color(0xFF1F4D37);

  /// Soft sage: the accent on the dark theme, where deep forest would vanish.
  static const Color primaryLight = Color(0xFF9CC29F);

  /// Muted sage, for quiet lines and highlights.
  static const Color sage = Color(0xFF98AF8D);

  /// A deeper sage, where a forest gradient begins in sage.
  static const Color sageDeep = Color(0xFF7A9474);

  /// Pale sage: what is picked out, on the light theme.
  static const Color sageTint = Color(0xFFE7ECDC);

  /// Warm orange, for "running low" notes and the wood of the Quran stand.
  static const Color accent = Color(0xFFE07B2E);

  /// Warm ivory page, cream cards, forest ink.
  static const Color lightBg = Color(0xFFF3F2EB);
  static const Color lightSurface = Color(0xFFFCFAF5);
  static const Color lightText = Color(0xFF112D20);

  static const Color darkBg = Color(0xFF111C16);
  static const Color darkSurface = Color(0xFF19281F);
  static const Color darkText = Color(0xFFEFF0E6);

  /// The accent that reads on [brightness]'s pages.
  static Color accentFor(Brightness brightness) =>
      brightness == Brightness.dark ? primaryLight : primary;

  /// Opaque app background for widgets that must cover what scrolls under them
  /// (sticky headers, bottom bars). Scaffolds themselves are transparent so the
  /// global AppBackground (with the Chinar leaf) shows through.
  static Color baseBg(ThemeData t) =>
      t.brightness == Brightness.dark ? darkBg : lightBg;

  /// Opaque surface for sheets/dialogs (ColorScheme.surface is a soft translucent
  /// card tint, which must not be used behind overlay content).
  static Color solid(ColorScheme cs) =>
      cs.brightness == Brightness.dark ? darkSurface : lightSurface;

  /// A card surface thin enough for the background's Chinar leaf to show through.
  /// For a screen whose cards cover the middle of the page, where the leaf is
  /// (Deen): with the usual surface they would hide most of it.
  static Color seeThrough(ColorScheme cs) => cs.surface.withValues(alpha: 0.2);

  /// A slight sage line, to pick something out: the next prayer's box and the
  /// weather cards on the Deen screen.
  static Color get sageLine => sage.withValues(alpha: 0.85);

  // Status colours: use these instead of Colors.red / orange / green / blue.
  static const Color success = Color(0xFF2E9E6B);
  static const Color warning = Color(0xFFE8A13A);
  static const Color info = Color(0xFF3F8EDB);
  static const Color danger = Color(0xFFD64545);
}

/// The brand green for text, icons, tints and lines: deep forest on the light
/// theme, soft sage on the dark one. (Solid fills with white on them use
/// [AppColors.primary] in both.)
extension BrandColor on BuildContext {
  Color get brand => Theme.of(this).colorScheme.primary;
}

/// The app's fixed text scale. Use these (or Theme.of(context).textTheme)
/// instead of raw font-size numbers.
class AppText {
  AppText._();
  static const double titleLg = 26; // big page titles ("My Business")
  static const double title = 22; // screen / section titles
  static const double heading = 18; // card & dialog headings
  static const double body = 15; // normal text
  static const double secondary = 13; // supporting text, chips
  static const double caption = 12; // smallest allowed text

  static const TextTheme theme = TextTheme(
    headlineMedium:
        TextStyle(fontSize: titleLg, fontWeight: FontWeight.w800),
    headlineSmall: TextStyle(fontSize: title, fontWeight: FontWeight.w800),
    titleLarge: TextStyle(fontSize: heading, fontWeight: FontWeight.w700),
    bodyLarge: TextStyle(fontSize: body),
    bodyMedium: TextStyle(fontSize: body),
    bodySmall: TextStyle(fontSize: secondary),
    labelSmall: TextStyle(fontSize: caption),
  );
}

/// The three button kinds used everywhere. Pick one; don't hand-build styles.
///   AppButtons.primary              – forest filled (main action)
///   AppButtons.secondaryOf(context) – green outline (everything else)
///   AppButtons.danger               – red filled (destructive)
/// Variants: AppButtons.block(style) = full width, AppButtons.compact(style) =
/// smaller, for use inside rows/banners.
class AppButtons {
  AppButtons._();

  static const TextStyle _label =
      TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700);

  static ButtonStyle _make(Color bg, Color fg, {BorderSide? side}) => ButtonStyle(
        side: side == null ? null : WidgetStatePropertyAll(side),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? bg.withValues(alpha: bg.a * 0.5)
                : bg),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled) ? fg.withValues(alpha: 0.6) : fg),
        overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.10)),
        elevation: const WidgetStatePropertyAll(0),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md))),
        textStyle: const WidgetStatePropertyAll(_label),
      );

  static ButtonStyle get primary => _make(AppColors.primary, Colors.white);
  // Outlined (not filled) so screens with many buttons don't turn solid green.
  // Its green follows the theme, so it reads on the dark pages too.
  static ButtonStyle secondaryOf(BuildContext context) {
    final green = context.brand;
    return _make(Colors.transparent, green,
        side: BorderSide(color: green.withValues(alpha: 0.55), width: 1.2));
  }

  static ButtonStyle get danger => _make(AppColors.danger, Colors.white);

  /// Full-width version.
  static ButtonStyle block(ButtonStyle s) => s.copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 48)));

  /// Smaller version for rows, banners and cards.
  static ButtonStyle compact(ButtonStyle s) => s.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontSize: AppText.secondary, fontWeight: FontWeight.w700)),
      );

  /// Same style with a different background (e.g. "revealed" = success).
  static ButtonStyle withBg(ButtonStyle s, Color bg) =>
      s.copyWith(backgroundColor: WidgetStatePropertyAll(bg));
}

class AppRadius {
  AppRadius._();
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final solidSurface =
        isDark ? AppColors.darkSurface : AppColors.lightSurface;
    // Cards/tiles use a soft translucent surface so the background leaf shows
    // through gently; overlays (sheets, dialogs, menus) stay solid.
    final surface = solidSurface.withValues(alpha: isDark ? 0.55 : 0.75);
    final onSurface = isDark ? AppColors.darkText : AppColors.lightText;
    final green = AppColors.accentFor(brightness);

    final scheme = (isDark ? const ColorScheme.dark() : const ColorScheme.light())
        .copyWith(
      primary: green,
      onPrimary: isDark ? AppColors.darkBg : Colors.white,
      secondary: AppColors.sage,
      onSecondary: AppColors.lightText,
      surface: surface,
      surfaceContainerLowest: solidSurface,
      surfaceContainerLow: solidSurface,
      surfaceContainer: solidSurface,
      surfaceContainerHigh: solidSurface,
      surfaceContainerHighest: solidSurface,
      onSurface: onSurface,
      error: AppColors.danger,
    );

    final outline = onSurface.withValues(alpha: 0.10);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primaryColor: green,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: solidSurface,
      pageTransitionsTheme: _pageTransitions,
      colorScheme: scheme,
      textTheme: AppText.theme,

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: onSurface,
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),

      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: outline),
        ),
      ),

      // Unstyled ElevatedButtons are the full-width Primary button.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppButtons.block(AppButtons.primary),
      ),
      filledButtonTheme: FilledButtonThemeData(style: AppButtons.primary),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurface,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: onSurface.withValues(alpha: 0.2)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: green,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: onSurface.withValues(alpha: 0.05),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: green, width: 1.6),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: onSurface.withValues(alpha: 0.06),
        selectedColor: green.withValues(alpha: 0.18),
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: TextStyle(color: onSurface, fontWeight: FontWeight.w500),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: solidSurface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: solidSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: outline),
        ),
        titleTextStyle: TextStyle(
            color: onSurface,
            fontSize: AppText.heading,
            fontWeight: FontWeight.w800),
        contentTextStyle: TextStyle(
            color: onSurface.withValues(alpha: 0.8),
            fontSize: AppText.body,
            height: 1.4),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),

      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
    );
  }
}

/// Wraps every page route in [AppBackground] and then plays the platform's
/// normal transition, so the background (and Chinar leaf) travel with the page
/// and screens never show each other through their transparent Scaffolds.
class _AppBackgroundTransitions extends PageTransitionsBuilder {
  final PageTransitionsBuilder inner;
  const _AppBackgroundTransitions(this.inner);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return inner.buildTransitions<T>(
        route, context, animation, secondaryAnimation, AppBackground(child: child));
  }
}

const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android:
        _AppBackgroundTransitions(ZoomPageTransitionsBuilder()),
    TargetPlatform.iOS:
        _AppBackgroundTransitions(ZoomPageTransitionsBuilder()),
    TargetPlatform.macOS:
        _AppBackgroundTransitions(ZoomPageTransitionsBuilder()),
    TargetPlatform.windows:
        _AppBackgroundTransitions(ZoomPageTransitionsBuilder()),
    TargetPlatform.linux:
        _AppBackgroundTransitions(ZoomPageTransitionsBuilder()),
    TargetPlatform.fuchsia:
        _AppBackgroundTransitions(ZoomPageTransitionsBuilder()),
  },
);
