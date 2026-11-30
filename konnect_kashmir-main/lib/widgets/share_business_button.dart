import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/business_share.dart';
import '../theme/app_theme.dart';

/// The round buttons at the top of a business's own page: tinted like the
/// app's other round chips, or white with a soft shadow over a photo
/// ([overImage]), so they show on any picture.
ButtonStyle roundBarButtonStyle(BuildContext context,
        {required bool overImage}) =>
    IconButton.styleFrom(
      backgroundColor: overImage
          ? Colors.white
          : context.brand.withValues(alpha: 0.14),
      elevation: overImage ? 4 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.5),
      fixedSize: const Size.square(40),
      minimumSize: const Size.square(40),
    );

/// A small, quiet share icon for a business. It opens the phone's share sheet
/// with the business's own details and its link (see business_share.dart).
///
/// It uses the platform's own share symbol (the box with an arrow on iPhone,
/// the three linked dots on Android) so people recognise it at a glance.
class ShareBusinessButton extends StatelessWidget {
  final BusinessShareData data;
  final double size;

  /// A round button, for the top of a business's own page: tinted like the
  /// app's other round chips, or white over a photo ([overImage]).
  final bool round;

  /// With [round]: it sits on a photo, so it is white with a soft shadow and
  /// shows on any picture.
  final bool overImage;

  const ShareBusinessButton({
    super.key,
    required this.data,
    this.size = 20,
    this.round = false,
    this.overImage = false,
  });

  /// The share symbol people know on their own phone.
  static IconData get platformIcon =>
      defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS
          ? Icons.ios_share_rounded
          : Icons.share_rounded;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: () => shareBusiness(context, data),
      tooltip: context.l10n.shareBusiness,
      visualDensity: round ? VisualDensity.standard : VisualDensity.compact,
      padding: EdgeInsets.zero,
      style: round
          ? roundBarButtonStyle(context, overImage: overImage)
          : null,
      constraints: round
          ? null
          : const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: Icon(
        platformIcon,
        size: size,
        // (On the white button over a photo it stays deep forest.)
        color: round
            ? (overImage ? AppColors.primary : context.brand)
            : cs.onSurface.withValues(alpha: 0.62),
      ),
    );
  }
}
