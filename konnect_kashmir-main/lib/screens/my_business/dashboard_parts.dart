import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/share_business_button.dart';

/// The pieces of the My Business dashboard. They only draw what they are given.

/// The card colour and line the dashboard's cards share.
BoxDecoration dashboardCard(ColorScheme cs) => BoxDecoration(
      color: AppColors.solid(cs).withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: cs.onSurface.withValues(alpha: 0.10)),
    );

/// A row of buttons to move between businesses, for an owner with more than
/// one. A number on a business is its leads not opened yet.
class BusinessSwitcher extends StatelessWidget {
  final List<({String id, String name, int notOpened})> businesses;
  final String? selected;
  final ValueChanged<String> onSelect;

  const BusinessSwitcher({
    super.key,
    required this.businesses,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: [
        for (final b in businesses) ...[
          SelectablePill(
            key: ValueKey('business-chip-${b.id}'),
            selected: b.id == selected,
            onTap: () => onSelect(b.id),
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(b.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (b.notOpened > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: b.id == selected
                        ? Colors.white
                        : context.brand.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${b.notOpened}',
                      style: TextStyle(
                          fontSize: AppText.caption,
                          fontWeight: FontWeight.w800,
                          color: b.id == selected
                              ? AppColors.primaryDark
                              : cs.onSurface)),
                ),
              ],
            ],
          ),
          const SizedBox(width: 8),
        ],
      ]),
    );
  }
}

/// A pill that is filled when chosen.
class SelectablePill extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final List<Widget> children;

  const SelectablePill({
    super.key,
    required this.selected,
    required this.onTap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.solid(cs),
        shape: StadiumBorder(
          side: BorderSide(
              color: selected
                  ? AppColors.primary
                  : cs.onSurface.withValues(alpha: 0.14)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                  fontSize: AppText.secondary,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : cs.onSurface),
              child:
                  Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

/// The business at a glance: what it is and whether customers can see it.
class BusinessHero extends StatelessWidget {
  final String name;
  final String subtitle;
  final IconData icon;
  final bool live;
  final bool verified;

  /// Edits the business's details; no button when null.
  final VoidCallback? onEdit;

  /// Shares the business; no button when null. It is given the button's own
  /// context (an iPad points its share sheet at it).
  final void Function(BuildContext button)? onShare;

  const BusinessHero({
    super.key,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.live,
    required this.verified,
    this.onEdit,
    this.onShare,
  });

  /// A button on the card's own colour.
  static Widget _button({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) =>
      TextButton.icon(
        key: key,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          minimumSize: const Size(0, 38),
        ),
        icon: Icon(icon, size: 17),
        label: Text(label,
            style: const TextStyle(
                fontSize: AppText.secondary, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final soft = Colors.white.withValues(alpha: 0.86);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: name),
                      if (verified)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.verified,
                                size: 18, color: Colors.white),
                          ),
                        ),
                    ]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppText.heading,
                        height: 1.25,
                        fontWeight: FontWeight.w800),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: soft, fontSize: AppText.secondary)),
                  ],
                ],
              ),
            ),
          ]),
          const SizedBox(height: 8),
          // The status on the left, Share and Edit on the right (on their own
          // line when they do not fit).
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: live ? Colors.white : AppColors.warning,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(live ? l.statusActive : l.statusPending,
                      style: TextStyle(
                          fontSize: AppText.caption,
                          fontWeight: FontWeight.w800,
                          color: live
                              ? AppColors.primaryDark
                              : const Color(0xFF3D2800))),
                ),
                Wrap(spacing: 8, children: [
                  if (onShare != null)
                    Builder(
                      builder: (button) => _button(
                        key: const ValueKey('action-share'),
                        icon: ShareBusinessButton.platformIcon,
                        label: l.shareBusiness,
                        onPressed: () => onShare!(button),
                      ),
                    ),
                  if (onEdit != null)
                    _button(
                      key: const ValueKey('action-edit'),
                      icon: Icons.edit_outlined,
                      label: l.edit,
                      onPressed: onEdit!,
                    ),
                ]),
              ],
            ),
          ),
          if (!live) ...[
            const SizedBox(height: 8),
            Text(l.bizNotLive,
                style: TextStyle(
                    color: soft, fontSize: AppText.secondary, height: 1.35)),
          ],
        ],
      ),
    );
  }
}

/// One figure over the leads. Tapping it opens the list.
class StatTile {
  final Key key;
  final String label;

  /// Null draws a shimmer: the leads are on their way.
  final int? value;
  final VoidCallback? onTap;
  const StatTile(
      {required this.key, required this.label, this.value, this.onTap});
}

class StatRow extends StatelessWidget {
  final List<StatTile> tiles;
  const StatRow({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, t) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            key: t.key,
            child: DecoratedBox(
              decoration: dashboardCard(cs),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: t.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (t.value == null)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 5),
                            child:
                                Skeleton(width: 28, height: 18, radius: 6),
                          )
                        else
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('${t.value}',
                                style: TextStyle(
                                    fontSize: AppText.title,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface)),
                          ),
                        const SizedBox(height: 2),
                        Text(t.label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: AppText.caption,
                                height: 1.2,
                                color:
                                    cs.onSurface.withValues(alpha: 0.7))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// The dashboard while the businesses are on their way: shimmering shapes where
/// the card, the figures and the leads will be.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Skeleton(height: 136, radius: AppRadius.xl),
        SizedBox(height: 10),
        Row(children: [
          Expanded(child: Skeleton(height: 76, radius: AppRadius.lg)),
          SizedBox(width: 8),
          Expanded(child: Skeleton(height: 76, radius: AppRadius.lg)),
          SizedBox(width: 8),
          Expanded(child: Skeleton(height: 76, radius: AppRadius.lg)),
        ]),
        SizedBox(height: 20),
        Skeleton(width: 130, height: 18, radius: 9),
        SizedBox(height: 12),
        Skeleton(height: 68, radius: AppRadius.md),
        SizedBox(height: 8),
        Skeleton(height: 68, radius: AppRadius.md),
      ],
    );
  }
}
