import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'notification_bell.dart';

// How the tops of the screens work, so they look the same everywhere:
//  * the four main tabs start with [MainTabHeader]; My Business and Profile
//    have their name in it (Home and Deen open with a greeting instead);
//  * a screen opened on top of them has the ordinary [AppBar]: Back, its title,
//    and the screen's own buttons. (A business's own page is the exception: its
//    photos reach the top, with only the share button on them.)

/// The Konnect Kashmir logo, turned light on the dark theme.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset('assets/images/konnectkashmir.png',
        cacheHeight: 384, height: 56);
    if (Theme.of(context).brightness != Brightness.dark) return logo;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]),
      child: logo,
    );
  }
}

/// The top line of each of the four main tabs, the same on all of them: the
/// logo (and the tab's [title] beside it, when it has one), then the
/// notification bell (it draws nothing when signed out) and the credit balance.
class MainTabHeader extends StatelessWidget {
  final String? title;

  /// The tab's own button. It sits before the bell, so the bell and the balance
  /// are in the same place on every tab.
  final Widget? action;

  /// The balance. Null (signed out, or not known yet) draws no chip.
  final int? credits;
  final VoidCallback? onCreditsTap;

  const MainTabHeader({
    super.key,
    this.title,
    this.action,
    this.credits,
    this.onCreditsTap,
  });

  @override
  Widget build(BuildContext context) => AppHeader(
        leading: title == null ? const AppLogo() : _logoAndTitle(title!),
        // Close together, to leave the title its room on a small phone.
        gap: 4,
        actions: [
          if (action != null) action!,
          const NotificationBell(),
          if (credits != null) CreditChip(credits!, onTap: onCreditsTap),
        ],
      );

  Widget _logoAndTitle(String title) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppLogo(),
          const SizedBox(width: 8),
          Flexible(
            // Never cut off: where there is no room (a very narrow phone, large
            // text) the whole name is drawn a little smaller.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Semantics(
                header: true,
                child: Text(title,
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: AppText.heading,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      );
}

/// A row with a title (or a custom [leading] widget such as the logo) on the
/// left and [actions] on the right.
class AppHeader extends StatelessWidget {
  final String? title;
  final Widget? leading;
  final List<Widget> actions;

  /// The space before each of the [actions].
  final double gap;

  const AppHeader({
    super.key,
    this.title,
    this.leading,
    this.actions = const [],
    this.gap = 8,
  }) : assert(title != null || leading != null);

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(children: [
        if (leading != null)
          Expanded(child: Align(alignment: Alignment.centerLeft, child: leading))
        else
          Expanded(
            child: Text(title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: AppText.titleLg, fontWeight: FontWeight.w800)),
          ),
        for (var i = 0; i < actions.length; i++) ...[
          SizedBox(width: gap),
          actions[i],
        ],
      ]),
    );
  }
}

/// The credit balance pill (star + number). Tappable when [onTap] is given.
class CreditChip extends StatelessWidget {
  final int credits;
  final VoidCallback? onTap;

  const CreditChip(this.credits, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.stars_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: 4),
        Text('$credits',
            style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: AppText.secondary)),
      ]),
    );
    if (onTap == null) return chip;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: chip,
    );
  }
}
