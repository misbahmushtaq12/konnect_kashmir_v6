/// The link a notification carries, the screen it asks for, and which taps have
/// already been acted on.
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../app_links.dart';
import '../home_banner.dart';

/// Where the link may be in a push's data (or in the payload of a notification
/// the app showed itself), in this order. `url` and `link` are what a push is
/// sent with; `link_url` is the name of the column of the notifications list.
const List<String> kNotificationLinkKeys = [
  'url',
  'link',
  'link_url',
  'deep_link',
  'deeplink',
];

/// The link in [data], or null when it carries none.
String? notificationLinkIn(Map<String, dynamic> data) {
  for (final key in kNotificationLinkKeys) {
    final value = data[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

/// The app's four main tabs.
enum LinkTab { home, myBusiness, deen, profile }

/// What a notification's link asks for.
sealed class LinkTarget {
  const LinkTarget();

  static const Set<String> _ownHosts = {
    'konnectkashmir.com',
    'www.konnectkashmir.com',
  };
  static const int _longest = 2048;

  /// Where [link] leads, or null when there is no link, or it is not safe, or it
  /// is a path the app does not have.
  ///
  /// A link is a full `http` or `https` address, or a path ("/..."). An address
  /// on our own website opens the same screen in the app, or the page in the
  /// browser when the app has none. Any other website opens in the browser.
  /// Nothing else is accepted (no other schemes, no "//host", no name or
  /// password in the address, no control characters).
  static LinkTarget? of(String? link) {
    final text = link?.trim() ?? '';
    if (text.isEmpty ||
        text.length > _longest ||
        text.contains(RegExp(r'[\x00-\x1F\x7F\\]'))) {
      return null;
    }
    if (text.startsWith('/')) {
      return text.startsWith('//') ? null : _inApp(text, website: null);
    }
    if (text.contains(RegExp(r'\s'))) return null;
    final uri = Uri.tryParse(text);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    if (!_ownHosts.contains(uri.host.toLowerCase())) return LinkToBrowser(uri);

    final path = uri.path.isEmpty ? '/' : uri.path;
    final inApp = _inApp(uri.hasQuery ? '$path?${uri.query}' : path,
        website: uri);
    if (inApp != null) return inApp;
    // A broken business address is not given to the browser: the phone would
    // hand it straight back to the app.
    return AppLinks.isBusinessLink(text) ? null : LinkToBrowser(uri);
  }

  /// A path the app has a screen for. [website] is the full address it came
  /// from, if it came from one.
  static LinkTarget? _inApp(String path, {required Uri? website}) {
    final uri = Uri.tryParse(path);
    if (uri == null) return null;
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (AppLinks.isLeadsLink(path)) return const LinkToTab(LinkTab.myBusiness);
    switch ('/${parts.join('/')}') {
      case '/' || '/home' || '/browse' || '/go':
        return const LinkToTab(LinkTab.home);
      case '/dashboard':
        return const LinkToTab(LinkTab.myBusiness);
      case '/deen':
        return const LinkToTab(LinkTab.deen);
      case '/profile':
        return const LinkToTab(LinkTab.profile);
    }
    // A service in one area, as the website addresses it.
    if (parts.length == 3 && parts.first == 'services') {
      return LinkToService(parts[1], area: parts[2], website: website);
    }
    // And whatever a Home banner can open, by the same rules.
    final shared = BannerDestination.of(HomeBanner(
        id: '', imageUrl: Uri(), imagePath: '', link: path));
    return switch (shared) {
      BannerBusiness(:final id) => LinkToBusiness(id),
      BannerService(:final key) => LinkToService(key, website: website),
      BannerPage(:final route) => LinkToPage(route),
      BannerMyBusiness() => const LinkToTab(LinkTab.myBusiness),
      BannerWebsite() || null => null,
    };
  }
}

/// A web page, in the phone's browser.
final class LinkToBrowser extends LinkTarget {
  const LinkToBrowser(this.uri);
  final Uri uri;
}

/// One provider's page (the website's `/business/<id>`).
final class LinkToBusiness extends LinkTarget {
  const LinkToBusiness(this.id);
  final String id;
}

/// One service's list of providers, in one [area] if the link names one.
final class LinkToService extends LinkTarget {
  const LinkToService(this.key, {this.area, this.website});

  /// The service's slug, or its id.
  final String key;
  final String? area;

  /// The full address the link was, to open when the app has no such service.
  final Uri? website;
}

/// One of the app's own pages (Contact, Jobs, ...), by its route name.
final class LinkToPage extends LinkTarget {
  const LinkToPage(this.route);
  final String route;
}

/// One of the main tabs.
final class LinkToTab extends LinkTarget {
  const LinkToTab(this.tab);
  final LinkTab tab;
}

/// The taps that have been acted on, so that one tap is never followed twice,
/// however many times the phone reports it (the push service and the local
/// notification can both report a tap, and so can a restart of the app).
class HandledTaps {
  static const String _savedKey = 'handled_notification_taps';
  static const int _kept = 40;

  final Set<String> _thisRun = {};

  /// True the first time [id] is claimed. With [remember], it stays claimed after
  /// the app is closed (for ids that never come again for another message).
  Future<bool> claim(String id, {bool remember = true}) async {
    // (Said at once, so that a second report cannot slip in while saving.)
    if (!_thisRun.add(id)) return false;
    if (!remember) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_savedKey) ?? const [];
      if (saved.contains(id)) return false;
      final next = [...saved, id];
      await prefs.setStringList(_savedKey,
          next.sublist(next.length > _kept ? next.length - _kept : 0));
    } catch (_) {
      // With nothing saved, the tap is still followed once in this run.
    }
    return true;
  }
}
