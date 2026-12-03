import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/provider_list_colors.dart';

/// [mint] is the provider listing's chip: soft mint with dark green words.
enum ChipTone { neutral, primary, success, warning, danger, info, mint }

/// The one small pill used for tags and status labels everywhere ("Active",
/// "3 Leads", "Home visit", "Pending"...). Tone picks the colour from [AppColors].
class AppChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final ChipTone tone;

  /// A smaller, quieter pill for dense places such as listing cards.
  final bool compact;

  const AppChip(
    this.label, {
    super.key,
    this.icon,
    this.tone = ChipTone.neutral,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final Color fg;
    final Color bg;
    switch (tone) {
      case ChipTone.neutral:
        fg = cs.bodyInk;
        bg = cs.iconSoft.withValues(alpha: 0.11);
      case ChipTone.primary:
        fg = context.brand;
        bg = context.brand.withValues(alpha: 0.15);
      case ChipTone.success:
        fg = AppColors.success;
        bg = AppColors.success.withValues(alpha: 0.15);
      case ChipTone.warning:
        // Amber on a light background is hard to read; darken it in Light mode.
        fg = Theme.of(context).brightness == Brightness.dark
            ? AppColors.warning
            : const Color(0xFF9A6200);
        bg = AppColors.warning.withValues(alpha: 0.18);
      case ChipTone.danger:
        fg = AppColors.danger;
        bg = AppColors.danger.withValues(alpha: 0.15);
      case ChipTone.info:
        fg = AppColors.info;
        bg = AppColors.info.withValues(alpha: 0.15);
      case ChipTone.mint:
        final colors = ProviderListColors.of(cs);
        fg = colors.chipInk;
        bg = colors.chipFill;
    }

    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
          : const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: compact ? 12 : 14, color: fg),
          SizedBox(width: compact ? 3 : 4),
        ],
        Text(label,
            style: TextStyle(
                fontSize: compact ? 11 : AppText.caption,
                fontWeight: compact ? FontWeight.w600 : FontWeight.w700,
                color: fg)),
      ]),
    );
  }
}
