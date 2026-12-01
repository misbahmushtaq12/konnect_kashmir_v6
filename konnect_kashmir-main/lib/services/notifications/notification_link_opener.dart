import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/l10n.dart';
import '../../screens/customer_screen.dart';
import '../../screens/main_shell.dart';
import '../../screens/provider_category.dart';
import '../../widgets/app_snack.dart';
import '../api_service.dart';
import '../app_links.dart';
import '../category_catalog.dart';
import '../home_banner.dart';
import '../notification_service.dart' show appNavigatorKey;
import 'notification_links.dart';

typedef FoundService = ({String slug, String name});
typedef FoundDistrict = ({String id, String name});

/// Opens what a tapped notification links to, once the app can: after the
/// opening animation has given way to the first screen, and (for the app's own
/// screens) once the signed-in main screen is there. A tap made before that
/// waits for it.
class NotificationLinkOpener {
  NotificationLinkOpener._();
  static NotificationLinkOpener instance = NotificationLinkOpener._();

  /// A fresh one, for a test.
  @visibleForTesting
  static NotificationLinkOpener reset() =>
      instance = NotificationLinkOpener._();

  /// Whether someone is signed in. Set by NotificationService.
  bool Function() signedIn = () => false;

  /// The service a link names, or null when the app has no such service.
  Future<FoundService?> Function(String key) findService = _findService;

  /// The district a service link's area names, or null.
  Future<FoundDistrict?> Function(String area) findDistrict = _findDistrict;

  LinkTarget? _waiting;
  bool _ready = false;

  /// What is still waiting to be opened.
  @visibleForTesting
  LinkTarget? get waiting => _waiting;

  /// The opening animation has given way to the app's first screen.
  void appIsReady() {
    _ready = true;
    _soon();
  }

  /// The app's main screen has appeared.
  void mainScreenShown() => _soon();

  /// Opens [target] now, or as soon as the app can. Only the latest tap waits.
  void open(LinkTarget target) {
    _waiting = target;
    _soon();
  }

  // After the frame: nothing can be opened while a screen is being built. (A
  // frame is asked for, because an idle screen would not draw one.)
  void _soon() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
    WidgetsBinding.instance.scheduleFrame();
  }

  void _run() {
    final target = _waiting;
    final navigator = appNavigatorKey.currentState;
    // Never during the opening animation: what it opens next would replace
    // whatever was put over it.
    if (target == null ||
        navigator == null ||
        !(_ready || MainShell.isShowing)) {
      return;
    }
    // A web page needs no account.
    if (target is LinkToBrowser) {
      _waiting = null;
      _browse(target.uri);
      return;
    }
    if (!MainShell.isShowing) {
      if (!signedIn()) {
        // Signed out, an account's own tab is not kept for whoever signs in
        // next. Anything else waits for the sign-in, as a shared business does.
        if (target
            case LinkToTab(tab: LinkTab.myBusiness || LinkTab.profile)) {
          _waiting = null;
        }
        return;
      }
      // Back to the main screen; this runs again when it appears.
      navigator.pushNamedAndRemoveUntil('/home', (route) => false);
      return;
    }
    _waiting = null;
    _go(navigator, target);
  }

  void _go(NavigatorState navigator, LinkTarget target) {
    switch (target) {
      case LinkToBrowser(:final uri):
        _browse(uri);
      case LinkToBusiness(:final id):
        // Home shows it, as it shows a shared business link.
        MainShell.tabRequest.value = MainShell.tabHome;
        AppLinks.businessRequest.value = id;
      case LinkToService():
        _openService(navigator, target);
      case LinkToPage(:final route):
        navigator.pushNamed(route);
      case LinkToTab(:final tab):
        // A tab is under whatever is open: close that first.
        navigator.popUntil((route) => route.isFirst);
        MainShell.tabRequest.value = switch (tab) {
          LinkTab.home => MainShell.tabHome,
          LinkTab.myBusiness => MainShell.tabMyBusiness,
          LinkTab.deen => MainShell.tabDeen,
          LinkTab.profile => MainShell.tabProfile,
        };
    }
  }

  Future<void> _openService(NavigatorState navigator, LinkToService to) async {
    final service = await findService(to.key);
    if (!navigator.mounted) return;
    if (service == null) {
      // Not a service the app has: the website's page, if the link was one.
      final website = to.website;
      if (website != null) await _browse(website);
      return;
    }
    final area = to.area;
    final district = area == null ? null : await findDistrict(area);
    if (!navigator.mounted) return;
    navigator.push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: ProviderCategory.routeName),
      builder: (_) => CustomerScreen(
        category: ProviderCategory(
          slug: service.slug,
          name: service.name,
          districtId: district?.id,
          districtName: district?.name,
          // A link that names an area decides it: the phone's location does not
          // pick another (an area the app does not know shows every area).
          areaCleared: area != null,
        ),
      ),
    ));
  }

  Future<void> _browse(Uri uri) async {
    var opened = false;
    try {
      opened = await BannerWebsite.openInBrowser(uri);
    } catch (_) {}
    final context = appNavigatorKey.currentContext;
    if (!opened && context != null && context.mounted) {
      showAppSnack(context, context.l10n.couldntOpenLink, type: SnackType.info);
    }
  }

  /// In the saved catalog first, then as the server lists them now.
  static Future<FoundService?> _findService(String key) async {
    FoundService? among(Iterable<Map<String, dynamic>> services) {
      for (final s in services) {
        final slug = s['slug']?.toString();
        if (slug != null && (slug == key || s['id']?.toString() == key)) {
          return (slug: slug, name: s['name']?.toString() ?? slug);
        }
      }
      return null;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(CategoryCatalog.savedKey);
      final found = among(saved == null
          ? const []
          : CategoryCatalog.parse(jsonDecode(saved))?.categories ?? const []);
      if (found != null) return found;
    } catch (_) {}
    final api = ApiService();
    const wait = Duration(seconds: 6);
    final catalog = CategoryCatalog.parse(await api
        .getServiceCategoryCatalog()
        .timeout(wait, onTimeout: () => null));
    return among(catalog?.categories ??
        await api
            .getServiceCategories()
            .timeout(wait, onTimeout: () => <Map<String, dynamic>>[]));
  }

  /// A district by its name as an address writes it ("Srinagar" is "srinagar").
  static Future<FoundDistrict?> _findDistrict(String area) async {
    String plain(String name) =>
        name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
    final wanted = plain(area);
    final districts = await ApiService()
        .getDistricts()
        .timeout(const Duration(seconds: 6),
            onTimeout: () => <Map<String, dynamic>>[]);
    for (final d in districts) {
      final id = d['id']?.toString();
      final name = d['name']?.toString();
      if (id != null && name != null && plain(name) == wanted) {
        return (id: id, name: name);
      }
    }
    return null;
  }
}
