import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// The soft lift under a card: a quiet shadow, drawn only outside it, that sets
/// the card off the ivory page. It takes no room.
class CardLift extends StatelessWidget {
  final Widget child;

  /// The corners of the card under it; the usual card's when null.
  final BorderRadius? borderRadius;

  const CardLift({super.key, required this.child, this.borderRadius});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: LiftedBoxDecoration(
          borderRadius: borderRadius ?? BorderRadius.circular(AppRadius.lg),
          lift: Theme.of(context).colorScheme.cardShadow,
        ),
        child: child,
      );
}

/// Standard surface card used everywhere (rounded, soft border).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  /// The line round the card; the usual faint one when null.
  final Color? borderColor;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppRadius.lg);
    return CardLift(
      borderRadius: radius,
      child: Material(
        color: color ?? cs.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: borderColor ?? cs.cardLine),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// "Title ........ See all" row.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader(
      {super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // The action is at the far end of the title's line. Where the two do not fit
    // on one line (large text on a small phone), it goes under the title.
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: AppText.heading,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface)),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Shimmer placeholder shown while data loads: a soft highlight sweeps across
/// the shape (better than a spinner or a plain grey box).
class Skeleton extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  /// Colour the shimmer is made from. Defaults to the text colour; use white on
  /// dark / coloured backgrounds.
  final Color? baseColor;

  const Skeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 14,
    this.baseColor,
  });

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.baseColor ?? Theme.of(context).colorScheme.onSurface;
    final onWhite = widget.baseColor != null;
    final low = base.withValues(alpha: onWhite ? 0.20 : 0.06);
    final high = base.withValues(alpha: onWhite ? 0.42 : 0.15);

    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              // A bright band travelling left -> right across the box.
              begin: Alignment(-2.2 + 4.4 * t, 0),
              end: Alignment(-0.8 + 4.4 * t, 0),
              colors: [low, high, low],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Fade + slide-up entrance. Wrap any widget; use [delay] to stagger a list.
/// Plays once when first inserted (does not replay on parent rebuilds).
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 450),
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool _ready = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _ready ? 1 : 0,
      duration: widget.duration,
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _ready ? Offset.zero : const Offset(0, 0.08),
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
