import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../widgets/app_background.dart';

/// Central place for all brand colors and ThemeData. Change a color here and it
/// updates across every screen that uses the theme.
///
/// Three greens: a rich deep forest for what matters most, a medium green for
/// what supports it, and a muted sage for quiet highlights; on a warm ivory page
/// with warmer off-white cards. Text and icons come in three levels each (see
/// [AppTones]).
class AppColors {
  AppColors._();

  /// Rich deep forest. Solid fills with white on them (buttons, the prominent
  /// cards) in both themes, and the light theme's accent: what is active,
  /// selected or the main action. For text, icons, tints and lines use
  /// `context.brand`, which follows the theme.
  static const Color primary = Color(0xFF1F5A41);

  /// The deep end of the feature-card gradient.
  static const Color primaryDark = Color(0xFF143F2E);

  /// The lighter end of it, where the light falls.
  static const Color primaryLift = Color(0xFF2A6A4C);

  /// Soft sage: the accent on the dark theme, where deep forest would vanish.
  static const Color primaryLight = Color(0xFFA6C9A9);

  /// Balanced medium green: supporting elements (the icons of rows and section
  /// heads, outlined buttons). Use `cs.iconSoft`, which follows the theme.
  static const Color secondary = Color(0xFF44755A);
  static const Color secondaryLight = Color(0xFF8AB596);

  /// Muted sage, for quiet lines and highlights.
  static const Color sage = Color(0xFF98AF8D);

  /// A deeper sage, where the Quran card's gradient begins.
  static const Color sageDeep = Color(0xFF6E8B6C);

  /// Pale sage: what is picked out, on the light theme.
  static const Color sageTint = Color(0xFFE4EBDA);

  /// Warm orange, for "running low" notes and the wood of the Quran stand.
  static const Color accent = Color(0xFFE07B2E);

  /// Warm ivory page and warmer off-white cards. The ink: deep forest for
  /// headings, dark muted green for body text, a softer grey-green for what is
  /// secondary, and a faint sage-grey for icons that only decorate.
  static const Color lightBg = Color(0xFFF5F1E6);
  static const Color lightSurface = Color(0xFFFFFCF4);
  static const Color lightText = Color(0xFF133828);
  static const Color lightBody = Color(0xFF30453A);
  static const Color lightMuted = Color(0xFF52645A);
  static const Color lightFaint = Color(0xFF7A8A7A);

  static const Color darkBg = Color(0xFF101A14);
  static const Color darkSurface = Color(0xFF1A281F);
  static const Color darkText = Color(0xFFF3F1E4);
  static const Color darkBody = Color(0xFFD4DBCE);
  static const Color darkMuted = Color(0xFFA3B1A3);
  static const Color darkFaint = Color(0xFF7F9283);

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

  /// The medium green of supporting icons ([AppTones.iconSoft]).
  Color get softBrand => Theme.of(this).colorScheme.iconSoft;
}

/// The shades that follow the theme, from whichever [ColorScheme] is to hand.
///
/// Text: [ColorScheme.onSurface] (headings), [bodyInk], [mutedInk].
/// Icons: [ColorScheme.primary] (active, selected, the main action),
/// [iconSoft] (rows, section heads, other things to tap), [iconFaint]
/// (only decorating or inactive).
extension AppTones on ColorScheme {
  bool get _dark => brightness == Brightness.dark;

  /// Ordinary text: dark muted green.
  Color get bodyInk => _dark ? AppColors.darkBody : AppColors.lightBody;

  /// Secondary information: a softer grey-green that still reads (4.5:1).
  Color get mutedInk => _dark ? AppColors.darkMuted : AppColors.lightMuted;

  /// The medium green of supporting icons and outlines.
  Color get iconSoft =>
      _dark ? AppColors.secondaryLight : AppColors.secondary;

  /// Sage-grey, for icons that only decorate or are not in use (3:1).
  Color get iconFaint => _dark ? AppColors.darkFaint : AppColors.lightFaint;

  /// The soft sage line round a card, and between rows.
  Color get cardLine => _dark
      ? AppColors.secondaryLight.withValues(alpha: 0.16)
      : AppColors.sageDeep.withValues(alpha: 0.24);

  /// What is picked out: a pale sage fill with a forest line round it.
  Color get selectedFill => _dark
      ? AppColors.primaryLight.withValues(alpha: 0.12)
      : AppColors.sageTint;
  Color get selectedLine => primary.withValues(alpha: 0.6);

  /// The soft lift under a card. Give it to a [LiftedBoxDecoration] (or wrap
  /// the card in a CardLift), which draws it only outside the card.
  List<BoxShadow> get cardShadow => _dark
      ? const [
          BoxShadow(
              color: Color(0x40000000),
              blurRadius: 16,
              offset: Offset(0, 4)),
        ]
      : const [
          BoxShadow(
              color: Color(0x161C3A2A),
              blurRadius: 16,
              offset: Offset(0, 4)),
          BoxShadow(
              color: Color(0x0D1C3A2A),
              blurRadius: 3,
              offset: Offset(0, 1)),
        ];
}

/// A [BoxDecoration] with a soft lift that is painted only outside the box, so
/// a see-through card is not dimmed from behind. It takes no room.
///
/// (The usual `boxShadow` also darkens what is under a see-through box, and
/// `BlurStyle.outer` does not draw cleanly on every renderer, so the box's own
/// shape is cut out of the shadow here.)
class LiftedBoxDecoration extends BoxDecoration {
  final List<BoxShadow> lift;

  const LiftedBoxDecoration({
    required this.lift,
    super.color,
    super.gradient,
    super.border,
    super.borderRadius,
    super.shape,
  });

  static LiftedBoxDecoration _of(BoxDecoration d, List<BoxShadow> lift) =>
      LiftedBoxDecoration(
        lift: lift,
        color: d.color,
        gradient: d.gradient,
        border: d.border,
        borderRadius: d.borderRadius,
        shape: d.shape,
      );

  // Animating between two lifted boxes keeps the lift.
  @override
  BoxDecoration? lerpFrom(Decoration? a, double t) => a is LiftedBoxDecoration
      ? _of(BoxDecoration.lerp(a, this, t)!, lift)
      : super.lerpFrom(a, t);

  @override
  BoxDecoration? lerpTo(Decoration? b, double t) => b is LiftedBoxDecoration
      ? _of(BoxDecoration.lerp(this, b, t)!, b.lift)
      : super.lerpTo(b, t);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _LiftPainter(this, super.createBoxPainter(onChanged));

  @override
  bool operator ==(Object other) =>
      other is LiftedBoxDecoration &&
      super == other &&
      listEquals(other.lift, lift);

  @override
  int get hashCode => Object.hash(super.hashCode, Object.hashAll(lift));
}

class _LiftPainter extends BoxPainter {
  final LiftedBoxDecoration decoration;
  final BoxPainter box;
  _LiftPainter(this.decoration, this.box);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final rect = offset & configuration.size!;
    final radius = decoration.shape == BoxShape.circle
        ? BorderRadius.circular(rect.shortestSide / 2)
        : decoration.borderRadius?.resolve(configuration.textDirection) ??
            BorderRadius.zero;
    // Everywhere round the box, but not the box itself.
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(48))
      ..addRRect(radius.toRRect(rect));
    canvas.save();
    canvas.clipPath(outside);
    for (final shadow in decoration.lift) {
      canvas.drawRRect(
          radius.toRRect(
              rect.shift(shadow.offset).inflate(shadow.spreadRadius)),
          shadow.toPaint());
    }
    canvas.restore();
    box.paint(canvas, offset, configuration);
  }

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }
}

/// The app's few gradients: only on its feature cards and main buttons.
class AppGradients {
  AppGradients._();

  /// A feature card: forest, a little lifted where the light falls.
  static const LinearGradient feature = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLift, AppColors.primary, AppColors.primaryDark],
    stops: [0.0, 0.55, 1.0],
  );

  /// Sage behind the Quran stand, deepening to forest under the words.
  static const LinearGradient sageToForest = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.sageDeep, AppColors.primary, AppColors.primaryDark],
    stops: [0.0, 0.5, 1.0],
  );

  /// A main button: barely there, a touch lighter at the top.
  static const LinearGradient action = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.primaryLift, AppColors.primary],
  );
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

  static ButtonStyle get primary => _make(AppColors.primary, Colors.white)
      .copyWith(backgroundBuilder: _forestSheen);

  /// The main button's gentle gradient. Painted only when the button really is
  /// filled with the forest green, so a disabled button, or one given another
  /// colour (red, a "done" green), stays flat in that colour.
  static Widget _forestSheen(
          BuildContext context, Set<WidgetState> states, Widget? child) =>
      // A Builder, to look up from inside the button's own Material.
      Builder(builder: (inner) {
        final button = inner.findAncestorWidgetOfExactType<Material>();
        final shape = button?.shape;
        return Ink(
          // In the button's own shape (some buttons do not clip), without
          // its side, which would take room.
          decoration: button?.color == AppColors.primary
              ? ShapeDecoration(
                  gradient: AppGradients.action,
                  shape: shape is OutlinedBorder
                      ? shape.copyWith(side: BorderSide.none)
                      : const RoundedRectangleBorder(),
                )
              : const BoxDecoration(),
          child: child,
        );
      });

  // Outlined (not filled) so screens with many buttons don't turn solid green.
  // The medium green, following the theme, so it reads on the dark pages too.
  static ButtonStyle secondaryOf(BuildContext context) {
    final green = Theme.of(context).colorScheme.iconSoft;
    return _make(Colors.transparent, green,
        side: BorderSide(color: green.withValues(alpha: 0.5), width: 1.2));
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
    // Cards/tiles use a warm, slightly translucent off-white (deep green when
    // dark) so the background leaf shows through gently; overlays (sheets,
    // dialogs, menus) stay solid.
    final surface = solidSurface.withValues(alpha: isDark ? 0.64 : 0.82);
    final onSurface = isDark ? AppColors.darkText : AppColors.lightText;
    final green = AppColors.accentFor(brightness);

    final base = (isDark ? const ColorScheme.dark() : const ColorScheme.light())
        .copyWith(
      primary: green,
      onPrimary: isDark ? AppColors.darkBg : Colors.white,
      surface: surface,
      surfaceContainerLowest: solidSurface,
      surfaceContainerLow: solidSurface,
      surfaceContainer: solidSurface,
      surfaceContainerHigh: solidSurface,
      surfaceContainerHighest: solidSurface,
      onSurface: onSurface,
      error: AppColors.danger,
    );
    final scheme = base.copyWith(
      secondary: base.iconSoft,
      onSecondary: isDark ? AppColors.darkBg : Colors.white,
      tertiary: AppColors.sage,
      onTertiary: AppColors.lightText,
      primaryContainer: base.selectedFill,
      onPrimaryContainer: onSurface,
      secondaryContainer: base.selectedFill,
      onSecondaryContainer: onSurface,
      onSurfaceVariant: base.mutedInk,
      outline: base.iconFaint,
      outlineVariant: base.cardLine,
      inverseSurface: isDark ? AppColors.darkText : AppColors.primaryDark,
      onInverseSurface: isDark ? AppColors.darkBg : AppColors.darkText,
      inversePrimary: isDark ? AppColors.primary : AppColors.primaryLight,
    );

    final outline = scheme.cardLine;
    final body = scheme.bodyInk;
    final muted = scheme.mutedInk;

    // The three levels of text, laid over the app's sizes and weights.
    TextStyle inked(TextStyle? style, Color color) =>
        (style ?? const TextStyle()).copyWith(color: color);
    const sizes = AppText.theme;
    final textTheme = sizes.copyWith(
      headlineMedium: inked(sizes.headlineMedium, onSurface),
      headlineSmall: inked(sizes.headlineSmall, onSurface),
      titleLarge: inked(sizes.titleLarge, onSurface),
      titleMedium: inked(sizes.titleMedium, onSurface),
      titleSmall: inked(sizes.titleSmall, onSurface),
      bodyLarge: inked(sizes.bodyLarge, body),
      bodyMedium: inked(sizes.bodyMedium, body),
      bodySmall: inked(sizes.bodySmall, muted),
      labelSmall: inked(sizes.labelSmall, muted),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primaryColor: green,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: solidSurface,
      pageTransitionsTheme: _pageTransitions,
      colorScheme: scheme,
      textTheme: textTheme,
      // An icon nothing else colours is a supporting one.
      iconTheme: IconThemeData(color: scheme.iconSoft),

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
          side: BorderSide(color: scheme.iconSoft.withValues(alpha: 0.35)),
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
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : AppColors.lightSurface.withValues(alpha: 0.85),
        hintStyle: TextStyle(color: muted),
        prefixIconColor: scheme.iconSoft,
        suffixIconColor: muted,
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
        backgroundColor: surface,
        selectedColor: scheme.selectedFill,
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: TextStyle(color: onSurface, fontWeight: FontWeight.w500),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: solidSurface,
        showDragHandle: true,
        dragHandleColor: scheme.iconFaint.withValues(alpha: 0.6),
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
        contentTextStyle:
            TextStyle(color: body, fontSize: AppText.body, height: 1.4),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),

      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),

      listTileTheme: ListTileThemeData(iconColor: scheme.iconSoft),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? (isDark ? AppColors.darkBg : Colors.white)
                : scheme.iconFaint),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? green : solidSurface),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Colors.transparent
                : scheme.iconFaint.withValues(alpha: 0.7)),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? green : Colors.transparent),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? green : scheme.iconFaint),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: green,
        linearTrackColor: AppColors.sage.withValues(alpha: 0.28),
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: green,
        unselectedLabelColor: muted,
        indicatorColor: green,
        dividerColor: outline,
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: solidSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x401C3A2A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: BorderSide(color: outline),
        ),
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: green,
        selectionColor: AppColors.sage.withValues(alpha: 0.4),
        selectionHandleColor: green,
      ),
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
