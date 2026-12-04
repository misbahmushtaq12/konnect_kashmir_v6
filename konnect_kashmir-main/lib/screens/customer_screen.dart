import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import '../l10n/category_names.dart';
import '../widgets/app_overlays.dart';
import '../widgets/app_snack.dart';
import 'package:flutter/services.dart';
import 'package:konnect_kashmir/screens/profile2.dart';
import 'package:konnect_kashmir/screens/vendor_dashboard.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:konnect_kashmir/services/api_service.dart';
import '../services/live_sync.dart';
import '../services/analytics_service.dart';
import '../services/app_analytics.dart';
import '../services/app_links.dart';
import 'business_details/business_details_host.dart';
import 'business_details/business_details_screen.dart';
import '../services/business_share.dart';
import '../services/home_banner.dart';
import '../services/home_banners_controller.dart';
import '../services/category_catalog.dart';
import '../services/category_groups.dart';
import '../services/customer_location.dart';
import '../services/map_link.dart';
import '../services/search_gate.dart';
import '../providers/auth_provider.dart';
import 'package:konnect_kashmir/screens/dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import '../theme/provider_list_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/app_chip.dart';
import '../widgets/app_header.dart';
import '../widgets/app_widgets.dart';
import '../widgets/error_retry.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/home_banner_carousel.dart';
import 'main_shell.dart';
import '../widgets/provider_card_skeleton.dart';
import '../widgets/share_business_button.dart';
import '../widgets/category_grid_layout.dart';
import '../widgets/category_meta.dart';
import '../widgets/category_thumbnail.dart';
import 'ad_watch_dialog.dart';
import 'provider_category.dart';

/// How much the app's Chinar leaf is faded behind Home (see [FadedLeaf]): there
/// it lies between photographs and their names, so it is drawn a little softer
/// than on the other screens, but still plainly there.
const double homeLeafFade = 0.2;

class CustomerScreen extends StatefulWidget {
  /// One service's own list of providers (opened by tapping it on Home): its
  /// name and Back at the top, and only its providers, whatever is searched,
  /// filtered or cleared. Null on every other use of this screen.
  final ProviderCategory? category;

  /// Optional: open the screen with a service category already selected
  /// (used by the Home screen's category tiles).
  final String? initialCategory;

  /// Pre-fills the search box (e.g. tapping a provider on Home).
  final String? initialSearch;

  /// Opens with the context.l10n.savedProvidersOnly filter on.
  final bool initialFavoritesOnly;

  /// Opens the "watch an ad for credits" sheet once data has loaded.
  final bool openAdsOnStart;

  /// False while another bottom-nav tab is showing (Home stays alive in an
  /// IndexedStack); leaving Home collapses the context.l10n.ourServices grid.
  final bool isActive;

  /// Avatar tap on the Home tab: switch to the Profile tab instead of pushing.
  final VoidCallback? onOpenProfile;

  const CustomerScreen({
    Key? key,
    this.category,
    this.initialCategory,
    this.initialSearch,
    this.initialFavoritesOnly = false,
    this.openAdsOnStart = false,
    this.isActive = true,
    this.onOpenProfile,
  }) : super(key: key);
  @override
  State<CustomerScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<CustomerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver
    implements BusinessDetailsHost {
  bool _showAllCategories = false;

  // Temporary UI state only: collapse context.l10n.ourServices whenever Home is left,
  // either by switching bottom-nav tab or by another route covering Home.
  Animation<double>? _coveringRoute;

  @override
  void didUpdateWidget(CustomerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) _showAllCategories = false;
    // Credits change elsewhere (e.g. revealing a lead); refresh on return.
    if (!oldWidget.isActive && widget.isActive) _loadUserCredits();
    // Back on Home: if the customer has moved to another district, follow them.
    if (!oldWidget.isActive && widget.isActive) {
      _applyCustomerArea(Future<void>.value());
    }
    // And an admin may have changed the services and banners meanwhile.
    if (!oldWidget.isActive && widget.isActive) {
      _refreshServiceCategories();
      _refreshHomeBanners();
    }
  }

  /// The same on coming back to the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActive) {
      _refreshServiceCategories();
      _refreshHomeBanners();
    }
  }

  // ── The admin's banners, on Home ─────────────────────────────────────────

  late final HomeBannersController _homeBanners =
      HomeBannersController(() => _api.getHomeBanners());

  void _refreshHomeBanners() {
    _homeBanners
        .refresh()
        .catchError((e) => debugPrint('loadHomeBanners: $e'));
  }

  /// What a tap on [banner] does; null when it leads nowhere the app can go (it
  /// is then only a picture).
  VoidCallback? _bannerTap(HomeBanner banner) {
    switch (BannerDestination.of(banner)) {
      case BannerWebsite(:final uri):
        return () => _openBannerWebsite(uri);
      case BannerBusiness(:final id):
        return () => Navigator.of(context)
            .push(businessDetailsRoute(host: this, vendorId: id));
      case BannerService(:final key):
        // Only a service the app has: by its slug, or its id.
        for (final c in _serviceCategories) {
          final slug = c['slug']?.toString();
          if (slug == null || (slug != key && c['id']?.toString() != key)) {
            continue;
          }
          return () => _openCategory(slug, c['name']?.toString() ?? slug);
        }
        return null;
      case BannerPage(:final route):
        return () => Navigator.of(context).pushNamed(route);
      case BannerMyBusiness():
        return () => MainShell.tabRequest.value = MainShell.tabMyBusiness;
      case null:
        return null;
    }
  }

  /// In the phone's browser, never inside the app.
  Future<void> _openBannerWebsite(Uri uri) async {
    var opened = false;
    try {
      opened = await BannerWebsite.openInBrowser(uri);
    } catch (_) {}
    if (!opened && mounted) {
      showAppSnack(context, context.l10n.couldntOpenLink, type: SnackType.info);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The balance is shared with every other screen (and kept live from the
    // backend), so a change anywhere shows up here at once.
    final shared = context.watch<LiveSync>().credits;
    if (shared != null) userCredits = shared;
    // A contact unlocked elsewhere (another device) shows as unlocked at once.
    final live = context.watch<LiveSync>();
    if (live.unlockedTick != _unlockedTick) {
      _unlockedTick = live.unlockedTick;
      for (final id in live.unlockedVendorIds) {
        revealedVendors[id] = true;
      }
    }
    final secondary = ModalRoute.of(context)?.secondaryAnimation;
    if (secondary != _coveringRoute) {
      _coveringRoute?.removeStatusListener(_onRouteCovered);
      _coveringRoute = secondary;
      secondary?.addStatusListener(_onRouteCovered);
    }
  }

  void _onRouteCovered(AnimationStatus status) {
    // Fully covered by another screen, so the collapse is never seen. A
    // service's own list is the exception: Back from it finds Home as it was.
    if (status == AnimationStatus.completed &&
        _showAllCategories &&
        !_openingCategory &&
        mounted) {
      setState(() => _showAllCategories = false);
    }
  }

  /// True while a service's list is open over Home.
  bool _openingCategory = false;

  /// A service tapped on Home: its own list, in the area chosen here. Home is
  /// left exactly as it is underneath.
  Future<void> _openCategory(String slug, String name) async {
    if (_openingCategory) return; // two quick taps open one list
    _openingCategory = true;
    FocusScope.of(context).unfocus();
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: ProviderCategory.routeName),
        builder: (_) => CustomerScreen(
          category: ProviderCategory(
            slug: slug,
            name: name,
            districtId: selectedDistrictId,
            districtName: selectedDistrictName,
            localityId: selectedLocalityId,
            localityName: selectedLocalityName,
            autoDistrictId: _autoDistrictId,
            areaCleared: _areaOptOut,
            categories: _serviceCategories,
            districts: _districts,
            localities: _localities,
          ),
        ),
      ));
    } finally {
      _openingCategory = false;
    }
    // A contact may have been unlocked there, or an ad watched.
    if (!mounted || !context.read<AuthProvider>().isAuthenticated) return;
    _loadAlreadyUnlocked().catchError((e) => debugPrint('loadUnlocked: $e'));
    _loadAdWatchCounts().catchError((e) => debugPrint('loadAdCounts: $e'));
  }

  // Home-tab search mode (search bar slides to the top, results only).
  final FocusNode _searchFocus = FocusNode();
  bool _searchActive = false;
  String _resultsFor = ''; // query the current `vendors` list belongs to
  // (Made in initState: only Home animates its search, and a controller made
  // lazily would be created while another screen is being closed.)
  late final AnimationController _searchAnim;
  late final Animation<double> _searchFade =
      CurvedAnimation(parent: _searchAnim, curve: Curves.easeOutCubic);

  /// Home itself lists no providers: they are on each service's own screen, and
  /// here only as the results of a search.
  bool get _listIsHidden => _isHomeTab && !_searchActive;

  /// The list in hand does not match the filters (it was not asked for while
  /// nothing showed it).
  bool _vendorsStale = true;

  // ── Pinned search bar (Home tab) ──────────────────────────────────────────
  // Appears once the real search bar has scrolled out of view. Tapping the
  // search part scrolls back up and focuses the real field; the district chip
  // opens the district picker directly.
  final ValueNotifier<bool> _showSticky = ValueNotifier<bool>(false);

  void _onScrollTick() {
    if (!_scrollController.hasClients) return;
    final show = _scrollController.offset > 280;
    if (show != _showSticky.value) _showSticky.value = show;
    // Near the end of what is loaded: fetch the next page before they hit it.
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 900) _loadMoreVendors();
  }

  Future<void> _focusSearchFromSticky() async {
    if (_scrollController.hasClients) {
      await _scrollController.animateTo(0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    }
    if (mounted) _searchFocus.requestFocus();
  }

  Widget _buildStickyBar(double hPad) {
    final cs = Theme.of(context).colorScheme;
    final colors = ProviderListColors.of(cs);
    final query = _searchController.text.trim();
    final border = Border.all(color: colors.cardBorder);

    // Compact filter chip that fills its half of the row.
    Widget chip(IconData icon, String label, bool active, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: colors.filterFill(active),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: colors.filterLine(active)),
            ),
            child: Row(children: [
              Icon(icon, size: 17, color: colors.filterIcon(active)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppText.secondary,
                        fontWeight: FontWeight.w600,
                        color: colors.filterText(active))),
              ),
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 18, color: colors.filterIcon(active)),
            ]),
          ),
        ),
      );
    }

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ValueListenableBuilder<bool>(
        valueListenable: _showSticky,
        builder: (context, show, _) => IgnorePointer(
          ignoring: !show,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            offset: Offset(0, show ? 0 : -1),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: show ? 1 : 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 8),
                decoration: BoxDecoration(
                  color: AppColors.baseBg(Theme.of(context)),
                  border: Border(
                      bottom: BorderSide(
                          color: cs.cardLine)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  InkWell(
                    onTap: _focusSearchFromSticky,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                          color: colors.searchFill,
                          borderRadius: BorderRadius.circular(999),
                          border: border),
                      child: Row(children: [
                        Icon(Icons.search_rounded,
                            size: 20,
                            color: cs.iconSoft),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            query.isEmpty ? context.l10n.searchVendors : query,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: AppText.body,
                                color: cs.onSurface.withValues(
                                    alpha: query.isEmpty ? 0.62 : 0.9)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    chip(Icons.location_city_outlined,
                        selectedDistrictName ?? context.l10n.allDistricts,
                        selectedDistrictId != null, _showDistrictSheet),
                    const SizedBox(width: 8),
                    chip(Icons.place_outlined,
                        selectedLocalityName ?? context.l10n.allLocalities,
                        selectedLocalityId != null, _showLocalitySheet),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// True for the Home tab, false when this screen was opened on top of another
  /// one ("Find services", or a service's own list). It asks this screen's own
  /// route. Navigator.canPop is not used: it also says "can pop" while a bottom
  /// sheet or dialog is open over Home, and the screen then switched to the
  /// "Find services" layout behind the district and locality sheets.
  bool get _isHomeTab =>
      widget.category == null && (ModalRoute.of(context)?.isFirst ?? true);

  void _onSearchFocusChange() {
    if (_searchFocus.hasFocus && !_searchActive && _isHomeTab) {
      setState(() => _searchActive = true);
      _searchAnim.forward();
      // With an area already chosen, search shows its providers straight away.
      if (_vendorsStale &&
          (selectedDistrictId != null || selectedLocalityId != null)) {
        _loadVendors();
      }
    }
  }

  void _exitSearch() {
    _searchFocus.unfocus();
    final hadQuery = searchQuery.isNotEmpty;
    _search.reset();
    _searchController.clear();
    searchQuery = '';
    setState(() => _searchActive = false);
    _searchAnim.reverse();
    // Also reload when the list on screen (or on its way) belongs to a search
    // that was just dropped, e.g. "apple" deleted down to "ap" a moment ago.
    if (hadQuery || _resultsFor.isNotEmpty || _refreshingVendors) _loadVendors();
  }
  
  ApiService get _api => ApiService(
    token: context.read<AuthProvider>().accessToken,
    userId: context.read<AuthProvider>().userId,
  );

  final ScrollController _scrollController = ScrollController();

  int _selectedNavIndex = 0;

  int totalVendors = 382;
  int totalDistricts = 234;
  int totalServices = 58;

  List<dynamic> vendors = [];

  // Providers come from the backend a page at a time (infinite scroll).
  static const int _pageSize = 20;
  int? _vendorTotal; // real number of providers matching the filters
  bool _hasMore = false;
  bool _loadingMore = false;
  int _nextOffset = 0;
  DateTime? _moreRetryAt;
  bool _vendorsStarted = false;
  bool _areaChecked = false;
  bool _areaOptOut = false; // the customer cleared the district themselves
  String? _autoDistrictId; // district chosen from the customer location
  String? _userPlace; // the name of where the customer is, once known
  int _placeAsked = 0, _placeShown = 0;

  List<Map<String, dynamic>> _availableAds = [];
  final Map<dynamic, int> _adWatchCounts = {};

  List<Map<String, dynamic>> _districts = [];
  List<Map<String, dynamic>> _localities = [];
  List<Map<String, dynamic>> _serviceCategories = [];

  /// Asked for, and the server had none (no internet, and none saved from an
  /// earlier visit): the built-in list is shown, without groups.
  bool _categoriesGaveUp = false;

  /// The backend's catalog of services: its groups, in order, each with its
  /// categories. Null until it has come, and when only the plain category list
  /// could be had (the app's own groups are used then).
  CategoryCatalog? _catalog;

  /// The load of the categories that is under way, if one is.
  Future<void>? _categoriesLoad;

  /// The last catalog, or the last plain list, the server gave (only the newer
  /// of the two is kept). It is on the phone so the groups (and Featured) are on
  /// screen at once; the live answer replaces it.
  static const String _catalogCacheKey = CategoryCatalog.savedKey;
  static const String _categoriesCacheKey = 'service_categories_cache';

  String? selectedDistrictId;
  String? selectedDistrictName;
  String? selectedLocalityId;
  String? selectedLocalityName;
  String? selectedServiceSlug;
  String? selectedServiceName;
  String? selectedBrowseCategory;
  bool verifiedOnly = false;
  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  // Decides when a text search is sent: 3+ characters, debounced, and not again
  // for the same text in another letter case. `searchQuery` mirrors its result.
  late final SearchGate _search = SearchGate(onSearch: _loadVendors);
  String _sort = 'newest'; // newest | experience | price_low
  bool _favoritesOnly = false;
  Set<String> _favorites = {};
  int _vendorReq = 0; // guards against out-of-order API responses
  bool _refreshingVendors = false;
  String? _vendorsError; // set when the last providers request failed

  bool isLoading = true;
  bool isLoadingLocalities = false;

  int userCredits = 5;
  int _unlockedTick = 0;
  // Vendors whose number is being looked up (it is not free to re-ask).
  final Set<String> _phoneRequested = {};
  Map<dynamic, bool> revealedVendors = {};
  Map<dynamic, String> _revealedPhones = {};
  Map<dynamic, bool> _isRevealingVendor = {};
  Map<dynamic, int> vendorRatings = {};
  Map<dynamic, TextEditingController> reviewControllers = {};
  Map<dynamic, String?> selectedReportReason = {};
  Map<dynamic, TextEditingController> reportControllers = {};

  @override
  void initState() {
    super.initState();
    _searchAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    selectedBrowseCategory = widget.initialCategory;
    userCredits = context.read<LiveSync>().credits ?? userCredits;
    final category = widget.category;
    if (category != null) {
      selectedBrowseCategory = category.slug;
      selectedDistrictId = category.districtId;
      selectedDistrictName = category.districtName;
      selectedLocalityId = category.localityId;
      selectedLocalityName = category.localityName;
      _autoDistrictId = category.autoDistrictId;
      _areaOptOut = category.areaCleared;
      _serviceCategories = List.of(category.categories);
      _districts = List.of(category.districts);
      _localities = List.of(category.localities);
    }
    _restoreCachedCategories();
    final initialSearch = (widget.initialSearch ?? '').trim();
    if (initialSearch.isNotEmpty) {
      _searchController.text = initialSearch;
      searchQuery = initialSearch;
      _search.reset(initialSearch);
    }
    _favoritesOnly = widget.initialFavoritesOnly;
    _searchFocus.addListener(_onSearchFocusChange);
    _scrollController.addListener(_onScrollTick);
    // A link to a business is Home's to open, which stays underneath. Noticing
    // that the app is back in front is Home's too: it lists the services.
    if (category == null) {
      WidgetsBinding.instance.addObserver(this);
      AppLinks.businessRequest.addListener(_onBusinessRequest);
      _onBusinessRequest();
    }
    _loadFavorites();
    _loadData().then((_) {
      if (widget.openAdsOnStart && mounted && _hasWatchableAds) {
        _showWatchAdSheet();
      }
    });
  }

  /// A link asked for one business: open its details screen. The request is
  /// cleared once taken, so it is shown once. (The screen loads the business by
  /// its id itself, with its own loading, not-found and retry states.)
  void _onBusinessRequest() {
    final id = AppLinks.businessRequest.value;
    if (id == null) return;
    AppLinks.businessRequest.value = null;
    // After this frame: a screen cannot be opened while this one is being built.
    // (A frame is asked for, because an idle screen would not draw one.)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(businessDetailsRoute(host: this, vendorId: id));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Publishes a balance the backend just reported, plus the transaction it made.
  void _syncBalance(int balance) {
    final live = context.read<LiveSync>();
    live.setCredits(balance);
    live.transactionHappened();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _homeBanners.dispose();
    _search.dispose();
    _analyticsTimer?.cancel();
    _coveringRoute?.removeStatusListener(_onRouteCovered);
    _searchFocus.removeListener(_onSearchFocusChange);
    _scrollController.removeListener(_onScrollTick);
    AppLinks.businessRequest.removeListener(_onBusinessRequest);
    _showSticky.dispose();
    _detailsTick.dispose();
    _searchFocus.dispose();
    _searchAnim.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    for (final c in reviewControllers.values) {
      c.dispose();
    }
    for (final c in reportControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Shows the providers of the district the customer is in right now. The
  /// position is the customer's own device position (never a fixed city), and
  /// it is matched to the app's districts list. If the permission is refused,
  /// location is off, or they are outside every district, nothing changes and
  /// all providers are shown as before. Anything the customer picked or cleared
  /// themselves is left alone. The same position also names the place shown
  /// above the headline, whatever district is picked.
  Future<void> _applyCustomerArea(Future<void> districtsReady) async {
    final firstTime = !_areaChecked;
    _areaChecked = true;
    try {
      // Last known spot first (instant), then the fresh fix.
      final known = await CustomerLocation.lastKnown();
      if (known != null && firstTime) {
        _showPlaceOf(known.lat, known.lng);
        await districtsReady;
        await _useAreaOf(known.lat, known.lng);
      }
      final pos = await CustomerLocation.current();
      if (pos == null) return;
      _showPlaceOf(pos.latitude, pos.longitude);
      await districtsReady;
      await _useAreaOf(pos.latitude, pos.longitude);
    } catch (_) {}
  }

  Future<void> _showPlaceOf(double lat, double lng) async {
    final ask = ++_placeAsked;
    final place = await CustomerLocation.placeLabel(lat, lng);
    // An older spot's name never replaces a newer one's.
    if (!mounted || place == null || ask < _placeShown) return;
    _placeShown = ask;
    if (place != _userPlace) setState(() => _userPlace = place);
  }

  /// The district found from the customer's location last time. Using it at once
  /// lets the first provider list load straight away; the fresh location only
  /// confirms it in the background (and re-lists if the customer has moved).
  Future<void> _restoreSavedArea() async {
    if (_areaOptOut || selectedDistrictId != null || selectedLocalityId != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString('cust_district_id');
      if (id == null || !mounted) return;
      selectedDistrictId = id;
      selectedDistrictName = prefs.getString('cust_district_name');
      _autoDistrictId = id;
    } catch (_) {}
  }

  Future<void> _saveArea(String id, String? name) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cust_district_id', id);
      if (name != null) await prefs.setString('cust_district_name', name);
    } catch (_) {}
  }

  Future<void> _useAreaOf(double lat, double lng) async {
    if (_areaOptOut) return;
    final names = await CustomerLocation.areaNames(lat, lng);
    final match = CustomerLocation.matchDistrict(names, _districts);
    if (!mounted || match == null || _areaOptOut) return;
    final id = match['id']?.toString();
    if (id == null || id == selectedDistrictId) return;
    // Only replace our own choice or an empty one, never the customer's.
    final untouched = selectedDistrictId == null || selectedDistrictId == _autoDistrictId;
    if (!untouched || selectedLocalityId != null) return;
    setState(() {
      selectedDistrictId = id;
      selectedDistrictName = match['name']?.toString();
      _autoDistrictId = id;
    });
    _saveArea(id, match['name']?.toString());
    _loadLocalities(id);
    // Already listing providers: start again from page 1 for the new area.
    if (_vendorsStarted) _loadVendors();
  }

  Future<void> _loadData({bool quiet = false}) async {
    if (!mounted) return;
    // Pull-to-refresh is "quiet": its own spinner shows, not a second loader.
    if (!quiet) setState(() => isLoading = true);
    await _restoreSavedArea();
    // A service's list is handed what Home has already loaded, and asks again
    // only when pulled down to refresh.
    final handed = widget.category != null && !quiet;
    final districtsReady = handed && _districts.isNotEmpty
        ? Future<void>.value()
        : _loadDistricts().catchError((e) => debugPrint('loadDistricts: $e'));
    // (Home has already looked for the customer's area by then.)
    if (widget.category == null ||
        (selectedDistrictId == null && !_areaOptOut)) {
      _applyCustomerArea(districtsReady); // in the background
    }
    // Home's banners, on their own: nothing waits for them.
    if (widget.category == null) _refreshHomeBanners();
    await Future.wait([
      if (widget.category == null)
        _loadStats().catchError((e) => debugPrint('loadStats: $e')),
      // The provider list starts at once. It follows the saved district; the
      // location check runs alongside and re-lists only if the area changed.
      // (On Home nothing lists them until a search: see _loadVendors.)
      Future<void>.sync(() {
        _vendorsStarted = true;
        return _loadVendors();
      }).catchError((e) => debugPrint('loadVendors: $e')),
      _loadAds().catchError((e) => debugPrint('loadAds: $e')),
      districtsReady,
      if (!handed || _serviceCategories.isEmpty)
        _loadServiceCategories()
            .catchError((e) => debugPrint('loadServiceCategories: $e')),
      _loadUserCredits().catchError((e) => debugPrint('loadCredits: $e')),
      _loadAlreadyUnlocked()
          .catchError((e) => debugPrint('loadUnlocked: $e')),
      _loadAdWatchCounts().catchError((e) => debugPrint('loadAdCounts: $e')),
    ]);
    if (mounted) setState(() => isLoading = false);
  }

  Future<void> _loadAlreadyUnlocked() async {
    final ids = await _api.getAlreadyUnlockedVendorIds();
    if (!mounted) return;
    setState(() {
      for (final id in ids) {
        revealedVendors[id] = true;
      }
    });
  }

  Future<void> _loadAdWatchCounts() async {
    final counts = await _api.getUserAdViewCounts();
    if (!mounted) return;
    setState(() {
      counts.forEach((adId, count) => _adWatchCounts[adId] = count);
    });
  }

  Future<void> _loadStats() async {
    final result = await _api.getPlatformStats();
    if (!mounted) return;
    if (result['success'] == true) {
      setState(() {
        totalVendors = result['vendors'] ?? totalVendors;
        totalDistricts = result['districts'] ?? totalDistricts;
        totalServices = result['services'] ?? totalServices;
      });
    }
  }

  Future<void> _loadDistricts() async {
    try {
      final data = await _api.getDistricts();
      if (!mounted) return;
      setState(() => _districts = List<Map<String, dynamic>>.from(data));
    } catch (_) {
      if (!mounted) return;
      setState(() => _districts = [
        {'id': 'sr', 'name': 'Srinagar'},
        {'id': 'br', 'name': 'Baramulla'},
        {'id': 'an', 'name': 'Anantnag'},
        {'id': 'pl', 'name': 'Pulwama'},
        {'id': 'bd', 'name': 'Budgam'},
        {'id': 'bp', 'name': 'Bandipora'},
        {'id': 'kg', 'name': 'Kulgam'},
        {'id': 'kp', 'name': 'Kupwara'},
        {'id': 'gb', 'name': 'Ganderbal'},
        {'id': 'sh', 'name': 'Shopian'},
      ]);
    }
  }

  /// [keepSelection]: the same district's list is only being fetched, so the
  /// chosen locality stays chosen.
  Future<void> _loadLocalities(String districtId,
      {bool keepSelection = false}) async {
    if (!mounted) return;
    setState(() {
      isLoadingLocalities = true;
      _localities = [];
      if (!keepSelection) {
        selectedLocalityId = null;
        selectedLocalityName = null;
      }
    });
    try {
      final data = await _api.getLocalities(districtId);
      if (!mounted) return;
      setState(() => _localities = List<Map<String, dynamic>>.from(data));
    } catch (_) {
      if (!mounted) return;
      setState(() => _localities = []);
    } finally {
      if (mounted) setState(() => isLoadingLocalities = false);
    }
  }

  /// The catalog (or the plain list) of the last visit.
  Future<void> _restoreCachedCategories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _serviceCategories.isNotEmpty) return;
      final saved = prefs.getString(_catalogCacheKey);
      final catalog =
          saved == null ? null : CategoryCatalog.parse(jsonDecode(saved));
      if (catalog != null) {
        _showCatalog(catalog);
        return;
      }
      final raw = prefs.getString(_categoriesCacheKey);
      if (raw == null) return;
      final list = jsonDecode(raw);
      if (list is! List || list.isEmpty) return;
      setState(() {
        _serviceCategories = [
          for (final e in list)
            if (e is Map) Map<String, dynamic>.from(e),
        ];
        _categoriesGaveUp = false;
      });
    } catch (_) {}
  }

  void _showCatalog(CategoryCatalog catalog) => setState(() {
        _catalog = catalog;
        _serviceCategories = catalog.categories;
        _categoriesGaveUp = false;
      });

  /// Keeps [data] on the phone under [key], in place of what is under [instead].
  Future<void> _saveCachedCategories(String key, Object data,
      {required String instead}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(data));
      await prefs.remove(instead);
    } catch (_) {}
  }

  /// Asks for the services. One request at a time: asking again while one is
  /// under way (a pull just after coming back) waits for that one.
  Future<void> _loadServiceCategories() => _categoriesLoad ??=
      _fetchServiceCategories().whenComplete(() => _categoriesLoad = null);

  /// A quiet look for newer services: what is on screen stays until they come.
  void _refreshServiceCategories() {
    _loadServiceCategories()
        .catchError((e) => debugPrint('loadServiceCategories: $e'));
  }

  Future<void> _fetchServiceCategories() async {
    try {
      // The backend's catalog: groups, names and photos in one call. Not waited
      // for for ever: after a few seconds without an answer the page shows the
      // built-in list instead of the placeholder.
      var tooSlow = false;
      final answer = await _api.getServiceCategoryCatalog().timeout(
        const Duration(seconds: 6),
        onTimeout: () {
          tooSlow = true;
          return null;
        },
      );
      if (!mounted) return;
      final catalog = CategoryCatalog.parse(answer);
      if (catalog != null) {
        _showCatalog(catalog);
        _saveCachedCategories(_catalogCacheKey, catalog.raw,
            instead: _categoriesCacheKey);
        return;
      }
      // No catalog (an error, or a backend without it): the plain category list,
      // which the app groups itself. (Not after a time-out: no second wait.)
      final data = tooSlow
          ? <Map<String, dynamic>>[]
          : await _api
              .getServiceCategories()
              .timeout(const Duration(seconds: 6), onTimeout: () => []);
      if (!mounted) return;
      if (data.isEmpty) {
        // Nothing came back (no internet): keep the list on screen, if any.
        setState(() => _categoriesGaveUp = _serviceCategories.isEmpty);
        return;
      }
      setState(() {
        _catalog = null;
        _serviceCategories = List<Map<String, dynamic>>.from(data);
        _categoriesGaveUp = false;
      });
      _saveCachedCategories(_categoriesCacheKey, _serviceCategories,
          instead: _catalogCacheKey);
    } catch (_) {
      if (!mounted || _serviceCategories.isNotEmpty) return;
      setState(() => _serviceCategories = [
        {'slug': 'plumber', 'name': 'Plumbing'},
        {'slug': 'electrician', 'name': 'Electrical'},
        {'slug': 'carpenter', 'name': 'Carpentry'},
        {'slug': 'cleaner', 'name': 'Cleaning'},
        {'slug': 'catering', 'name': 'Catering'},
        {'slug': 'painter', 'name': 'Painting'},
        {'slug': 'appliance_repair', 'name': 'Appliance Repair'},
        {'slug': 'pest_control', 'name': 'Pest Control'},
        {'slug': 'interior_designer', 'name': 'Interior Design'},
        {'slug': 'developer', 'name': 'Web Development'},
        {'slug': 'home_tutor', 'name': 'Tutoring'},
        {'slug': 'photography', 'name': 'Photography'},
        {'slug': 'mechanic', 'name': 'Mechanic'},
        {'slug': 'car_rental', 'name': 'Car Rental'},
        {'slug': 'tailor', 'name': 'Tailoring'},
      ]);
    }
  }

  Future<void> _loadUserCredits() async {
    final credits = await context.read<LiveSync>().refreshCredits();
    if (!mounted) return;
    setState(() => userCredits = credits ?? userCredits);
  }

  Future<void> _loadAds() async {
    final ads = await _api.getAvailableAds();
    if (!mounted) return;
    setState(() {
      _availableAds = ads.isNotEmpty
          ? ads
          : [
        {
          'id': '1',
          'title': 'TUM SXR',
          'description': 'Watch and earn credits',
          'url': 'https://www.youtube.com/watch?v=ERswg3P_test',
          'credits_reward': 2,
          'max_views_per_user': 1,
          'is_active': true
        },
        {
          'id': '2',
          'title': 'Konnect Kashmir',
          'description': 'Discover local services',
          'url': 'https://youtu.be/JGI42037uwQ?si=yNIwqOi5test',
          'credits_reward': 1,
          'max_views_per_user': 3,
          'is_active': true
        },
      ];
    });
  }

  Future<void> _loadVendors() async {
    if (!mounted) return;
    final reqId = ++_vendorReq;
    final reqQuery = searchQuery;
    _analyticsTimer?.cancel(); // a newer search replaces the one waiting to be counted
    if (_listIsHidden) {
      // Nothing on screen lists providers, so none are asked for. What was
      // loaded before is for other filters now.
      _vendorsStale = true;
      setState(() {
        vendors = [];
        _vendorTotal = null;
        _hasMore = false;
        _loadingMore = false;
        _refreshingVendors = false;
        _vendorsError = null;
        _resultsFor = '';
      });
      return;
    }
    _vendorsStale = false;
    setState(() => _refreshingVendors = true);
    try {
      await _fetchVendors(reqId);
      if (mounted && reqId == _vendorReq) {
        _vendorsError = null;
        _scheduleSearchAnalytics(reqId, reqQuery);
      }
    } catch (e) {
      // Keep the old list, but show "No internet / Retry" instead of silently
      // pretending there are no providers.
      if (mounted && reqId == _vendorReq) _vendorsError = e.toString();
    } finally {
      if (mounted && reqId == _vendorReq) {
        setState(() {
          _refreshingVendors = false;
          _resultsFor = reqQuery;
        });
      }
    }
  }

  // ── Search analytics ───────────────────────────────────────────────────────
  Timer? _analyticsTimer;
  String? _lastTrackedSearch;

  /// Counts a text search once its results are on screen. It waits a moment so
  /// that "pl" -> "plumber" is recorded as one search, not two, and it skips a
  /// repeat of the search that was just recorded (a refresh, a re-list after the
  /// location check...). Clearing the box makes the same search countable again.
  void _scheduleSearchAnalytics(int reqId, String query) {
    _analyticsTimer?.cancel();
    if (query.trim().length < 2) {
      _lastTrackedSearch = null;
      return;
    }
    _analyticsTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted || reqId != _vendorReq || searchQuery != query) return;
      final filters = <String, dynamic>{
        if (verifiedOnly) 'verifiedOnly': true,
        if (_favoritesOnly) 'savedOnly': true,
        if (_sort != 'newest') 'sort': _sort,
      };
      final category = selectedServiceSlug ?? selectedBrowseCategory;
      final key = [
        query,
        category,
        selectedDistrictName,
        selectedLocalityName,
        for (final e in filters.entries) '${e.key}=${e.value}',
      ].join('|');
      if (key == _lastTrackedSearch) return;
      _lastTrackedSearch = key;
      AnalyticsService.trackSearch(
        token: context.read<AuthProvider>().accessToken,
        query: query,
        resultsCount: _vendorTotal ?? vendors.length,
        category: category,
        district: selectedDistrictName,
        location: selectedLocalityName,
        filters: filters,
      );
      AppAnalytics.instance.search(
        category: category,
        results: _vendorTotal ?? vendors.length,
        hasText: query.trim().isNotEmpty,
      );
    });
  }

  String get _vendorOrder => switch (_sort) {
        'experience' => 'experience_years.desc.nullslast',
        'price_low' => 'min_price.asc.nullslast',
        _ => 'created_at.desc',
      };

  /// One page of providers. Every page uses the same filters (search, district
  /// - which may come from the customer location -, category...), so the
  /// pages always belong together.
  Future<List<Map<String, dynamic>>> _vendorPage(int offset,
      {void Function(int total)? onTotal}) async {
    final page = await _api.getVendors(
      search: searchQuery,
      districtId: selectedDistrictId,
      localityId: selectedLocalityId,
      // On a service's own screen it is always that service, by its id.
      serviceSlug: widget.category?.slug ??
          selectedServiceSlug ??
          selectedBrowseCategory,
      verifiedOnly: verifiedOnly,
      limit: _pageSize,
      offset: offset,
      throwOnError: true,
      order: _vendorOrder,
      ids: _favoritesOnly ? _favorites.toList() : null,
      onTotal: onTotal,
    );
    _prefetchCategories(page); // in the background; the page does not wait
    return page;
  }

  /// The categories of the businesses in [page], asked for in one request so a
  /// business's details can show them the moment it opens.
  final Map<String, List<String>> _categorySlugsById = {};
  void _prefetchCategories(List<Map<String, dynamic>> page) {
    final ids = [
      for (final v in page)
        if (!_categorySlugsById.containsKey(v['id'].toString())) v['id'].toString(),
    ];
    if (ids.isEmpty) return;
    _api.fetchVendorCategorySlugs(ids).then(
          (found) => _categorySlugsById.addAll(found),
          onError: (Object _) {}, // the details screen asks for them itself then
        );
  }

  /// The next page, requested when the customer scrolls near the end.
  Future<void> _loadMoreVendors() async {
    if (_loadingMore || !_hasMore || isLoading || _refreshingVendors) return;
    final retryAt = _moreRetryAt;
    if (retryAt != null && DateTime.now().isBefore(retryAt)) return;
    final reqId = _vendorReq;
    setState(() => _loadingMore = true);
    try {
      int? total;
      final page = await _vendorPage(_nextOffset, onTotal: (t) => total = t);
      if (!mounted || reqId != _vendorReq) return; // filters changed meanwhile
      final have = vendors.map((v) => v['id'].toString()).toSet();
      final fresh =
          page.where((v) => !have.contains(v['id'].toString())).toList();
      final t = total;
      setState(() {
        vendors = [...vendors, ...fresh];
        _nextOffset += page.length;
        if (t != null) _vendorTotal = t;
        _hasMore = page.length >= _pageSize && (t == null || _nextOffset < t);
      });
    } catch (_) {
      // Try again on a later scroll, not in a tight loop.
      _moreRetryAt = DateTime.now().add(const Duration(seconds: 4));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _fetchVendors(int reqId) async {
    if (!mounted) return;
    int? total;
    final apiVendors = await _vendorPage(0, onTotal: (t) => total = t);

    if (!mounted || reqId != _vendorReq) return;
    final t = total;
    setState(() {
      _vendorTotal = t;
      _nextOffset = apiVendors.length;
      _hasMore = apiVendors.length >= _pageSize && (t == null || _nextOffset < t);
      _loadingMore = false;
      _moreRetryAt = null;
      vendors = apiVendors;
    });
  }

  List<Map<String, dynamic>> get _watchableAds =>
      _availableAds.where((ad) {
        if (ad['is_active'] != true) return false;
        final adId = ad['id'];
        final maxViews = ad['max_views_per_user'] as int? ?? 1;
        return (_adWatchCounts[adId] ?? 0) < maxViews;
      }).toList();

  bool get _hasWatchableAds => _watchableAds.isNotEmpty;

  int _adCredits(Map<String, dynamic> ad) =>
      ad['credits_reward'] as int? ?? 1;
  int _adMaxViews(Map<String, dynamic> ad) =>
      ad['max_views_per_user'] as int? ?? 1;

  Future<void> _watchAdForCredits(Map<String, dynamic> ad) async {
    final adId = ad['id'];
    final int credits = _adCredits(ad);

    final bool? claimed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdWatchDialog(ad: ad),
    );
    if (claimed != true) return;

    final result = await _api.claimAdCredits(adId.toString());
    if (result['success'] == false) {
      if (mounted) {
        showAppSnack(context,
            (result['error'] ?? context.l10n.couldntAddCredits).toString(),
            type: SnackType.error);
      }
      return;
    }
    final int newBalance =
        result['newBalance'] as int? ?? (userCredits + credits);

    if (!mounted) return;
    setState(() {
      _adWatchCounts[adId] = (_adWatchCounts[adId] ?? 0) + 1;
      userCredits = newBalance;
    });
    _syncBalance(newBalance);

    showAppSnack(context,
        context.l10n.creditsEarnedBalance(credits, newBalance),
        type: SnackType.success);
  }

  Future<void> _showWatchAdSheet() async {
    final watchable = _watchableAds;
    final cs = Theme.of(context).colorScheme;
    if (watchable.isEmpty) {
      showAppSnack(context, context.l10n.snackNoAds, type: SnackType.success);
      return;
    }
    await showAppSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [

            Row(children: [
              Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(AppRadius.sm)),
                  child: const Icon(Icons.play_circle_outline,
                      color: AppColors.warning, size: 26)),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.l10n.watchAdsTitle,
                            style: TextStyle(
                                color: cs.onSurface,
                                fontSize: AppText.heading,
                                fontWeight: FontWeight.bold)),
                        Text(context.l10n.watchAdsSubtitle,
                            style: TextStyle(
                                color: cs.mutedInk,
                                fontSize: AppText.secondary)),
                      ])),
              GestureDetector(
                  onTap: () => Navigator.pop(ctx),
                  child:
                  Icon(Icons.close, color: cs.mutedInk)),
            ]),
            const SizedBox(height: 16),
            ...watchable.map((ad) {
              final adId = ad['id'];
              final int watched = _adWatchCounts[adId] ?? 0;
              final int maxViews = _adMaxViews(ad);
              final int remaining = maxViews - watched;
              final int credits = _adCredits(ad);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: cs.onSurface.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                        color: AppColors.warning.withOpacity(0.25))),
                child: Row(children: [
                  Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(AppRadius.sm)),
                      child: const Icon(Icons.play_arrow,
                          color: Colors.white, size: 22)),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ad['title'] as String? ?? '',
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontWeight: FontWeight.bold,
                                    fontSize: AppText.body)),
                            const SizedBox(height: 4),
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                    color: AppColors.warning.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(
                                        color:
                                        AppColors.warning.withOpacity(0.4))),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.toll_outlined,
                                          color: AppColors.warning, size: 13),
                                      const SizedBox(width: 3),
                                      Text(
                                          context.l10n.plusCredits(credits),
                                          style: const TextStyle(
                                              color: AppColors.warning,
                                              fontSize: AppText.caption,
                                              fontWeight: FontWeight.bold)),
                                    ]),
                              ),
                              const SizedBox(width: 8),
                              Text(context.l10n.adsLeft(remaining),
                                  style: TextStyle(
                                      color: cs.mutedInk,
                                      fontSize: AppText.caption)),
                            ]),
                          ])),
                  ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _watchAdForCredits(ad);
                    },
                    style: AppButtons.primary,
                    child: Text(context.l10n.watchBtn,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: AppText.body)),
                  ),
                ]),
              );
            }),
          ]),
        ),
      ));
  }

  // ── Navigation ──────────────────────────────────────────────
  void _handleNavTap(int index) {
    switch (index) {
      case 0:
        setState(() => _selectedNavIndex = 0);
        break;
      case 1:
        setState(() => _selectedNavIndex = 1);
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const DashboardScreen()))
            .then((_) {
          _loadUserCredits();
          if (mounted) setState(() => _selectedNavIndex = 0);
        });
        break;
      case 2:
        setState(() => _selectedNavIndex = 2);
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const VendorDashboardScreen()));
        break;
      case 3:
      // ── Navigate to the new ProfileScreen ──
        setState(() => _selectedNavIndex = 3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProfileScreen()),
        ).then((_) {
          _loadUserCredits();
          if (mounted) setState(() => _selectedNavIndex = 0);
        });
        break;
    }
  }

  // ── Bottom nav ──────────────────────────────────────────────
  Widget _buildBottomNavBar() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final double navHeight =
    MediaQuery.of(context).textScaleFactor > 1.2 ? 84 : 72;
    final Color activeColor = cs.primary;
    final Color inactiveColor = cs.mutedInk;

    final List<_NavItem> items = [
      _NavItem(
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: 'Home'),
      _NavItem(
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          label: 'Dashboard'),
      _NavItem(
          icon: Icons.store_outlined,
          activeIcon: Icons.store_rounded,
          label: 'Register'),
      _NavItem(
          icon: Icons.person_outline,
          activeIcon: Icons.person_rounded,
          label: 'Profile'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.baseBg(theme),
        border:
        Border(top: BorderSide(color: cs.cardLine)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: navHeight,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = _selectedNavIndex == index;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _handleNavTap(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: isSelected ? 28 : 0,
                        height: 3,
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? activeColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Icon(
                        isSelected ? item.activeIcon : item.icon,
                        color: isSelected ? activeColor : inactiveColor,
                        size: isSelected ? 26 : 24,
                      ),
                      const SizedBox(height: 3),
                      Text(item.label,
                          style: TextStyle(
                            color:
                            isSelected ? activeColor : inactiveColor,
                            fontSize: AppText.caption,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w400,
                          )),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ── Small helpers used by the redesigned UI ────────────────────────────────
  static double? _asNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  /// Indian-style digit grouping: 123456 -> 1,23,456
  static String _fmtMoney(double v) {
    final s = v.round().toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last3';
  }

  String? _priceLabel(dynamic vendor) {
    final lo = _asNum(vendor['min_price']);
    final hi = _asNum(vendor['max_price']);
    if ((lo ?? 0) <= 0 && (hi ?? 0) <= 0) return null;
    if (lo != null && hi != null && lo > 0 && hi > 0 && lo != hi) {
      return '₹${_fmtMoney(lo)} – ${_fmtMoney(hi)}';
    }
    return '₹${_fmtMoney(((lo ?? 0) > 0 ? lo : hi)!)}';
  }

  // ── Favorites (saved locally on the device) ────────────────────────────────
  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() =>
        _favorites = (prefs.getStringList('favorite_vendors') ?? []).toSet());
  }

  Future<void> _toggleFavorite(dynamic id) async {
    final key = id.toString();
    setState(() {
      if (!_favorites.remove(key)) _favorites.add(key);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_vendors', _favorites.toList());
  }

  // ── Search ─────────────────────────────────────────────────────────────────
  // Nothing is sent for 1-2 characters, typing is debounced, and the same text
  // in another letter case is not searched again (see SearchGate).
  void _onSearchChanged(String v) {
    if (_search.changed(v)) searchQuery = _search.current;
    setState(() {});
  }

  // ── Filters / sort ─────────────────────────────────────────────────────────
  int get _activeFilterCount =>
      (selectedDistrictId != null ? 1 : 0) +
      (selectedLocalityId != null ? 1 : 0) +
      (verifiedOnly ? 1 : 0) +
      (_favoritesOnly ? 1 : 0);

  /// Something the customer can clear. On a service's own screen the service
  /// itself is not one of them.
  bool get _hasAnyFilter =>
      _activeFilterCount > 0 ||
      searchQuery.isNotEmpty ||
      (widget.category == null && selectedBrowseCategory != null) ||
      selectedServiceSlug != null;

  void _clearAllFilters() {
    _areaOptOut = true;
    _search.reset();
    _searchController.clear();
    setState(() {
      searchQuery = '';
      selectedDistrictId = null;
      selectedDistrictName = null;
      selectedLocalityId = null;
      selectedLocalityName = null;
      selectedServiceSlug = null;
      selectedServiceName = null;
      // A service's own screen stays that service's.
      selectedBrowseCategory = widget.category?.slug;
      verifiedOnly = false;
      _favoritesOnly = false;
      _localities = [];
    });
    _loadVendors();
  }

  List<dynamic> get _displayVendors {
    var list = List<dynamic>.from(vendors);
    if (_favoritesOnly) {
      list = list.where((v) => _favorites.contains(v['id'].toString())).toList();
    }
    // The backend already sorted and paged the list.
    return list;
  }

  String _sortLabel() {
    switch (_sort) {
      case 'experience':
        return context.l10n.sortExperienced;
      case 'price_low':
        return 'Price: low to high';
      default:
        return context.l10n.sortNewest;
    }
  }

  Future<void> _showFilterSheet() async {
    String? dId = selectedDistrictId;
    String? lId = selectedLocalityId;
    final origDistrict = selectedDistrictId;
    final origLocality = selectedLocalityId;
    final origLocalityName = selectedLocalityName;
    bool ver = verifiedOnly;
    bool fav = _favoritesOnly;
    String sort = _sort;

    if (dId != null && _localities.isEmpty) {
      _loadLocalities(dId).then((_) {
        // _loadLocalities clears the selected locality; put it back.
        if (!mounted) return;
        setState(() {
          selectedLocalityId = origLocality;
          selectedLocalityName = origLocalityName;
        });
      });
    }

    final applied = await showAppSheet<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final cs = Theme.of(ctx).colorScheme;
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

        final districtValue =
            _districts.any((d) => d['id']?.toString() == dId) ? dId : null;
        final localityValue =
            _localities.any((l) => l['id']?.toString() == lId) ? lId : null;

        Widget label(String t) => Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Text(t,
                  style: TextStyle(
                      fontSize: AppText.secondary,
                      fontWeight: FontWeight.w600,
                      color: cs.mutedInk)),
            );

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(context.l10n.filters,
                        style: TextStyle(
                            fontSize: AppText.title, fontWeight: FontWeight.w800)),
                  ),
                  TextButton(
                    onPressed: () => setSheet(() {
                      dId = null;
                      lId = null;
                      ver = false;
                      fav = false;
                      sort = 'newest';
                    }),
                    child: Text(context.l10n.reset),
                  ),
                ]),
                label(context.l10n.district),
                DropdownButtonFormField<String?>(
                  key: ValueKey('district-$districtValue'),
                  initialValue: districtValue,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.location_city_outlined),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                        value: null, child: Text(context.l10n.allDistricts)),
                    ..._districts.map((d) => DropdownMenuItem<String?>(
                          value: d['id']?.toString(),
                          child: Text(d['name']?.toString() ?? '',
                              overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (val) async {
                    setSheet(() {
                      dId = val;
                      lId = null;
                    });
                    if (val != null) {
                      await _loadLocalities(val);
                    } else {
                      setState(() => _localities = []);
                    }
                    if (ctx.mounted) setSheet(() {});
                  },
                ),
                label(context.l10n.locality),
                DropdownButtonFormField<String?>(
                  key: ValueKey('locality-$dId-$localityValue-${_localities.length}'),
                  initialValue: localityValue,
                  isExpanded: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.place_outlined),
                    hintText: dId == null
                        ? context.l10n.selectDistrictFirst
                        : (isLoadingLocalities
                            ? context.l10n.loading
                            : context.l10n.allLocalities),
                  ),
                  items: dId == null
                      ? <DropdownMenuItem<String?>>[]
                      : [
                          DropdownMenuItem<String?>(
                              value: null, child: Text(context.l10n.allLocalities)),
                          ..._localities.map((l) => DropdownMenuItem<String?>(
                                value: l['id']?.toString(),
                                child: Text(l['name']?.toString() ?? '',
                                    overflow: TextOverflow.ellipsis),
                              )),
                        ],
                  onChanged: dId == null
                      ? null
                      : (val) => setSheet(() => lId = val),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: ver,
                  onChanged: (v) => setSheet(() => ver = v),
                  title: Text(context.l10n.verifiedProvidersOnly),
                  secondary: Icon(Icons.verified_outlined,
                      color: context.softBrand),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fav,
                  onChanged: (v) => setSheet(() => fav = v),
                  title: Text(context.l10n.savedProvidersOnly),
                  secondary: Icon(Icons.favorite_border_rounded,
                      color: context.softBrand),
                ),
                label(context.l10n.sortBy),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final o in [
                    ['newest', context.l10n.sortNewest],
                    ['experience', context.l10n.sortExperienced],
                    ['price_low', 'Price: low to high'],
                  ])
                    ChoiceChip(
                      label: Text(o[1]),
                      selected: sort == o[0],
                      onSelected: (_) => setSheet(() => sort = o[0]),
                    ),
                ]),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(context.l10n.showResults),
                ),
              ],
            ),
          ),
        );
      }));

    if (!mounted) return;

    if (applied != true) {
      // Dismissed without applying: restore the previous locality list/selection.
      if (origDistrict != null) {
        await _loadLocalities(origDistrict);
        if (!mounted) return;
        setState(() {
          selectedLocalityId = origLocality;
          selectedLocalityName = origLocalityName;
        });
      } else {
        setState(() => _localities = []);
      }
      return;
    }

    String? nameOf(List<Map<String, dynamic>> list, String? id) {
      if (id == null) return null;
      for (final e in list) {
        if (e['id']?.toString() == id) return e['name']?.toString();
      }
      return null;
    }

    if (dId == null) _areaOptOut = true;
    setState(() {
      selectedDistrictId = dId;
      selectedDistrictName = nameOf(_districts, dId);
      selectedLocalityId = lId;
      selectedLocalityName = nameOf(_localities, lId);
      verifiedOnly = ver;
      _favoritesOnly = fav;
      _sort = sort;
    });
    _loadVendors();
  }

  /// Records a Call / WhatsApp tap as a lead for that vendor. Runs in the
  /// background, so the call or chat opens without waiting for it.
  void _trackContact(String? vendorId, String action) {
    if (vendorId == null) return;
    AppAnalytics.instance.contactBusiness(action, vendorId);
    _api.trackCallClick(vendorId, action);
  }

  Future<void> _openWhatsApp(String phone, {String? vendorId}) async {
    _trackContact(vendorId, 'whatsapp');
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final number = digits.length == 10 ? '91$digits' : digits;
    try {
      await launchUrl(Uri.parse('https://wa.me/$number'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, context.l10n.couldntOpenWhatsapp, type: SnackType.info);
    }
  }

  // ── The business details screen (see business_details/) ──────────────────
  //
  // Opening a card shows a screen of its own. Unlocking, credits, calls, reviews
  // and reports stay here, so the card and the details screen can never disagree;
  // the details screen asks for them through BusinessDetailsHost.

  final ValueNotifier<int> _detailsTick = ValueNotifier<int>(0);

  /// Whatever changes here (a contact unlocked, the credits, the sign-in) is also
  /// told to an open details screen, which shows the same state.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _detailsTick.value++;
  }

  /// A card was tapped: show that business.
  Future<void> _openDetails(dynamic vendor) => Navigator.of(context).push(
        businessDetailsRoute(
          host: this,
          vendor: Map<String, dynamic>.from(vendor as Map),
        ),
      );

  @override
  BusinessDetailsSource get source =>
      CachedCategoriesSource(ApiBusinessDetailsSource(_api), _categorySlugsById);
  @override
  Listenable get changes => _detailsTick;
  @override
  bool get isSignedIn => context.read<AuthProvider>().isAuthenticated;
  @override
  int get credits => userCredits;
  @override
  bool isUnlocked(String id) => revealedVendors[id] == true;
  @override
  bool isUnlocking(String id) => _isRevealingVendor[id] == true;
  @override
  String phoneOf(String id, Map<String, dynamic> vendor) =>
      (_revealedPhones[id] ?? vendor['phone'] ?? '').toString();
  @override
  void resolvePhone(String id) {
    if (_phoneRequested.add(id)) _resolveUnlockedPhone(id);
  }

  /// The loaded category with this slug, if there is one.
  Map<String, dynamic>? _categoryRow(String slug) {
    for (final s in _serviceCategories) {
      if ((s['slug']?.toString() ?? s['id']?.toString()) == slug) return s;
    }
    return null;
  }

  @override
  String categoryLabel(BuildContext context, String slug) {
    final row = _categoryRow(slug);
    return categoryName(context, slug, row?['name']?.toString() ?? slug,
        data: row);
  }
  @override
  Future<void> unlock(Map<String, dynamic> vendor) => _revealContact(vendor);
  @override
  void signIn() => Navigator.pushNamed(context, '/login');
  @override
  Future<void> call(String phone, String id) => _dialNumber(phone, vendorId: id);
  @override
  Future<void> whatsApp(String phone, String id) =>
      _openWhatsApp(phone, vendorId: id);
  @override
  Future<void> openMap(Uri uri) => _openInMap(uri);
  @override
  Widget reviewForm(String id) => _buildReviewSection(id);
  @override
  void report(Map<String, dynamic> vendor) => _showReportDialog(vendor);

  /// [hint]: what the empty box says; the usual search words when null.
  Widget _searchPill({String? hint}) {
    final cs = Theme.of(context).colorScheme;
    final colors = ProviderListColors.of(cs);
    const none = InputBorder.none;
    final hasText = _searchController.text.isNotEmpty;

    return Container(
      height: 48,
      padding: EdgeInsets.fromLTRB(18, 0, hasText ? 7 : 18, 0),
      decoration: LiftedBoxDecoration(
        color: colors.searchFill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.cardBorder),
        lift: cs.cardShadow,
      ),
      child: Row(children: [
        Icon(Icons.search_rounded, color: cs.iconSoft),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocus,
            textInputAction: TextInputAction.search,
            onChanged: (val) {
              setState(() {});
              // _onSearchChanged already debounces before hitting the API.
              _onSearchChanged(val);
            },
            onSubmitted: (val) {
              FocusScope.of(context).unfocus();
              _onSearchChanged(val);
            },
            style: TextStyle(color: cs.onSurface, fontSize: AppText.body),
            decoration: InputDecoration(
              hintText: hint ?? context.l10n.searchVendors,
              hintStyle: TextStyle(color: cs.mutedInk),
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: none,
              enabledBorder: none,
              focusedBorder: none,
            ),
          ),
        ),
        if (hasText)
          IconButton(
            icon: Icon(Icons.close_rounded, color: cs.mutedInk, size: 22),
            onPressed: () {
              _searchController.clear();
              setState(() {});
              _onSearchChanged('');
            },
          ),
      ]),
    );
  }

  Widget _buildDistrictChip() {
    return Wrap(spacing: 10, runSpacing: 10, children: [
      _filterChip(Icons.location_city_outlined,
          selectedDistrictName ?? context.l10n.allDistricts, selectedDistrictId != null,
          _showDistrictSheet),
      _filterChip(
          Icons.place_outlined,
          selectedLocalityName ?? context.l10n.allLocalities,
          selectedLocalityId != null,
          _showLocalitySheet),
    ]);
  }

  Widget _filterChip(
      IconData icon, String label, bool active, VoidCallback onTap) {
    final colors = ProviderListColors.of(Theme.of(context).colorScheme);
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: colors.filterFill(active),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.filterLine(active)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: colors.filterIcon(active)),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    fontSize: AppText.body,
                    fontWeight: FontWeight.w600,
                    color: colors.filterText(active))),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: colors.filterIcon(active)),
          ]),
        ),
      ),
    );
  }

  Future<void> _showDistrictSheet() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        Widget option(String name, bool selected, Map<String, dynamic>? value) =>
            ListTile(
              leading: Icon(Icons.location_city_outlined,
                  color: selected ? context.brand : null),
              title: Text(name,
                  style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? context.brand : cs.onSurface)),
              trailing: selected
                  ? Icon(Icons.check_rounded, color: context.brand)
                  : null,
              onTap: () => Navigator.pop(ctx, value ?? <String, dynamic>{}),
            );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Text(context.l10n.filterByDistrict,
                      style:
                          TextStyle(fontSize: AppText.heading, fontWeight: FontWeight.w800)),
                ),
                option(context.l10n.allDistricts, selectedDistrictId == null, null),
                for (final d in _districts)
                  option(d['name']?.toString() ?? '',
                      selectedDistrictId == d['id']?.toString(), d),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    // "All districts" is the customer's own choice: location must not undo it.
    if (picked['id'] == null) _areaOptOut = true;
    setState(() {
      selectedDistrictId = picked['id']?.toString();
      selectedDistrictName = picked['name']?.toString();
      selectedLocalityId = null;
      selectedLocalityName = null;
      _localities = [];
    });
    _loadVendors();
    if (selectedDistrictId != null) _loadLocalities(selectedDistrictId!);
  }

  Future<void> _showLocalitySheet() async {
    if (selectedDistrictId == null) {
      showAppSnack(context, context.l10n.selectDistrictFirst, type: SnackType.info);
      return;
    }
    if (_localities.isEmpty && !isLoadingLocalities) {
      await _loadLocalities(selectedDistrictId!, keepSelection: true);
      if (!mounted) return;
    }
    final picked = await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        Widget option(String name, bool selected, Map<String, dynamic>? value) =>
            ListTile(
              leading: Icon(Icons.place_outlined,
                  color: selected ? context.brand : null),
              title: Text(name,
                  style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? context.brand : cs.onSurface)),
              trailing: selected
                  ? Icon(Icons.check_rounded, color: context.brand)
                  : null,
              onTap: () => Navigator.pop(ctx, value ?? <String, dynamic>{}),
            );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Text(context.l10n.localitiesIn(selectedDistrictName ?? ''),
                      style: const TextStyle(
                          fontSize: AppText.heading, fontWeight: FontWeight.w800)),
                ),
                option(context.l10n.allLocalities, selectedLocalityId == null, null),
                for (final l in _localities)
                  option(l['name']?.toString() ?? '',
                      selectedLocalityId == l['id']?.toString(), l),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      selectedLocalityId = picked['id']?.toString();
      selectedLocalityName = picked['name']?.toString();
    });
    _loadVendors();
  }

  // (The cards are sized for the width the grid really has.)
  Widget _buildCategoriesGrid() =>
      LayoutBuilder(builder: (_, box) => _categoriesIn(box.maxWidth));

  Widget _categoriesIn(double width) {
    final cs = Theme.of(context).colorScheme;

    // Until the groups are known (from the server, or saved from the last visit)
    // there is a quiet placeholder: showing the services first and moving them
    // into their groups a moment later would make the page jump.
    if (_serviceCategories.isEmpty && !_categoriesGaveUp) {
      final layout = _gridLayoutFor(width, const []);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: context.l10n.ourServices),
          const SizedBox(height: 18),
          GridView.builder(
            gridDelegate: _gridDelegate(layout),
            // As tall as its tiles: it takes no padding from its surroundings.
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _collapsedRows * layout.columns,
            itemBuilder: (_, __) =>
                Skeleton(height: layout.cardHeight, radius: AppRadius.sm),
          ),
        ],
      );
    }

    // No groups are known (offline, nothing saved): the built-in list, as one
    // plain list.
    final bool grouped = _serviceCategories.isNotEmpty;

    // Sized for the names of all the services, not only those on screen, so
    // that "Show all" does not change the size of the cards.
    final List<dynamic> all =
        grouped ? _serviceCategories : CategoryMeta.allCategories;
    final layout = _gridLayoutFor(width, [
      for (final c in all)
        categoryName(
            context,
            (c['slug'] ?? c['id'])?.toString(),
            c['name']?.toString() ?? 'Service',
            data: c as Map),
    ]);

    // The services in their groups (Featured, Home & Repair, Health &
    // Education...). Collapsed, only the first rows are shown; "Show all" opens
    // every group. Featured is always shown, whatever is collapsed.
    final limit = _showAllCategories ? null : _collapsedRows * layout.columns;
    final catalog = _catalog;
    final sections = catalog == null
        ? _sectionsOfPlainList(grouped, limit)
        : [
            // The backend's own groups, names and order.
            for (final g in catalog.shown(limit: limit))
              (title: catalogGroupName(context, g), items: g.categories),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.l10n.ourServices,
          actionLabel: _showAllCategories ? context.l10n.showLess : context.l10n.showAll,
          onAction: () =>
              setState(() => _showAllCategories = !_showAllCategories),
        ),
        // Every section is its heading and its tiles, nothing else: its height
        // follows the number of rows it has. Sections are the same distance
        // apart, and the heading the same distance from its tiles, in all of them.
        for (final (i, g) in sections.indexed) ...[
          // (Flush with the cards' edge and the "Our services" title.)
          Padding(
            padding: EdgeInsets.fromLTRB(
                0,
                !grouped ? 8 : (i == 0 ? _firstSectionGap : _sectionGap),
                0,
                _headingGap),
            child: !grouped
                ? const SizedBox.shrink()
                : Text(
              g.title,
              style: TextStyle(
                fontSize: AppText.body,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
          GridView.builder(
            gridDelegate: _gridDelegate(layout),
            // As tall as its rows: it takes no padding from its surroundings.
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: g.items.length,
            itemBuilder: (_, i) => _serviceTile(g.items[i]),
          ),
        ],
      ],
    );
  }

  /// The groups when the backend's catalog is not at hand: the app's own, filled
  /// from the plain category list, or from the built-in one when not [grouped].
  List<({String title, List<Map<String, dynamic>> items})> _sectionsOfPlainList(
      bool grouped, int? limit) {
    final List<dynamic> sourceList = grouped
        ? _serviceCategories
        : CategoryMeta.allCategories;

    final cats = <Map<String, dynamic>>[
      for (final (i, e) in sourceList.indexed)
        {
          'slug': e['slug']?.toString() ?? e['id']?.toString() ?? '',
          'name': e['name']?.toString() ?? 'Service',
          'name_hi': e['name_hi']?.toString(),
          'name_ur': e['name_ur']?.toString(),
          'image_url': e['image_url']?.toString(),
          // Pinned by an admin (e.g. Instagram Shops): shown first, under Featured.
          'pinned': e['is_pinned'] == true,
          // The admin's choices, from the database (the same as the website's).
          'group_key': e['group_key']?.toString(),
          // (The built-in list has no order of its own: it keeps the order it is in.)
          'order': grouped ? ((e['display_order'] as num?)?.toInt() ?? 0) : i,
        }
    ];

    return [
      for (final g in CategoryGroups.group<Map<String, dynamic>>(
        cats,
        groupKeyOf: (c) => c['group_key'] as String?,
        pinned: (c) => c['pinned'] == true,
        orderOf: (c) => c['order'] as int,
        nameOf: (c) => c['name'].toString(),
        limit: limit,
      ))
        (title: categoryGroupName(context, g.group), items: g.items),
    ];
  }

  /// How many rows of services the collapsed Home view shows (before "Show
  /// all"): whole rows, however many columns there are.
  static const int _collapsedRows = 2;

  Object? _gridLayoutKey;
  CategoryGridLayout? _gridLayout;

  /// After a hot reload the grid is measured afresh: its rules may have changed.
  @override
  void reassemble() {
    super.reassemble();
    _gridLayoutKey = null;
  }

  /// The grid's layout for [width] and [names]. Worked out again only when
  /// something it depends on has changed (measuring every name takes a moment).
  CategoryGridLayout _gridLayoutFor(double width, List<String> names) {
    // The names' style as it is really drawn: what a card's text inherits, and
    // the phone's bold text setting.
    final theme = Theme.of(context);
    var style = (theme.textTheme.bodyMedium ?? const TextStyle())
        .merge(_serviceNameStyle(theme.colorScheme));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    final key = (width, style, scaler, locale, names.join('\n'));
    if (key != _gridLayoutKey) {
      _gridLayoutKey = key;
      _gridLayout = CategoryGridLayout.fit(
        width: width,
        names: names,
        style: style,
        textScaler: scaler,
        textDirection: Directionality.of(context),
        locale: locale,
        textHeightBehavior: DefaultTextHeightBehavior.maybeOf(context),
      );
    }
    return _gridLayout!;
  }

  SliverGridDelegate _gridDelegate(CategoryGridLayout layout) =>
      SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: layout.columns,
        mainAxisExtent: layout.cardHeight,
        mainAxisSpacing: CategoryGridLayout.spacing,
        crossAxisSpacing: CategoryGridLayout.spacing,
      );

  /// How a service's name is written on its card.
  TextStyle _serviceNameStyle(ColorScheme cs) => TextStyle(
      fontSize: AppText.caption,
      fontWeight: FontWeight.w600,
      height: 1.15,
      color: cs.bodyInk);

  /// The space between one group of services and the next (from its last row of
  /// tiles to the next group's name), and between a group's name and its tiles.
  static const double _sectionGap = 22;
  static const double _headingGap = 10;

  /// Above the first group's name: less by the room the "Our services" row has
  /// under its title (its button is taller than the title), so that the space
  /// seen above every group's name is the same.
  static const double _firstSectionGap = _sectionGap - 5;

  Widget _serviceTile(Map<String, dynamic> c) {
    final cs = Theme.of(context).colorScheme;
    final slug = c['slug']?.toString();
    final name = c['name']?.toString() ?? 'Service';

    final label = categoryName(context, slug, name, data: c);

    return CardLift(
      key: ValueKey('service-$slug'),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      // The photo and the name are read out as one thing to tap.
      child: MergeSemantics(
        // Clips the photo to the card's own rounded corners.
        child: Material(
          // The card's usual shade, but solid: the page's large leaf never
          // shows through behind a name.
          color: Color.alphaBlend(
              cs.surface, AppColors.baseBg(Theme.of(context))),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // The photo: the card's full width, from its top edge.
              AspectRatio(
                aspectRatio: 1 / CategoryGridLayout.photoHeightPerWidth,
                child: CategoryThumbnail(imageUrl: c['image_url']?.toString()),
              ),
              // The name, all of it, in the middle of the strip under the photo.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CategoryGridLayout.nameSidePadding),
                  child: Center(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: _serviceNameStyle(cs),
                    ),
                  ),
                ),
              ),
            ]),
            // Over the photo, so that a press shows on it too, and so does the
            // card's outline (which then takes no room from the photo).
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                // Opens that service's providers, by its id.
                onTap: slug == null || slug.isEmpty
                    ? null
                    : () => _openCategory(slug, name),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: cs.cardLine),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildHomeHero(AuthProvider auth) {
    final cs = Theme.of(context).colorScheme;
    final first = (auth.user?.name ?? '').trim().split(' ').first;
    final isSmall = MediaQuery.of(context).size.width < 360;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizeTransition(
            sizeFactor: ReverseAnimation(_searchFade),
            axisAlignment: -1,
            child: FadeTransition(
              opacity: ReverseAnimation(_searchFade),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
          MainTabHeader(
            credits: auth.isAuthenticated ? userCredits : null,
            onCreditsTap: _hasWatchableAds ? _showWatchAdSheet : null,
          ),
          const SizedBox(height: 12),
          // Where the customer is; until that is known, the greeting.
          Text(
              _userPlace != null
                  ? context.l10n.deliveringAround(_userPlace!)
                  : first.isNotEmpty
                      ? context.l10n.greeting(first)
                      : context.l10n.salam,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: AppText.body, color: cs.mutedInk)),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${context.l10n.heroLine1}\n'),
              TextSpan(
                  text: context.l10n.heroLine2,
                  style: TextStyle(color: context.brand)),
            ]),
            style: TextStyle(
              fontSize: isSmall ? 28 : 34,
              fontWeight: FontWeight.w800,
              height: 1.1,
              letterSpacing: -0.8,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          Row(children: [
            Expanded(child: _searchPill()),
            SizeTransition(
              axis: Axis.horizontal,
              sizeFactor: _searchFade,
              axisAlignment: -1,
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: TextButton(
                  onPressed: _exitSearch,
                  style: TextButton.styleFrom(
                    foregroundColor: context.brand,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(context.l10n.cancel,
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: AppText.body)),
                ),
              ),
            ),
          ]),
          // District / locality filters stay available while searching too.
          const SizedBox(height: 10),
          _buildDistrictChip(),
          if (!_searchActive && _searchController.text.isEmpty) ...[
            ListenableBuilder(
              listenable: _homeBanners,
              builder: (_, __) => _homeBanners.banners.isEmpty
                  // With no banner, no room is kept for one.
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: HomeBannerCarousel(
                        banners: _homeBanners.banners,
                        onTapFor: _bannerTap,
                        onFailed: _homeBanners.drop,
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            _buildCategoriesGrid(),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ── Home, under the services ───────────────────────────────────────────────

  /// Under the hero (which ends with the services) on the Home tab: how the app
  /// works. Providers are on each service's own screen.
  List<Widget> _buildHomeSections() => [
        const SizedBox(height: 16),
        _buildGettingStarted(),
      ];

  // ── The quick choices over a list of providers ─────────────────────────────

  /// Quick choices over the filters and the order the list already has.
  void _setQuickFilter({required bool verified, required String sort}) {
    if (verified == verifiedOnly && sort == _sort) return;
    setState(() {
      verifiedOnly = verified;
      _sort = sort;
    });
    _loadVendors();
  }

  Widget _buildQuickFilters() {
    final cs = Theme.of(context).colorScheme;
    final colors = ProviderListColors.of(cs);

    Widget chip(String id, String label, bool selected, VoidCallback onTap) {
      final radius = BorderRadius.circular(999);
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: colors.quickFill(selected),
            borderRadius: radius,
            child: InkWell(
              key: ValueKey('provider-filter-$id'),
              onTap: onTap,
              borderRadius: radius,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: colors.quickLine(selected)),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontSize: AppText.secondary,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? Colors.white
                            : cs.bodyInk)),
              ),
            ),
          ),
        ),
      );
    }

    final experienced = _sort == 'experience';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip('all', context.l10n.categoryAll, !verifiedOnly && _sort == 'newest',
            () => _setQuickFilter(verified: false, sort: 'newest')),
        chip('verified', context.l10n.detailsVerified, verifiedOnly,
            () => _setQuickFilter(verified: !verifiedOnly, sort: _sort)),
        chip(
            'experienced',
            context.l10n.sortExperienced,
            experienced,
            () => _setQuickFilter(
                verified: verifiedOnly,
                sort: experienced ? 'newest' : 'experience')),
      ]),
    );
  }

  /// How the app works, in three steps.
  Widget _buildGettingStarted() {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;

    Widget step(IconData icon, String title, String hint) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  // (the dark theme's own surface hardly shows on this panel)
                  color: cs.brightness == Brightness.dark
                      ? context.brand.withValues(alpha: 0.18)
                      : AppColors.solid(cs),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: context.softBrand, size: 22),
              ),
              const SizedBox(height: 8),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: AppText.secondary,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface)),
              const SizedBox(height: 2),
              Text(hint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: AppText.caption,
                      height: 1.25,
                      color: cs.mutedInk)),
            ]),
          ),
        );

    return Container(
      key: const ValueKey('home-getting-started'),
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
      decoration: BoxDecoration(
        color: context.brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(l.gettingStartedTitle,
              style: TextStyle(
                  fontSize: AppText.heading,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface)),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          step(Icons.search_rounded, l.stepDiscover, l.stepDiscoverHint),
          step(Icons.fact_check_outlined, l.stepCompare, l.stepCompareHint),
          step(Icons.call_rounded, l.stepConnect, l.stepConnectHint),
        ]),
      ]),
    );
  }

  // Home-tab search mode: blank until the user types, then only matching vendors.
  List<Widget> _buildSearchModeResults() {
    final typed = _searchController.text.trim();
    final hasFilter = selectedDistrictId != null || selectedLocalityId != null;
    // Blank until the user types or picks a district/locality.
    if (typed.isEmpty && !hasFilter) return const [];
    // 1-2 characters are not searched. Say so, rather than leave results of an
    // older search on screen as if they matched what is typed now.
    final short = SearchGate.tooShort(typed);
    if (short && !hasFilter) return [_searchHint()];
    final ready = SearchGate.same(_resultsFor, searchQuery) && !_refreshingVendors;
    if (_vendorsError != null && !_refreshingVendors) {
      return [ErrorRetry.fromError(_vendorsError, onRetry: _loadVendors)];
    }
    if (!ready) {
      return [
        Padding(
          padding: EdgeInsets.only(top: 64),
          child: Center(
              child: SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                      strokeWidth: 3.2, color: context.brand))),
        ),
      ];
    }
    return [
      if (short) _searchHint(),
      const SizedBox(height: 16),
      _buildVendorCount(),
      const SizedBox(height: 4),
      ..._vendorListChildren(),
    ];
  }

  /// "Enter at least 3 characters to search".
  Widget _searchHint() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 40, bottom: 8),
      child: Center(
        child: Text(
          context.l10n.searchMinChars,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppText.body,
            color: cs.mutedInk,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final hPad = width > 600 ? width * 0.12 : 16.0;

    if (widget.category != null) return _buildCategoryScreen(auth, hPad);
    final isHomeTab = _isHomeTab;

    final page = Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          if (!isHomeTab) ...[
            _buildAppBar(auth),
            _buildSearchAndFilters(),
          ],
          Expanded(
            child: Stack(children: [
            RefreshIndicator(
              onRefresh: () => _loadData(quiet: true),
              color: context.brand,
              child: ListView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                // Just enough under the last card to scroll it clear of the
                // floating bottom bar (the list itself runs behind the bar).
                padding: EdgeInsets.fromLTRB(
                    hPad, 0, hPad, FloatingNavBar.bottomClearance(context)),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (isHomeTab) _buildHomeHero(auth),
                  if (isHomeTab && _searchActive)
                    ..._buildSearchModeResults()
                  else if (isHomeTab)
                    ..._buildHomeSections()
                  else ...[
                  _buildActiveFilters(),
                  const SizedBox(height: 6),
                  _buildVendorCount(),
                  const SizedBox(height: 4),
                  ..._vendorListChildren(),
                  ],
                ],
              ),
            ),
            if (isHomeTab && !_searchActive) _buildStickyBar(hPad),
          ]),
          ),
        ]),
      ),
    );
    // On Home the photographs are the picture: the page's leaf steps back.
    return isHomeTab ? FadedLeaf(fade: homeLeafFade, child: page) : page;
  }

  /// One service's own list: Back and its name at the top and a search that
  /// stays put; then the area, the quick choices and its providers.
  Widget _buildCategoryScreen(AuthProvider auth, double hPad) {
    final cs = Theme.of(context).colorScheme;
    final title = _categoryLabel(widget.category!.slug);
    final listed = !isLoading && _vendorsError == null
        ? _displayVendors.length
        : 0;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(child: _creditsOrSignIn(auth)),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 8),
            child: _searchPill(hint: context.l10n.categorySearchHint(title)),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadData(quiet: true),
              color: context.brand,
              child: ListView(
                key: const ValueKey('category-list'),
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                    hPad, 2, hPad, MediaQuery.paddingOf(context).bottom + 16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (SearchGate.tooShort(_searchController.text.trim()))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(context.l10n.searchMinChars,
                          style: TextStyle(
                              fontSize: AppText.caption, color: cs.mutedInk)),
                    ),
                  _buildDistrictChip(),
                  const SizedBox(height: 10),
                  _buildQuickFilters(),
                  const SizedBox(height: 14),
                  // (With nothing to count, the list says why instead.)
                  if (isLoading || listed > 0) ...[
                    _buildVendorCount(),
                    const SizedBox(height: 8),
                  ],
                  ..._vendorListChildren(),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  /// The balance (a tap offers an ad, when there is one), or the way to sign in.
  Widget _creditsOrSignIn(AuthProvider auth) {
    if (!auth.isAuthenticated) {
      return FilledButton.tonal(
        onPressed: () => Navigator.pushNamed(context, '/login'),
        style: AppButtons.compact(AppButtons.secondaryOf(context)),
        child: Text(context.l10n.signIn),
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: _hasWatchableAds ? _showWatchAdSheet : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: context.brand.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.stars_rounded, size: 18, color: context.brand),
          const SizedBox(width: 6),
          Text(context.l10n.creditsCount(userCredits),
              style: TextStyle(
                  color: context.brand,
                  fontSize: AppText.secondary,
                  fontWeight: FontWeight.w700)),
          if (_hasWatchableAds) ...[
            const SizedBox(width: 6),
            Icon(Icons.play_circle_outline, size: 16, color: context.brand),
          ],
        ]),
      ),
    );
  }

  Widget _buildAppBar(AuthProvider auth) {
    final cs = Theme.of(context).colorScheme;
    final first = (auth.user?.name ?? '').trim().split(' ').first;
    final trailing = _creditsOrSignIn(auth);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Row(children: [
        if (Navigator.canPop(context))
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.maybePop(context),
          )
        else
          const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.findServices,
                  style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w800)),
              if (auth.isAuthenticated && first.isNotEmpty)
                Text(context.l10n.hiName(first),
                    style: TextStyle(
                        fontSize: AppText.caption,
                        color: cs.mutedInk)),
            ],
          ),
        ),
        trailing,
      ]),
    );
  }

  Widget _buildBrowseByService() {
    final cs = Theme.of(context).colorScheme;

    if (_serviceCategories.isEmpty) {
      if (!isLoading) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 5,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, __) =>
                const Skeleton(width: 90, height: 38, radius: 999),
          ),
        ),
      );
    }

    final chips = <Map<String, dynamic>>[
      {'slug': 'all', 'name': 'All'},
      ..._serviceCategories,
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 3),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final chip = chips[index];
          final slug =
              chip['slug'] as String? ?? chip['id']?.toString() ?? 'default';
          final name = chip['name'] as String? ?? 'Service';
          final isAll = slug == 'all';
          final meta = isAll
              ? null
              : CategoryMeta.of(
                  slug,
                  name: name,
                  iconName: chip['icon']?.toString() ?? chip['icon_name']?.toString(),
                  colorHex: chip['color']?.toString() ?? chip['color_hex']?.toString(),
                );
          final isSelected = isAll
              ? selectedBrowseCategory == null
              : selectedBrowseCategory == slug;

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedBrowseCategory = isAll ? null : slug;
                selectedServiceSlug = null;
                selectedServiceName = null;
              });
              _loadVendors();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary
                      : cs.cardLine,
                ),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(
                  isAll ? Icons.grid_view_rounded : meta!.icon,
                  size: 17,
                  color: isSelected
                      ? Colors.white
                      : (isAll
                          ? cs.iconFaint
                          : meta!.color),
                ),
                const SizedBox(width: 6),
                Text(name,
                    style: TextStyle(
                      fontSize: AppText.secondary,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : cs.bodyInk,
                    )),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    final cs = Theme.of(context).colorScheme;
    final count = _activeFilterCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            style: TextStyle(color: cs.onSurface),
            decoration: InputDecoration(
              hintText: context.l10n.searchByNameOrService,
              hintStyle: TextStyle(color: cs.mutedInk),
              helperText: SearchGate.tooShort(_searchController.text)
                  ? context.l10n.searchMinChars
                  : null,
              prefixIcon: Icon(Icons.search,
                  color: cs.iconSoft),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Stack(clipBehavior: Clip.none, children: [
          Material(
            color: cs.onSurface.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: _showFilterSheet,
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border:
                      Border.all(color: cs.cardLine),
                ),
                child: const Icon(Icons.tune_rounded),
              ),
            ),
          ),
          if (count > 0)
            Positioned(
              right: -4,
              top: -4,
              child: CircleAvatar(
                radius: 9,
                backgroundColor: AppColors.accent,
                child: Text('$count',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppText.caption,
                        fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      ]),
    );
  }

  /// The data's own (English) name of a service, from the loaded list or the
  /// built-in one.
  String _categoryDataName(String slug) {
    final source = _serviceCategories.isNotEmpty
        ? _serviceCategories
        : CategoryMeta.allCategories;
    for (final e in source) {
      if (e['slug']?.toString() == slug) return e['name']?.toString() ?? slug;
    }
    return slug;
  }

  /// A service's name in the current app language.
  String _categoryLabel(String slug) => categoryName(
      context, slug, _categoryDataName(slug),
      data: _categoryRow(slug));

  /// What narrows the "Find services" list, each with a cross to take it away.
  Widget _buildActiveFilters() {
    final chips = <Widget>[
      if (selectedDistrictName != null)
        _buildFilterChip(selectedDistrictName!, Icons.location_city_outlined,
            () {
          setState(() {
            selectedDistrictId = null;
            selectedDistrictName = null;
            selectedLocalityId = null;
            selectedLocalityName = null;
            _localities = [];
          });
          _loadVendors();
        }),
      if (selectedLocalityName != null)
        _buildFilterChip(selectedLocalityName!, Icons.place_outlined, () {
          setState(() {
            selectedLocalityId = null;
            selectedLocalityName = null;
          });
          _loadVendors();
        }),
      // A service the screen was opened with: a cross clears it.
      if (selectedBrowseCategory != null)
        _buildFilterChip(
            _categoryLabel(selectedBrowseCategory!),
            CategoryMeta.of(selectedBrowseCategory!,
                    name: _categoryDataName(selectedBrowseCategory!))
                .icon, () {
          setState(() => selectedBrowseCategory = null);
          _loadVendors();
        }),
      if (verifiedOnly)
        _buildFilterChip(context.l10n.filterVerifiedOnly, Icons.verified_outlined, () {
          setState(() => verifiedOnly = false);
          _loadVendors();
        }),
      if (_favoritesOnly)
        _buildFilterChip(context.l10n.filterSaved, Icons.favorite_border_rounded, () {
          setState(() => _favoritesOnly = false);
          _loadVendors();
        }),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: chips),
      ),
    );
  }

  Widget _buildFilterChip(
      String label, IconData icon, VoidCallback onRemove) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: context.brand.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.brand.withValues(alpha: 0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: context.brand, size: 15),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                color: context.brand,
                fontSize: AppText.secondary,
                fontWeight: FontWeight.w600)),
        const SizedBox(width: 4),
        InkWell(
          onTap: onRemove,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: EdgeInsets.all(3),
            child: Icon(Icons.close, color: context.brand, size: 15),
          ),
        ),
      ]),
    );
  }

  Widget _buildVendorCount() {
    // The real number from the backend (all pages), not just what is loaded.
    final n = _favoritesOnly
        ? _displayVendors.length
        : (_vendorTotal ?? _displayVendors.length);

    return Row(children: [
      Expanded(
        child: Text(
          isLoading ? context.l10n.findingProviders : context.l10n.providerCount(n),
          style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700),
        ),
      ),
    ]);
  }

  /// The providers on their way: shimmering cards laid out as the real ones
  /// will be, one under another.
  Widget _buildLoadingCards() {
    return Semantics(
      label: context.l10n.findingProviders,
      child: const ExcludeSemantics(
        child: Column(children: [
          ProviderCardSkeleton(),
          SizedBox(height: 10),
          ProviderCardSkeleton(),
          SizedBox(height: 10),
          ProviderCardSkeleton(),
        ]),
      ),
    );
  }

  // Loading rule: first load -> shimmering cards; refreshes (filter / category /
  // search changes) are quiet: the current list just dims slightly until the new
  // one arrives. Failures show a full "No internet / Retry" state.
  Widget _buildVendorsList() {
    final state = isLoading
        ? 'loading'
        : (_vendorsError != null ? 'error' : 'list');
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, if (current != null) current],
      ),
      child: KeyedSubtree(
        key: ValueKey(state),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: (_refreshingVendors && state == 'list') ? 0.5 : 1.0,
          child: _vendorsListBody(state),
        ),
      ),
    );
  }

  Widget _vendorsListBody(String state) {
    final cs = Theme.of(context).colorScheme;

    if (state == 'loading') return _buildLoadingCards();

    if (state == 'error') {
      return ErrorRetry.fromError(_vendorsError, onRetry: _loadVendors);
    }

    final list = _displayVendors;

    if (list.isEmpty) {
      final category = widget.category;
      // A service's own screen with nothing narrowing it: nobody is listed yet.
      final noneYet = category != null && !_hasAnyFilter;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        child: Column(children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: context.brand.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.search_off_rounded,
                size: 40, color: context.softBrand),
          ),
          const SizedBox(height: 18),
          Text(
              noneYet
                  ? context.l10n
                      .categoryEmptyTitle(_categoryLabel(category.slug))
                  : context.l10n.noProvidersFound,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppText.heading, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            noneYet
                ? context.l10n.categoryEmptyHint
                : _favoritesOnly
                    ? context.l10n.noSavedProviders
                    : context.l10n.tryDifferentSearch,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: cs.mutedInk, height: 1.4),
          ),
          if (_hasAnyFilter) ...[
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: _clearAllFilters,
              style: AppButtons.secondaryOf(context),
              child: Text(context.l10n.clearAllFilters),
            ),
          ],
        ]),
      );
    }

    return Column(children: [
      for (final v in list) _buildVendorCard(v),
    ]);
  }

  /// The provider cards as separate list children, so only the ones on screen
  /// are built however long infinite scroll makes the list. Loading, error and
  /// empty states are still drawn by [_buildVendorsList].
  List<Widget> _vendorListChildren() {
    final ready = !isLoading && _vendorsError == null;
    final list = ready ? _displayVendors : const <dynamic>[];
    if (list.isEmpty) return [_buildVendorsList()];
    return [
      for (final v in list)
        AnimatedOpacity(
          key: ValueKey(v['id']),
          duration: const Duration(milliseconds: 200),
          opacity: _refreshingVendors ? 0.5 : 1.0,
          child: _buildVendorCard(v),
        ),
      if (_loadingMore) const ProviderCardSkeleton(),
    ];
  }

  Widget _buildVendorCard(dynamic vendor) {
    final cs = Theme.of(context).colorScheme;
    final auth = context.read<AuthProvider>();
    final isLoggedIn = auth.isAuthenticated;
    final vendorId = vendor['id'];
    final String name = (vendor['business_name'] ?? 'Vendor').toString();
    final String slug = vendor['service_type']?.toString() ?? '';
    final meta = CategoryMeta.of(slug, name: vendor['service_type']?.toString());
    final localityDisplay = vendor['localities'] is Map
        ? vendor['localities']['name']?.toString() ?? ''
        : vendor['locality']?.toString() ?? '';
    final String serviceTypeDisplay = categoryLabel(context, slug);

    final logoUrl = vendor['logo_url']?.toString();
    final isRevealed = revealedVendors[vendorId] == true;
    final phone =
        (_revealedPhones[vendorId] ?? vendor['phone'] ?? '').toString();
    if (isRevealed && phone.isEmpty && isLoggedIn &&
        _phoneRequested.add(vendorId.toString())) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _resolveUnlockedPhone(vendorId));
    }
    final isFav = _favorites.contains(vendorId.toString());
    final price = _priceLabel(vendor);
    final exp = _asNum(vendor['experience_years']);
    final homeService = vendor['provides_home_service'] == true;
    final onlinePay = vendor['accepts_online_payment'] == true;

    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();
    final initialsWidget = Center(
      child: Text(initials,
          style: TextStyle(
              color: meta.inkOn(cs.brightness),
              fontSize: AppText.heading,
              fontWeight: FontWeight.w800)),
    );
    Widget tag(IconData icon, String text) =>
        AppChip(text, icon: icon, compact: true, tone: ChipTone.mint);
    final tags = <Widget>[
      if (price != null) tag(Icons.currency_rupee_rounded, price.substring(1)),
      if (exp != null && exp > 0)
        tag(Icons.work_outline_rounded, context.l10n.yrs(exp.round().toString())),
      if (homeService) tag(Icons.home_outlined, context.l10n.homeVisit),
      if (onlinePay) tag(Icons.account_balance_wallet_outlined, context.l10n.onlinePay),
    ];

    // Unlocked: call and WhatsApp are plain icons, the same as the leads in My
    // Business. Locked: the unlock (or sign-in) button.
    Widget action;
    if (_isRevealingVendor[vendorId] == true) {
      action = SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: context.brand));
    } else if (!isLoggedIn) {
      action = _buildSignInButton();
    } else if (isRevealed) {
      action = Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          onPressed: () => _dialNumber(phone, vendorId: vendorId?.toString()),
          tooltip: context.l10n.call,
          icon: Icon(Icons.call_rounded,
              color: context.brand, size: 22),
        ),
        IconButton(
          onPressed: () => _openWhatsApp(phone, vendorId: vendorId?.toString()),
          tooltip: context.l10n.whatsapp,
          icon: const FaIcon(FontAwesomeIcons.whatsapp,
              color: Color(0xFF25D366), size: 25),
        ),
      ]);
    } else {
      action = _buildRevealButton(vendor);
    }

    // The address is only for sharing (once the contact is unlocked). Showing it
    // and opening it in Google Maps is on the business's own page.
    final addressText =
        MapLink.split((vendor['address'] ?? '').toString()).text;

    // What is shared. The address and number only once this contact is unlocked
    // (a locked contact costs credits, so sharing must not give it away).
    final shareData = BusinessShareData(
      id: vendorId,
      name: name,
      category: serviceTypeDisplay,
      locality: localityDisplay,
      address: isRevealed ? addressText : '',
      phone: isRevealed ? phone : '',
    );

    final colors = ProviderListColors.of(cs);
    final muted = colors.secondaryInk;

    return GestureDetector(
      // The whole card opens the business. Its buttons (call, WhatsApp, share,
      // unlock, "See more"...) take their own taps first.
      behavior: HitTestBehavior.opaque,
      onTap: () => _openDetails(vendor),
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      // The same mint gradient on every card (see providerCardDecoration).
      decoration: providerCardDecoration(cs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header: avatar, name, then service, place and "See more" along one
        // line. What does not fit moves to the next line, so nothing is cut off.
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Semantics(
          button: true,
          label: name,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => _openDetails(vendor),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Tooltip(
                message: serviceTypeDisplay,
                child: Container(
                  width: 48,
                  height: 48,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: meta.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: (logoUrl != null && logoUrl.isNotEmpty)
                      ? Image.network(logoUrl,
                          fit: BoxFit.cover,
                          cacheWidth: 140,
                          cacheHeight: 140,
                          errorBuilder: (_, __, ___) => initialsWidget)
                      : initialsWidget,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: AppText.heading,
                                height: 1.25,
                                fontWeight: FontWeight.w700)),
                      ),
                      if (vendor['is_verified'] == true) ...[
                        const SizedBox(width: 5),
                        const Icon(Icons.verified,
                            color: Color(0xFF378ADD), size: 18),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    if (serviceTypeDisplay.isNotEmpty ||
                        localityDisplay.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Flexible(
                            child: _providerMetaRow(
                              category: serviceTypeDisplay,
                              locality: localityDisplay,
                              colors: colors,
                              labelColor: cs.brightness == Brightness.dark
                                  ? cs.onSurface
                                  : Colors.black,
                              iconColor: cs.brightness == Brightness.dark
                                  ? cs.onSurface
                                  : ProviderListColors.forest,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ]),
          ),
        )),
        ShareBusinessButton(data: shareData),
        ]),
        // Price, experience and services as small, quiet chips.
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...tags,
              if (homeService || onlinePay)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(context.l10n.seeMore,
                      style: TextStyle(
                          fontSize: AppText.secondary,
                          color: colors.seeMore,
                          fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Divider(color: cs.cardLine, height: 1),
        const SizedBox(height: 8),
        // Contact: the label and number stacked, the action on the right. (The
        // address, "Show in map", reviews and reporting are on the business's
        // own page, which the card opens.)
        _contactRow(
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isRevealed ? context.l10n.unlocked : context.l10n.contact,
                  style: TextStyle(fontSize: AppText.caption, color: muted)),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  isRevealed ? '+91 $phone' : '+91 ${_maskPhone(phone)}',
                  style: TextStyle(
                    fontSize: AppText.body,
                    fontWeight: isRevealed ? FontWeight.w600 : FontWeight.w400,
                    letterSpacing: 0.3,
                    color: isRevealed
                        ? cs.onSurface
                        : cs.mutedInk,
                  ),
                ),
              ),
            ],
          ),
          action,
        ),
      ]),
    ));
  }

  Widget _providerMetaRow({
    required String category,
    required String locality,
    required ProviderListColors colors,
    required Color labelColor,
    required Color iconColor,
  }) {
    final hasCategory = category.isNotEmpty;
    final hasLocality = locality.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.chipFill,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(children: [
        if (hasCategory) ...[
          Icon(Icons.home_work_outlined, size: 16, color: iconColor),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              category,
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
            style: TextStyle(
              fontSize: AppText.secondary,
              fontWeight: FontWeight.w500,
              color: labelColor,
            ),
            ),
          ),
        ],
        if (hasCategory && hasLocality) ...[
          const SizedBox(width: 10),
          Container(width: 1, height: 18, color: iconColor.withValues(alpha: 0.35)),
          const SizedBox(width: 10),
        ],
        if (hasLocality) ...[
          Icon(Icons.location_on_outlined, size: 16, color: iconColor),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              locality,
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
            style: TextStyle(
              fontSize: AppText.secondary,
              fontWeight: FontWeight.w500,
              color: labelColor,
            ),
            ),
          ),
        ],
      ]),
    );
  }

  /// The number on the left and the action on the right. Where a long button
  /// does not fit beside the number (a narrow card, large text) it moves under
  /// it instead of overflowing.
  Widget _contactRow(Widget number, Widget action) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [number, action],
      ),
    );
  }

  Widget _buildSignInButton() => FilledButton.tonalIcon(
        onPressed: () => Navigator.pushNamed(context, '/login'),
        style: AppButtons.compact(AppButtons.secondaryOf(context)),
        icon: const Icon(Icons.lock_outline, size: 17),
        label: Text(context.l10n.signInToUnlock,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppText.secondary)),
      );

  Widget _buildRevealButton(dynamic vendor) {
    final hasCredit = userCredits > 0;
    // One clear primary button with a lock icon; with no credit the label says
    // that an ad unlocks it.
    return ElevatedButton.icon(
      onPressed: () => _revealContact(vendor),
      // Deep forest green, white words (the size and shape are the button's).
      style: AppButtons.compact(AppButtons.withBg(
          AppButtons.primary,
          ProviderListColors.of(Theme.of(context).colorScheme).unlockFill)),
      icon: const Icon(Icons.lock_outline_rounded, size: 18),
      label: Text(hasCredit ? context.l10n.unlockContact : context.l10n.watchAdToUnlock,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppText.secondary)),
    );
  }

  String _maskPhone(String phone) {
    if (phone.length < 5) return '$phone••••';
    return '${phone.substring(0, 2)}•••• ${phone.substring(phone.length - 4)}';
  }

  Future<void> _dialNumber(String phone, {String? vendorId}) async {
    _trackContact(vendorId, 'call');
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final number = digits.length == 10 ? '+91$digits' : phone;
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
    if (!mounted) return;
    showAppSnack(context, context.l10n.callingPhone(phone), type: SnackType.info, duration: const Duration(seconds: 2));
  }

  Future<void> _openInMap(Uri uri) async {
    if (!await MapLink.open(uri) && mounted) {
      showAppSnack(context, context.l10n.couldntOpenMap, type: SnackType.info);
    }
  }

  Future<void> _revealContact(dynamic vendor) async {
    final vendorId = vendor['id'];
    if (_isRevealingVendor[vendorId] == true) return;
    if (revealedVendors[vendorId] == true) {
      _showContactSheet(
          vendor,
          _revealedPhones[vendorId] ??
              vendor['phone']?.toString() ??
              '');
      return;
    }
    if (userCredits > 0) {
      await _doUnlockContact(vendor);
      return;
    }
    final watchable = _watchableAds;
    if (watchable.isEmpty) {
      showAppSnack(context, context.l10n.snackNoCreditsNoAds, type: SnackType.success);
      return;
    }
    final ad = watchable.first;
    final adId = ad['id'];
    final int adCreditReward = _adCredits(ad);
    final bool? claimed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AdWatchDialog(ad: ad));
    if (claimed != true) return;

    final adResult = await _api.claimAdCredits(adId.toString());
    if (adResult['success'] == false) {
      if (mounted) {
        showAppSnack(context,
            (adResult['error'] ?? context.l10n.couldntAddCredits).toString(),
            type: SnackType.error);
      }
      return;
    }
    final int newAdBalance =
        adResult['newBalance'] as int? ?? (userCredits + adCreditReward);

    if (!mounted) return;
    setState(() {
      _adWatchCounts[adId] = (_adWatchCounts[adId] ?? 0) + 1;
      userCredits = newAdBalance;
    });
    _syncBalance(newAdBalance);

    showAppSnack(context, context.l10n.creditsEarned(adCreditReward),
        type: SnackType.success, duration: const Duration(seconds: 2));

    if (userCredits > 0) {
      await _doUnlockContact(vendor);
    } else {
      if (!mounted) return;
      showAppSnack(context, context.l10n.snackNotEnoughAfterAd, type: SnackType.success);
    }
  }

  /// A contact that is unlocked in the backend but whose number the list did
  /// not carry: ask the backend for it (an unlocked vendor is never charged
  /// again).
  Future<void> _resolveUnlockedPhone(dynamic vendorId) async {
    if (!mounted) return; // this runs after the frame; the screen may be gone
    try {
      final r = await _api.unlockVendorContact(vendorId.toString());
      final phone = r['phone']?.toString() ?? '';
      if (!mounted || phone.isEmpty) return;
      setState(() => _revealedPhones[vendorId] = phone);
    } catch (_) {}
  }

  /// The unlock call reported a failure, but the backend may still have
  /// recorded the unlock (the contact is then already the customer's, and is
  /// never charged again). Ask the backend before telling the customer
  /// anything, and always show the real balance.
  Future<void> _reconcileFailedUnlock(dynamic vendor, String? error,
      {bool network = false}) async {
    final vendorId = vendor['id'];
    bool unlocked = false;
    try {
      unlocked = await _api.isVendorAlreadyUnlocked(vendorId.toString());
    } catch (_) {}
    if (!mounted) return;
    final live = context.read<LiveSync>();
    live.refreshCredits(force: true);
    if (unlocked) {
      setState(() {
        revealedVendors[vendorId] = true;
        _isRevealingVendor[vendorId] = false;
      });
      live.transactionHappened();
      await _resolveUnlockedPhone(vendorId);
      if (!mounted) return;
      final phone =
          _revealedPhones[vendorId] ?? vendor['phone']?.toString() ?? '';
      if (phone.isNotEmpty) _showContactSheet(vendor, phone);
      return;
    }
    setState(() => _isRevealingVendor[vendorId] = false);
    showAppSnack(
        context,
        network
            ? context.l10n.snackNetworkError
            : (error ?? context.l10n.snackCouldNotUnlock),
        type: SnackType.error);
  }

  Future<void> _doUnlockContact(dynamic vendor) async {
    final vendorId = vendor['id'];
    setState(() => _isRevealingVendor[vendorId] = true);
    try {
      final result =
      await _api.unlockVendorContact(vendorId.toString());
      if (!mounted) return;

      if (result['alreadyUnlocked'] == true) {
        final phone = result['phone'] as String? ??
            vendor['phone']?.toString() ??
            '';
        setState(() {
          revealedVendors[vendorId] = true;
          if (phone.isNotEmpty) _revealedPhones[vendorId] = phone;
          _isRevealingVendor[vendorId] = false;
        });
        _showContactSheet(vendor, phone);
        return;
      }
      if (result['success'] == true || result['phone'] != null) {
        AppAnalytics.instance.unlockContact(vendorId);
        final phone = result['phone'] as String? ??
            vendor['phone']?.toString() ??
            '';
        final int? newBal = (result['newBalance'] as num?)?.toInt();
        setState(() {
          if (newBal != null) userCredits = newBal;
          revealedVendors[vendorId] = true;
          if (phone.isNotEmpty) _revealedPhones[vendorId] = phone;
          _isRevealingVendor[vendorId] = false;
        });
        if (newBal != null) {
          _syncBalance(newBal);
        } else {
          // The server did not report the balance: ask it, never guess.
          final live = context.read<LiveSync>();
          live.refreshCredits(force: true);
          live.transactionHappened();
        }
        _showContactSheet(vendor, phone);
      } else {
        await _reconcileFailedUnlock(vendor, result['error']?.toString());
      }
    } catch (e) {
      if (!mounted) return;
      await _reconcileFailedUnlock(vendor, null, network: true);
    }
  }

  void _showContactSheet(dynamic vendor, String phone) {
    HapticFeedback.lightImpact(); // gentle buzz when a contact is revealed
    final cs = Theme.of(context).colorScheme;
    final name = vendor['business_name'] ?? 'Vendor';
    final double phoneFontSize =
    MediaQuery.of(context).size.width < 360 ? 20 : 28;

    showAppSnack(context, context.l10n.contactUnlocked,
        type: SnackType.success, duration: const Duration(seconds: 2));

    showAppSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [

          Row(children: [
            Icon(Icons.phone_outlined,
                color: AppColors.warning, size: 28),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.contactDetails,
                          style: TextStyle(
                              color: cs.onSurface,
                              fontSize: AppText.title,
                              fontWeight: FontWeight.bold)),
                      Text(context.l10n.contactInfoFor(name.toString()),
                          style: TextStyle(
                              color: cs.mutedInk, fontSize: AppText.secondary),
                          overflow: TextOverflow.ellipsis),
                    ])),
            GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Icon(Icons.close,
                    color: cs.mutedInk)),
          ]),
          const SizedBox(height: 32),
          Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.15),
                  shape: BoxShape.circle),
              child: Icon(Icons.person_outline,
                  color: AppColors.warning, size: 40)),
          const SizedBox(height: 16),
          Text(name,
              style: TextStyle(
                  color: cs.onSurface,
                  fontSize: AppText.heading,
                  fontWeight: FontWeight.bold),
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          phone.isNotEmpty
              ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('+91  $phone',
                  style: TextStyle(
                      color: context.brand,
                      fontSize: phoneFontSize,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5)))
              : Text(context.l10n.phoneNotAvailable,
              style: TextStyle(
                  color: cs.mutedInk, fontSize: AppText.body)),
          const SizedBox(height: 28),
          if (phone.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _dialNumber(phone, vendorId: vendor['id']?.toString());
                },
                style: AppButtons.danger,
                icon: const Icon(Icons.phone_in_talk, size: 22),
                label: Text(context.l10n.callNow,
                    style: TextStyle(
                        fontSize: AppText.heading, fontWeight: FontWeight.bold)),
              ),
            ),
        ]),
      ));
  }

  Widget _buildReviewSection(dynamic vendorId) {
    final cs = Theme.of(context).colorScheme;
    reviewControllers.putIfAbsent(
        vendorId, () => TextEditingController());
    final rating = vendorRatings[vendorId] ?? 0;
    final controller = reviewControllers[vendorId]!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Leave a Review',
          style: TextStyle(
              color: cs.onSurface,
              fontSize: AppText.body,
              fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Row(children: [
        Text('Rate: ',
            style: TextStyle(color: cs.mutedInk)),
        ...List.generate(
            5,
                (i) => GestureDetector(
                onTap: () =>
                    setState(() => vendorRatings[vendorId] = i + 1),
                child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(
                        i < rating ? Icons.star : Icons.star_border,
                        color: i < rating
                            ? AppColors.warning
                            : cs.iconFaint,
                        size: 28))))
      ]),
      const SizedBox(height: 12),
      TextField(
        controller: controller,
        maxLines: 3,
        style: TextStyle(color: cs.onSurface),
        decoration: InputDecoration(
          hintText: 'Write your review (optional)...',
          hintStyle:
          TextStyle(color: cs.mutedInk),
          filled: true,
          fillColor: cs.onSurface.withOpacity(0.04),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(
                  color: cs.cardLine)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(
                  color: cs.cardLine)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
              borderSide: BorderSide(color: context.brand)),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () =>
                _submitReview(vendorId, rating, controller.text),
            style: AppButtons.primary,
            child: const Text('Submit Review',
                style: TextStyle(
                    fontSize: AppText.body, fontWeight: FontWeight.w600)),
          )),
    ]);
  }

  Future<void> _submitReview(
      dynamic vendorId, int rating, String text) async {
    if (rating == 0) {
      showAppSnack(context, 'Please select a star rating first.', type: SnackType.warning);
      return;
    }
    final result =
    await _api.submitReview(vendorId.toString(), rating, text);
    if (!mounted) return;
    if (result['success'] == true) {
      setState(() {
        vendorRatings.remove(vendorId);
        reviewControllers[vendorId]?.clear();
      });
      showAppSnack(context, 'Review submitted! It will be visible after admin approval.', type: SnackType.success, duration: const Duration(seconds: 3));
    } else {
      showAppSnack(context, result['error']?.toString() ??
              'Failed to submit review. Please try again.', type: SnackType.error);
    }
  }

  void _showReportDialog(dynamic vendor) {
    final cs = Theme.of(context).colorScheme;
    final vendorId = vendor['id'];
    reportControllers.putIfAbsent(
        vendorId, () => TextEditingController());
    selectedReportReason[vendorId] ??= null;
    final reasons = [
      'Misleading Information',
      'False Claims',
      'Spam or Promotional',
      'Inappropriate Behavior',
      'Suspected Fraud',
      'Other'
    ];

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final charCount = reportControllers[vendorId]!.text.length;
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 40),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Spacer(),
                        Expanded(
                            flex: 6,
                            child: Text(
                                'Report "${vendor['business_name'] ?? 'Vendor'}"',
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: AppText.heading,
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 2)),
                        Expanded(
                            child: Align(
                                alignment: Alignment.centerRight,
                                child: GestureDetector(
                                    onTap: () => Navigator.pop(ctx),
                                    child: Icon(Icons.close,
                                        color: cs.mutedInk,
                                        size: 22)))),
                      ]),
                  const SizedBox(height: 6),
                  Text(
                      'Help us maintain quality. Your report will be reviewed within 48 hours.',
                      style: TextStyle(
                          color: cs.mutedInk,
                          fontSize: AppText.secondary,
                          height: 1.5),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  Text("What's the issue?",
                      style: TextStyle(
                          color: cs.onSurface,
                          fontSize: AppText.body,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ...reasons.map((reason) {
                    final selected =
                        selectedReportReason[vendorId] == reason;
                    return GestureDetector(
                      onTap: () => setS(() =>
                      selectedReportReason[vendorId] = reason),
                      child: Padding(
                          padding:
                          const EdgeInsets.symmetric(vertical: 10),
                          child: Row(children: [
                            Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: selected
                                            ? context.brand
                                            : context.brand
                                            .withOpacity(0.5),
                                        width: 2)),
                                child: selected
                                    ? Center(
                                    child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration:
                                        BoxDecoration(
                                            color: context.brand,
                                            shape: BoxShape
                                                .circle)))
                                    : null),
                            const SizedBox(width: 14),
                            Text(reason,
                                style: TextStyle(
                                    color: cs.onSurface, fontSize: AppText.body)),
                          ])),
                    );
                  }),
                  const SizedBox(height: 20),
                  Text('Describe the issue *',
                      style: TextStyle(
                          color: cs.onSurface,
                          fontSize: AppText.body,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reportControllers[vendorId],
                    maxLines: 5,
                    maxLength: 1000,
                    style:
                    TextStyle(color: cs.onSurface, fontSize: AppText.body),
                    onChanged: (_) => setS(() {}),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText:
                      'Please provide details about the issue (minimum 20 characters)...',
                      hintStyle: TextStyle(
                          color: cs.mutedInk,
                          fontSize: AppText.secondary),
                      filled: true,
                      fillColor: cs.onSurface.withOpacity(0.04),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          borderSide: BorderSide(
                              color: context.brand)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          borderSide: BorderSide(
                              color: cs.cardLine)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius:
                          BorderRadius.all(Radius.circular(AppRadius.sm)),
                          borderSide: BorderSide(
                              color: context.brand, width: 2)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('$charCount/1000 characters',
                      style: TextStyle(
                          color: cs.mutedInk,
                          fontSize: AppText.caption)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: cs.onSurface.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(AppRadius.sm)),
                    child: RichText(
                        text: TextSpan(
                            style: TextStyle(
                                color: cs.mutedInk,
                                fontSize: AppText.caption,
                                height: 1.5),
                            children: [
                              TextSpan(
                                  text: 'Note: ',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color:
                                      cs.bodyInk)),
                              const TextSpan(
                                  text:
                                  'Filing false reports may result in account suspension. Reports are reviewed as per the Information Technology Act, 2000.'),
                            ])),
                  ),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: AppButtons.secondaryOf(context),
                          child: Text(context.l10n.cancel,
                              style: TextStyle(
                                  fontSize: AppText.body,
                                  fontWeight: FontWeight.bold,
                                  color: cs.onSurface)),
                        )),
                    const SizedBox(width: 12),
                    Expanded(
                        child: ElevatedButton(
                          onPressed: () => _submitReport(
                              ctx, vendorId, vendor['id']),
                          style: AppButtons.primary,
                          child: const Text('Submit Report',
                              style: TextStyle(
                                  fontSize: AppText.body,
                                  fontWeight: FontWeight.bold)),
                        )),
                  ]),
                ]),
          ));
      }),
    );
  }

  Future<void> _submitReport(
      BuildContext ctx, dynamic vendorId, rawVendorId) async {
    final reason = selectedReportReason[vendorId];
    final description =
        reportControllers[vendorId]?.text.trim() ?? '';
    if (reason == null) {
      showAppSnack(context, 'Please select a reason.', type: SnackType.warning);
      return;
    }
    if (description.length < 20) {
      showAppSnack(context, 'Please describe the issue (min 20 chars).', type: SnackType.warning);
      return;
    }
    Navigator.pop(ctx);
    final result = await _api.submitReport(
        rawVendorId.toString(), null, reason, description);
    if (!mounted) return;
    if (result['success'] == true) {
      setState(() {
        reportControllers[vendorId]?.clear();
        selectedReportReason[vendorId] = null;
      });
      showAppSnack(context, 'Report submitted! Our team will review it within 48 hours.', type: SnackType.success, duration: const Duration(seconds: 3));
    } else {
      showAppSnack(context, result['error']?.toString() ??
              'Failed to submit report. Please try again.', type: SnackType.error);
    }
  }



}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem(
      {required this.icon,
        required this.activeIcon,
        required this.label});
}
