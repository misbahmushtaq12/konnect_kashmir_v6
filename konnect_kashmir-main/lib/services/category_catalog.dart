/// The services as the backend's catalog lists them
/// (`get_service_category_catalog`): the groups in the order to show them, each
/// with its categories. Which groups there are, what they are called, what is in
/// them and in what order all come from the database; the app only draws it.
library;

class CatalogGroup {
  /// The group's key (`home_repair`...), or `featured`.
  final String id;

  /// The group the backend makes of the pinned categories. They are also in
  /// their own groups.
  final bool isFeatured;

  final String nameEn;
  final String? nameHi;
  final String? nameUr;

  /// Each category as the app keeps one: `slug`, `name` (English), `name_hi`,
  /// `name_ur`, `icon_name`, `image_url`, `group_key`, `is_pinned`,
  /// `display_order` and `listing_count`, as the backend sent them.
  final List<Map<String, dynamic>> categories;

  const CatalogGroup({
    required this.id,
    required this.isFeatured,
    required this.nameEn,
    this.nameHi,
    this.nameUr,
    required this.categories,
  });

  CatalogGroup _with(List<Map<String, dynamic>> categories) => CatalogGroup(
        id: id,
        isFeatured: isFeatured,
        nameEn: nameEn,
        nameHi: nameHi,
        nameUr: nameUr,
        categories: categories,
      );
}

class CategoryCatalog {
  /// The name the last catalog is saved under on the phone (as [raw]).
  static const String savedKey = 'service_catalog_cache';

  /// In the backend's order. None is empty.
  final List<CatalogGroup> groups;

  /// As the backend sent it (kept on the phone for the next start).
  final Map<String, dynamic> raw;

  const CategoryCatalog._(this.groups, this.raw);

  /// The answer of `get_service_category_catalog`, or null when it is not one
  /// (an error, an older backend) or lists no category.
  static CategoryCatalog? parse(Object? json) {
    if (json is! Map || json['groups'] is! List) return null;
    String? text(Object? v) {
      final s = v?.toString().trim();
      return s == null || s.isEmpty ? null : s;
    }

    final groups = <CatalogGroup>[];
    for (final g in json['groups'] as List) {
      if (g is! Map || g['categories'] is! List || g['is_active'] == false) {
        continue;
      }
      final id = text(g['id']) ?? text(g['key']);
      final name = text(g['name_en']) ?? text(g['name']);
      if (id == null || name == null) continue;
      final categories = <Map<String, dynamic>>[];
      for (final c in g['categories'] as List) {
        if (c is! Map || c['is_active'] == false) continue;
        final slug = text(c['slug']);
        final english = text(c['name_en']) ?? text(c['name']);
        if (slug == null || english == null) continue;
        categories.add({
          ...Map<String, dynamic>.from(c),
          'slug': slug,
          'name': english,
          'group_key': c['group_key'] ?? c['group_id'],
          'icon_name': c['icon_name'] ?? c['icon'],
        });
      }
      if (categories.isEmpty) continue;
      groups.add(CatalogGroup(
        id: id,
        isFeatured: g['kind'] == 'featured',
        nameEn: name,
        nameHi: text(g['name_hi']),
        nameUr: text(g['name_ur']),
        categories: categories,
      ));
    }
    if (groups.isEmpty) return null;
    return CategoryCatalog._(groups, Map<String, dynamic>.from(json));
  }

  /// Every category once, group by group (a pinned one is not listed twice).
  List<Map<String, dynamic>> get categories {
    final seen = <String>{};
    return [
      for (final g in [
        ...groups.where((g) => !g.isFeatured),
        ...groups.where((g) => g.isFeatured),
      ])
        for (final c in g.categories)
          if (seen.add(c['slug'] as String)) c,
    ];
  }

  /// The groups with only the first [limit] categories counting group by group
  /// (Home before "Show all"); all of them when null. Featured is never cut and
  /// does not count.
  List<CatalogGroup> shown({int? limit}) {
    if (limit == null) return groups;
    var left = limit;
    final out = <CatalogGroup>[];
    for (final g in groups) {
      if (g.isFeatured) {
        out.add(g);
        continue;
      }
      if (left <= 0) continue;
      final some = g.categories.take(left).toList();
      left -= some.length;
      out.add(g._with(some));
    }
    return out;
  }
}
