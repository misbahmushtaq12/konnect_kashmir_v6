import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// How a category photo is fetched. The app keeps it on the phone, so it is
/// downloaded once; the tests replace [factory] so no network is used.
class CategoryImages {
  CategoryImages._();

  static ImageProvider Function(String url) factory =
      (url) => CachedNetworkImageProvider(url);
}

/// The photo of a service category (`service_categories.image_url`). It fills
/// the box it is given, edge to edge: scaled to cover it and cropped, never
/// stretched. Its shape is whatever that box is clipped to.
///
/// A category with no photo, or one whose photo cannot be loaded, shows the
/// "Other" photo; if that cannot be had either (no internet, nothing kept), a
/// plain soft fill. A broken picture is never shown.
class CategoryThumbnail extends StatelessWidget {
  const CategoryThumbnail({super.key, required this.imageUrl});

  final String? imageUrl;

  static const String fallbackUrl =
      'https://konnectkashmir.com/category-thumbnails/other.webp';

  /// Which part of a photo is kept when the box is wider than the photo: more of
  /// the upper part than of the lower, because that is where the faces are.
  static const Alignment focus = Alignment(0, -0.8);

  @override
  Widget build(BuildContext context) {
    final saved = imageUrl?.trim();
    final url = saved == null || saved.isEmpty ? fallbackUrl : saved;
    // A soft sage fill, seen on the tile in both themes.
    final blank = ColoredBox(
        color: Theme.of(context).colorScheme.iconSoft.withValues(alpha: 0.12));
    final dots = MediaQuery.devicePixelRatioOf(context);

    return LayoutBuilder(builder: (context, box) {
      // Decoded no wider than it is drawn, to save memory in a long grid.
      final pixels = (box.maxWidth * dots).round();

      Widget photo(String url, Widget Function() otherwise) => Image(
            // A new address is a new picture.
            key: ValueKey(url),
            image: ResizeImage(CategoryImages.factory(url), width: pixels),
            width: box.maxWidth,
            height: box.maxHeight,
            fit: BoxFit.cover,
            alignment: focus,
            // The tile's name says what it is.
            excludeFromSemantics: true,
            frameBuilder: (_, child, frame, atOnce) =>
                frame == null && !atOnce ? blank : child,
            errorBuilder: (_, __, ___) => otherwise(),
          );

      return SizedBox.expand(
        child: photo(
          url,
          () => url == fallbackUrl ? blank : photo(fallbackUrl, () => blank),
        ),
      );
    });
  }
}
