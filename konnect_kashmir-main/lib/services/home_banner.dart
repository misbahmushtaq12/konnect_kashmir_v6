/// The admin's banners for Home (`GET /functions/v1/home-ads`): what one is, and
/// where a tap on it leads.
library;

import 'package:url_launcher/url_launcher.dart';

import 'app_links.dart';

/// One banner. The function sends only the live ones, in the order to show them.
class HomeBanner {
  const HomeBanner({
    required this.id,
    required this.imageUrl,
    required this.imagePath,
    this.title,
    this.subtitle,
    this.ctaText,
    this.altText,
    this.link = '/',
    this.isExternal = false,
  });

  final String id;

  /// The signed address of the picture. It stops working after six hours, so it
  /// is never saved.
  final Uri imageUrl;

  /// The picture's place in private storage. It is never loaded, but it is the
  /// picture's lasting name: the signed address is different every time.
  final String imagePath;

  /// Words laid over the picture. With no [title] there are none.
  final String? title;
  final String? subtitle;
  final String? ctaText;

  /// For screen readers only; never shown.
  final String? altText;

  /// Where a tap leads: an address on the web, or a path in the app.
  final String link;

  /// Whether [link] is a web address, to open in the phone's browser.
  final bool isExternal;

  /// Null for a row that cannot be shown: no id, or no secure picture address.
  static HomeBanner? fromJson(Object? json) {
    if (json is! Map) return null;
    String? text(String key) {
      final value = json[key];
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final id = text('id');
    final image = Uri.tryParse(text('image_url') ?? '');
    if (id == null ||
        image == null ||
        image.scheme != 'https' ||
        image.host.isEmpty) {
      return null;
    }
    return HomeBanner(
      id: id,
      imageUrl: image,
      imagePath: text('image_path') ?? id,
      title: text('title'),
      subtitle: text('subtitle'),
      ctaText: text('cta_text'),
      altText: text('alt_text'),
      link: text('link') ?? text('link_url') ?? '/',
      isExternal: json['is_external'] == true,
    );
  }

  /// The banners in the function's [answer] (none is a good answer too), or null
  /// when it is not a good answer.
  static List<HomeBanner>? listFrom(Object? answer) {
    if (answer is! Map ||
        answer['success'] != true ||
        answer['banners'] is! List) {
      return null;
    }
    return [
      for (final row in answer['banners'] as List)
        if (fromJson(row) case final banner?) banner,
    ];
  }
}

/// Where a tap on a banner leads.
sealed class BannerDestination {
  const BannerDestination();

  /// The app's own pages that a banner can open by their path.
  static const Set<String> pages = {
    '/contact',
    '/terms',
    '/privacy',
    '/refund',
    '/grievance',
    '/register-vendor',
    '/jobs',
  };

  /// Where [banner] leads, or null when it leads nowhere the app can go ("/", a
  /// page the app does not have, an address that is not safe).
  static BannerDestination? of(HomeBanner banner) {
    final link = banner.link;
    final uri = Uri.tryParse(link);
    if (uri == null) return null;
    if (banner.isExternal) {
      // Only a secure web address is handed to the browser.
      return uri.scheme == 'https' && uri.host.isNotEmpty
          ? BannerWebsite(uri)
          : null;
    }
    // A path in the app: "/...", never another site ("//host/...").
    if (!link.startsWith('/') ||
        link.startsWith('//') ||
        uri.hasScheme ||
        uri.host.isNotEmpty) {
      return null;
    }
    final business = AppLinks.businessId(link);
    if (business != null) return BannerBusiness(business);
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (parts.length == 2 && parts.first == 'services') {
      return BannerService(parts.last);
    }
    if (AppLinks.isLeadsLink(link)) return const BannerMyBusiness();
    final path = '/${parts.join('/')}';
    return pages.contains(path) ? BannerPage(path) : null;
  }
}

/// A web address, to open in the phone's browser (never inside the app).
final class BannerWebsite extends BannerDestination {
  const BannerWebsite(this.uri);
  final Uri uri;

  /// Opens an address in the browser. Tests replace it.
  static Future<bool> Function(Uri uri) openInBrowser =
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// One business's page.
final class BannerBusiness extends BannerDestination {
  const BannerBusiness(this.id);
  final String id;
}

/// One service's list of providers. [key] is the service's slug, or its id.
final class BannerService extends BannerDestination {
  const BannerService(this.key);
  final String key;
}

/// One of [BannerDestination.pages].
final class BannerPage extends BannerDestination {
  const BannerPage(this.route);
  final String route;
}

/// The My Business tab.
final class BannerMyBusiness extends BannerDestination {
  const BannerMyBusiness();
}
