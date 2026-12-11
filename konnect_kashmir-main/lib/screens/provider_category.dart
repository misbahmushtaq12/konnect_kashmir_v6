/// One service's own list of providers: which service it is, and what the Home
/// screen had already chosen or loaded, so the list opens in the same area
/// without asking for the same things again.
class ProviderCategory {
  /// The category's id (`service_categories.slug`, which is what a provider's
  /// `service_type` holds). The list is filtered by this, never by the name.
  final String slug;

  /// The database's own (English) name; it is shown in the app's language.
  final String name;

  /// The area chosen on Home, if any.
  final String? districtId;
  final String? districtName;
  final String? localityId;
  final String? localityName;

  /// The district that was found from the customer's location, so that a newer
  /// location may still replace it (one the customer picked is never replaced).
  final String? autoDistrictId;

  /// The customer chose "All districts": location must not pick one again.
  final bool areaCleared;

  /// The order chosen on Home: newest, verified or name.
  final String sort;

  /// Lists Home already has; the screen asks for any that is empty.
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> districts;
  final List<Map<String, dynamic>> localities;

  const ProviderCategory({
    required this.slug,
    required this.name,
    this.districtId,
    this.districtName,
    this.localityId,
    this.localityName,
    this.autoDistrictId,
    this.areaCleared = false,
    this.sort = 'newest',
    this.categories = const [],
    this.districts = const [],
    this.localities = const [],
  });

  /// The screen's route name, as screen views are counted under it.
  static const String routeName = '/category_providers';
}
