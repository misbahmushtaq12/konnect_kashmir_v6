import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/provider_list_colors.dart';
import 'app_widgets.dart';

/// How every provider card looks, in every list: the mint gradient (the same on
/// each card), rounded corners and a thin border, with a soft lift under it
/// unless [lifted] is false.
BoxDecoration providerCardDecoration(ColorScheme cs, {bool lifted = true}) {
  final colors = ProviderListColors.of(cs);
  final radius = BorderRadius.circular(AppRadius.lg);
  final line = Border.all(color: colors.cardBorder);
  return lifted
      ? LiftedBoxDecoration(
          gradient: colors.cardGradient,
          borderRadius: radius,
          border: line,
          lift: cs.cardShadow,
        )
      : BoxDecoration(
          gradient: colors.cardGradient,
          borderRadius: radius,
          border: line,
        );
}

/// A provider card on its way: the same card with shimmering shapes where the
/// logo, name, details, number and button will be.
class ProviderCardSkeleton extends StatelessWidget {
  const ProviderCardSkeleton({super.key});

  /// A line of "text" taking [part] of the width there is.
  static Widget _line(double part, double height) => FractionallySizedBox(
        widthFactor: part,
        child: Skeleton(height: height, radius: height / 2),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: providerCardDecoration(cs, lifted: false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Skeleton(width: 48, height: 48, radius: AppRadius.md),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 3),
                  _line(0.8, 16),
                  const SizedBox(height: 10),
                  _line(0.6, 12),
                  const SizedBox(height: 10),
                  _line(0.28, 12),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Skeleton(width: 24, height: 24, radius: 12),
          ]),
          const SizedBox(height: 12),
          const Skeleton(width: 72, height: 22, radius: 11),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(
                height: 1, color: cs.cardLine),
          ),
          const Row(children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 48, height: 10, radius: 5),
                SizedBox(height: 8),
                Skeleton(width: 100, height: 14, radius: 7),
              ],
            ),
            Spacer(),
            Skeleton(width: 124, height: 40, radius: 20),
          ]),
        ],
      ),
    );
  }
}
