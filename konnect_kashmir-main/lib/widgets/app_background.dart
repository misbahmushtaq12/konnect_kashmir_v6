import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// How much of its full green the Chinar leaf is drawn with, by theme. Light: a
/// leaf that is plainly there but still lets small grey words read where they
/// cross it (the contrast tests hold it to that). Dark: stronger, as the dark
/// page needs.
const double leafOpacityLight = 0.14;
const double leafOpacityDark = 0.30;

/// App-wide background: solid brand color + a static, subtle Chinar leaf.
///
/// Applied once to every page route through [AppTheme] (see
/// `_AppBackgroundTransitions`), so screens only need a transparent Scaffold.
/// The leaf lives outside any scroll view, ignores touches and takes no layout
/// space — it stays fixed while the content scrolls over it.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ColoredBox(
      color: isDark ? AppColors.darkBg : AppColors.lightBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(child: _ChinarLeaf()),
          child,
        ],
      ),
    );
  }
}

/// Fades the Chinar leaf of the app's background for one screen only: 0 leaves it
/// as on the other screens, 1 would hide it.
///
/// It washes the page's own colour over the background. Where the page is plain
/// that changes nothing, so only the leaf gets softer; [child] is drawn on top,
/// untouched. Wrap the whole screen (not one column of it), so that no edge can
/// show.
class FadedLeaf extends StatelessWidget {
  final double fade;
  final Widget child;
  const FadedLeaf({super.key, required this.fade, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.baseBg(Theme.of(context)).withValues(alpha: fade),
        child: child,
      );
}

class _ChinarLeaf extends StatelessWidget {
  const _ChinarLeaf();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RepaintBoundary(
      child: IgnorePointer(
        child: Center(
          // The fade is applied by the image itself (no extra full-screen layer for
          // every page), and it is decoded at a size the screen can use.
          child: Image.asset(
            'assets/images/chinar.png',
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            cacheWidth: 900,
            // The picture's own shape, filled with the theme's green.
            color: AppColors.primary,
            colorBlendMode: BlendMode.srcIn,
            opacity: AlwaysStoppedAnimation<double>(
                isDark ? leafOpacityDark : leafOpacityLight),
          ),
        ),
      ),
    );
  }
}
