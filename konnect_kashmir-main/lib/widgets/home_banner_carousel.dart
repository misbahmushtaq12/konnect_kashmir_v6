import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/home_banner.dart';
import '../services/home_banners_controller.dart';
import '../theme/app_theme.dart';

/// Home's banners under a "Sponsored" label: one at a time, swiped between, with
/// a dot for each. Each picture is shown whole. Home shows this only when there
/// is a banner.
class HomeBannerCarousel extends StatefulWidget {
  const HomeBannerCarousel({
    super.key,
    required this.banners,
    required this.onTapFor,
    required this.onFailed,
  }) : assert(banners.length > 0);

  final List<ReadyBanner> banners;

  /// What a tap on a banner does; null when it leads nowhere.
  final VoidCallback? Function(HomeBanner banner) onTapFor;

  /// A banner whose picture stopped loading.
  final void Function(ReadyBanner banner) onFailed;

  @override
  State<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<HomeBannerCarousel> {
  /// The shapes the box may take, width over height. A picture outside them is
  /// still shown whole, with the card showing beside or above it.
  static const double _tallest = 1.6, _widest = 4;

  /// With words over a picture the box is at least this high (more with larger
  /// text), so that they fit.
  static const double _roomForWords = 112;

  final PageController _pages = PageController();
  int _page = 0;

  @override
  void didUpdateWidget(HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Fewer banners than before: back onto one that is there.
    final last = widget.banners.length - 1;
    if (_page > last) {
      _page = last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(_page);
      });
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final banners = widget.banners;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.sponsored,
          style: TextStyle(
              fontSize: AppText.caption,
              fontWeight: FontWeight.w600,
              color: cs.mutedInk),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, box) {
          // The first picture's own shape.
          var height = box.maxWidth /
              banners.first.aspectRatio.clamp(_tallest, _widest);
          if (banners.any((b) => b.banner.title != null)) {
            height = math.max(
                height, MediaQuery.textScalerOf(context).scale(_roomForWords));
          }
          return SizedBox(
            height: height,
            child: PageView.builder(
              controller: _pages,
              itemCount: banners.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (_, i) => _slide(banners[i]),
            ),
          );
        }),
        if (banners.length > 1) ...[
          const SizedBox(height: 8),
          // (The slides themselves are what a screen reader moves through.)
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < banners.length; i++)
                  AnimatedContainer(
                    key: ValueKey('banner-dot-$i'),
                    duration: const Duration(milliseconds: 200),
                    width: i == _page ? 16 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _page
                          ? context.brand
                          : cs.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _slide(ReadyBanner ready) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final banner = ready.banner;
    final onTap = widget.onTapFor(banner);
    final corners = BorderRadius.circular(AppRadius.md);
    return MergeSemantics(
      key: ValueKey('banner-${banner.id}'),
      child: Semantics(
        container: true,
        image: true,
        button: onTap != null,
        label: banner.altText,
        child: Material(
          color: Color.alphaBlend(cs.surface, AppColors.baseBg(theme)),
          borderRadius: corners,
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            Image(
              image: ready.image,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) widget.onFailed(ready);
                });
                return const SizedBox.shrink();
              },
            ),
            if (banner.title != null)
              Align(
                  alignment: Alignment.bottomCenter, child: _words(banner)),
            // Over the picture, so that a press shows on it.
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: cs.cardLine),
                    borderRadius: corners,
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// The title, and under it the line and the button there may be, on a deep
  /// green band so that they read on any picture.
  Widget _words(HomeBanner banner) {
    return Container(
      width: double.infinity,
      color: AppColors.primaryDark.withValues(alpha: 0.82),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            banner.title!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: AppText.body,
                fontWeight: FontWeight.w700,
                height: 1.2,
                color: AppColors.lightSurface),
          ),
          if (banner.subtitle != null)
            Text(
              banner.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: AppText.caption,
                  height: 1.3,
                  color: AppColors.lightSurface),
            ),
          if (banner.ctaText != null)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lightSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                banner.ctaText!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: AppText.caption,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: AppColors.primaryDark),
              ),
            ),
        ],
      ),
    );
  }
}
