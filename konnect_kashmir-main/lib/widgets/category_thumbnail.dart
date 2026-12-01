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
/// the box it is given, edge to edge: scaled to cover it, never stretched, and
/// held where its subject is (see [focusOf]) where the box trims it. Its corners
/// are whatever the box is clipped to.
///
/// A category with no photo, or one whose photo cannot be loaded, shows the
/// "Other" photo; if that cannot be had either (no internet, nothing kept), a
/// plain soft fill. A broken picture is never shown.
class CategoryThumbnail extends StatelessWidget {
  const CategoryThumbnail({super.key, required this.imageUrl});

  final String? imageUrl;

  static const String fallbackUrl =
      'https://konnectkashmir.com/category-thumbnails/other.webp';

  /// Where a photo is held when its box is wider than it is tall and trims it at
  /// the top and bottom: -1 keeps the very top, 1 the very bottom. Most photos
  /// are of someone at work, with a head or a hat close to the top, so by
  /// default nearly all of the trim comes off the bottom.
  static const double _keepTop = -0.8;

  /// The photos held elsewhere, by file name (all of them were looked at, 1 Dec
  /// 2026, their top edges enlarged). A new photo has a new name, and so starts
  /// from the default.
  static const Map<String, double> focusByFile = {
    // A head, hat or helmet right at the top edge: nothing is trimmed there.
    'car_detailing.webp': -1,
    'catering.webp': -1,
    'designer.webp': -1,
    'electrician.webp': -1,
    'gardener.webp': -1,
    'makeup_artist.webp': -1,
    'physiotherapist.webp': -1,
    'plumber.webp': -1,
    'web_mobile.webp': -1,
    'woodworks_joinery.webp': -1,
    // Something close to both edges: trimmed a little more at the top.
    'borewell.webp': -0.5,
    'heating-hamams.webp': -0.5,
    'laundry.webp': -0.5,
    'other.webp': -0.6,
    'professional_instructor.webp': -0.5,
    // Things set out over the whole picture: trimmed evenly.
    'Furniture-and-Fixture.webp': 0,
    'bakery.webp': 0,
    'books_stationary.webp': 0,
    'building_material.webp': 0,
    'car_bike.webp': 0,
    'car_rental.webp': 0,
    'custom_gifting.webp': 0,
    'dry_fruits.webp': 0,
    'electronics_hardware.webp': 0,
    'grocery.webp': 0,
    'saffron.webp': 0,
    'training_fitness.webp': 0,
    // The subject reaches the bottom, with room above it.
    'kidswear.webp': 0.2,
    'food_beverages.webp': 0.4,
    'milk_dairy.webp': 0.5,
    'sales_marketing.webp': 0.6,
  };

  /// Where the photo at [url] is held.
  static Alignment focusOf(String url) =>
      Alignment(0, focusByFile[url.split('?').first.split('/').last] ?? _keepTop);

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
            alignment: focusOf(url),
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
