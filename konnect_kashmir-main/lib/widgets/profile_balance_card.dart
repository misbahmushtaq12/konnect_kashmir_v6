import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'app_widgets.dart';

/// The card at the top of the Profile tab: who is signed in (with the pencil
/// that edits the profile) and the credit balance, over a quiet mountain line.
///
/// The two sit side by side; on a very narrow screen, or with very large text,
/// the balance goes underneath.
class ProfileBalanceCard extends StatelessWidget {
  /// The name as shown, and the letter in the circle.
  final String name;
  final String initial;
  final String phone;

  /// Null while the balance is not known yet.
  final int? credits;
  final VoidCallback onEdit;

  const ProfileBalanceCard({
    super.key,
    required this.name,
    required this.initial,
    required this.phone,
    required this.credits,
    required this.onEdit,
  });

  /// Narrower than this inside the card, the balance goes underneath.
  static const double _sideBySideWidth = 280;

  @override
  Widget build(BuildContext context) {
    final bigText = MediaQuery.textScalerOf(context).scale(10) > 13.5;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.primaryDark],
          ),
        ),
        child: CustomPaint(
          painter: const _MountainsPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
            child: LayoutBuilder(
              builder: (context, box) {
                if (box.maxWidth < _sideBySideWidth || bigText) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        _avatar(context),
                        const SizedBox(width: 10),
                        Expanded(child: _who()),
                      ]),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: _line),
                      ),
                      _balance(context),
                    ],
                  );
                }
                return Row(children: [
                  _avatar(context),
                  const SizedBox(width: 10),
                  Expanded(child: _who()),
                  Container(
                    width: 1,
                    height: 48,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: _line,
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                    child: _balance(context),
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }

  static final Color _line = Colors.white.withValues(alpha: 0.28);

  /// The initial in a ringed circle, with the edit pencil on its corner.
  Widget _avatar(BuildContext context) => SizedBox(
        width: 66,
        height: 64,
        child: Stack(children: [
          Positioned(
            left: 0,
            top: 0,
            child: Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.5), width: 2),
              ),
              // (the circle does not grow with large text)
              child: Text(initial,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800)),
            ),
          ),
          // Edit profile. What takes the tap is larger than the white dot.
          Positioned(
            right: 0,
            bottom: 0,
            child: Semantics(
              button: true,
              label: context.l10n.editProfile,
              child: InkResponse(
                onTap: onEdit,
                radius: 20,
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.only(right: 2, bottom: 2),
                      decoration: const BoxDecoration(
                          color: Colors.white, shape: BoxShape.circle),
                      child: const Icon(Icons.edit_rounded,
                          size: 15, color: AppColors.primaryDark),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );

  Widget _who() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppText.heading,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          // A number is never cut off: it is drawn smaller if it must be.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(phone,
                maxLines: 1,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: AppText.secondary)),
          ),
        ],
      );

  Widget _balance(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.yourBalance,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: AppText.caption)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.star_rounded,
                    size: 18, color: Colors.white),
              ),
              const SizedBox(width: 6),
              if (credits == null)
                const Skeleton(
                    width: 76, height: 18, radius: 6, baseColor: Colors.white)
              else
                Text(context.l10n.creditsCount(credits!),
                    maxLines: 1,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppText.heading,
                        fontWeight: FontWeight.w800)),
            ]),
          ),
        ],
      );
}

/// Two soft ridges along the lower part of the card.
class _MountainsPainter extends CustomPainter {
  const _MountainsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Each point is a share of the card's width and height.
    void ridge(List<(double, double)> points, Color color) {
      final path = Path()..moveTo(0, size.height);
      for (final (x, y) in points) {
        path.lineTo(size.width * x, size.height * y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    ridge(const [
      (0, 0.74), (0.07, 0.62), (0.12, 0.66), (0.22, 0.48), (0.30, 0.64),
      (0.36, 0.58), (0.45, 0.72), (0.55, 0.54), (0.60, 0.60), (0.69, 0.46),
      (0.78, 0.63), (0.86, 0.52), (0.93, 0.62), (1, 0.50),
    ], Colors.white.withValues(alpha: 0.06));

    ridge(const [
      (0, 0.84), (0.10, 0.76), (0.18, 0.83), (0.28, 0.70), (0.38, 0.86),
      (0.50, 0.77), (0.58, 0.88), (0.72, 0.72), (0.82, 0.84), (0.91, 0.76),
      (1, 0.82),
    ], Colors.black.withValues(alpha: 0.09));
  }

  @override
  bool shouldRepaint(_MountainsPainter oldDelegate) => false;
}
