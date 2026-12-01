import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/providers/locale_provider.dart';
import 'package:konnect_kashmir/providers/theme_provider.dart';
import 'package:konnect_kashmir/screens/business_details/business_details_screen.dart';
import 'package:konnect_kashmir/screens/customer_screen.dart';
import 'package:konnect_kashmir/screens/login_screen.dart';
import 'package:konnect_kashmir/screens/main_shell.dart';
import 'package:konnect_kashmir/screens/notifications_screen.dart';
import 'package:konnect_kashmir/screens/splash_screen.dart';
import 'package:konnect_kashmir/services/app_links.dart';
import 'package:konnect_kashmir/services/home_banner.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/services/notification_service.dart';
import 'package:konnect_kashmir/services/notifications/inbox_service.dart';
import 'package:konnect_kashmir/services/notifications/notification_link_opener.dart';
import 'package:konnect_kashmir/services/notifications/notification_links.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/floating_nav_bar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a tapped notification opens: with the app closed, behind, and in front.
/// (No Firebase or phone here: the taps are handed to the app as the plugins
/// hand them over. The server answers one thing only: that a business is not
/// there. The saved service list is used.)

const _site = 'https://konnectkashmir.com';

/// A push as Firebase gives it to the app when it is tapped.
RemoteMessage _push(String id, {String? url, String type = 'broadcast'}) =>
    RemoteMessage(
      messageId: id,
      data: {
        'type': type,
        if (url != null) 'url': url,
        if (url != null) 'link': url,
      },
    );

/// The payload of the copy the app shows itself.
String _copy(String? id, {String? url, String type = 'broadcast'}) =>
    jsonEncode({
      'type': type,
      if (url != null) 'url': url,
      if (id != null) kPushMessageIdKey: id,
    });

// ── The server: it knows of no business with this id; nothing else answers. ──

const _goneId = '00000000-0000-4000-8000-000000000000';

class _Overrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _Request(url);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Headers implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.url);
  final Uri url;
  @override
  HttpHeaders get headers => _Headers();
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();
  @override
  Future<HttpClientResponse> close() async => _Response(
      url.path.endsWith('/vendors_public') &&
          url.queryParameters['id'] == 'eq.$_goneId');
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.noneFound);
  final bool noneFound;
  List<int> get _body => utf8.encode(noneFound ? '[]' : '');
  @override
  int get statusCode => noneFound ? 200 : 400;
  @override
  String get reasonPhrase => '';
  @override
  int get contentLength => _body.length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  HttpHeaders get headers => _Headers();
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(_body).listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ── The app ──────────────────────────────────────────────────────────────────

class _QuietSync extends LiveSync {
  _QuietSync() : super(AuthProvider());
  @override
  int? get credits => 3;
  @override
  Future<int?> refreshCredits({bool force = false}) async => 3;
}

class _Inbox implements InboxBackend {
  List<AppNotification> rows = const [];
  @override
  Future<List<AppNotification>> list(String userId, {int limit = 50}) async =>
      rows;
  @override
  Future<int> unreadCount(String userId) async => 0;
  @override
  Future<void> markRead(List<String> ids) async {}
  @override
  Future<void> markAllRead(String userId) async {}
}

Map<String, Object> _saved(bool signedIn) => {
      'app_locale_chosen': true,
      'service_catalog_cache':
          File('test/fixtures/service_category_catalog_sample.json')
              .readAsStringSync(),
      if (signedIn) ...{
        'access_token': 'sample',
        'user_phone': '9000000000',
        'user_id': 'u1',
        'user_name': 'Sample',
        'user_role': 'user',
        'token_expires_at': DateTime.now()
            .add(const Duration(days: 30))
            .millisecondsSinceEpoch,
      },
    };

/// What the browser was asked to open.
final List<String> _browsed = [];
bool _browserWorks = true;

final _inbox = _Inbox();

/// The phone's side of a fresh start of the app: who is signed in, and the tap
/// handling set up as [NotificationService.start] sets it up.
Future<AuthProvider> _phone(WidgetTester tester, {bool signedIn = true}) async {
  // Nothing left of the app of the test before.
  await tester.pumpWidget(const SizedBox.shrink());
  SharedPreferences.setMockInitialValues(_saved(signedIn));
  AppLinks.businessRequest.value = null;
  MainShell.tabRequest.value = null;
  final auth = AuthProvider();
  if (signedIn) await tester.runAsync(auth.restoreSession);
  NotificationLinkOpener.reset().findDistrict = (area) async =>
      area == 'srinagar' ? (id: 'd-sri', name: 'Srinagar') : null;
  NotificationService.instance.useForTaps(auth);
  _browsed.clear();
  _browserWorks = true;
  return auth;
}

/// The app's own font: the tests' stand-in is much wider.
Future<void> _loadRoboto() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes = File('$dir/Roboto-$f.ttf').readAsBytes();
    loader.addFont(bytes.then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

/// Shows the app: from its opening animation, as a closed app starts, or already
/// on its main screen.
Future<void> _show(
  WidgetTester tester,
  AuthProvider auth, {
  bool closed = false,
  Size size = const Size(411, 915),
}) async {
  await tester.runAsync(_loadRoboto);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final lang = await tester.runAsync(LocaleProvider.load);
  final themes = await tester.runAsync(ThemeProvider.load);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LocaleProvider>.value(value: lang!),
        ChangeNotifierProvider<ThemeProvider>.value(value: themes!),
        ChangeNotifierProvider<LiveSync>.value(value: _QuietSync()),
        ChangeNotifierProvider<InboxController>(
            create: (_) => InboxController(backend: _inbox)
              ..setUser(auth.isAuthenticated ? 'u1' : null)),
      ],
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        theme: AppTheme.light,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: closed ? const SplashScreen() : const MainShell(),
        routes: {
          '/home': (_) => const MainShell(),
          for (final page in BannerDestination.pages)
            page: (_) => Scaffold(body: Text('PAGE $page')),
        },
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets the opening animation finish.
Future<void> _pastSplash(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Future<void> tapped) async {
  await tapped;
  await _settle(tester);
}

int _tab(WidgetTester tester) => tester
    .widget<FloatingNavBar>(find.byType(FloatingNavBar))
    .selectedIndex;

List<String?> _businessesOpen(WidgetTester tester) => [
      for (final s in tester.widgetList<BusinessDetailsScreen>(
          find.byType(BusinessDetailsScreen, skipOffstage: false)))
        s.vendorId,
    ];

/// The provider list on screen, if one is.
CustomerScreen? _providerList(WidgetTester tester) {
  for (final s
      in tester.widgetList<CustomerScreen>(find.byType(CustomerScreen))) {
    if (s.category != null) return s;
  }
  return null;
}

void main() {
  late Future<bool> Function(Uri) browser;
  setUpAll(() {
    // (Before the app's one HTTP client is first used.)
    HttpOverrides.global = _Overrides();
    browser = BannerWebsite.openInBrowser;
    BannerWebsite.openInBrowser = (uri) async {
      _browsed.add(uri.toString());
      return _browserWorks;
    };
  });
  tearDownAll(() {
    BannerWebsite.openInBrowser = browser;
    HttpOverrides.global = null;
  });

  group('the link a notification carries', () {
    test('is found under the keys a push or a list row uses', () {
      expect(notificationLinkIn({'url': ' /deen ', 'link': '/jobs'}), '/deen');
      expect(notificationLinkIn({'url': '', 'link': '/jobs'}), '/jobs');
      expect(notificationLinkIn({'link_url': '$_site/jobs'}), '$_site/jobs');
      expect(notificationLinkIn({'deep_link': '/deen'}), '/deen');
      expect(notificationLinkIn({'url': 7, 'type': 'broadcast'}), isNull);
      expect(notificationLinkIn({}), isNull);
    });

    String say(String? link) => switch (LinkTarget.of(link)) {
          null => 'nothing',
          LinkToBrowser(:final uri) => 'browser $uri',
          LinkToBusiness(:final id) => 'business $id',
          LinkToService(:final key, :final area) =>
            'service $key${area == null ? '' : ' in $area'}',
          LinkToPage(:final route) => 'page $route',
          LinkToTab(:final tab) => 'tab ${tab.name}',
        };

    test('our website\'s addresses, and paths, open the app\'s own screens', () {
      const cases = {
        '/business/13a913d7-15ad': 'business 13a913d7-15ad',
        '/services/plumber': 'service plumber',
        '/services/plumber/srinagar': 'service plumber in srinagar',
        '/jobs': 'page /jobs',
        '/contact': 'page /contact',
        '/terms': 'page /terms',
        '/privacy': 'page /privacy',
        '/refund': 'page /refund',
        '/grievance': 'page /grievance',
        '/register-vendor': 'page /register-vendor',
        '/dashboard': 'tab myBusiness',
        '/vendor/dashboard': 'tab myBusiness',
        '/go?utm_campaign=new_lead': 'tab myBusiness',
        '/deen': 'tab deen',
        '/profile': 'tab profile',
        '/browse': 'tab home',
        '/go': 'tab home',
        '/': 'tab home',
        '': 'tab home',
      };
      for (final MapEntry(key: path, value: wanted) in cases.entries) {
        for (final link in [
          if (path.isNotEmpty) path,
          '$_site$path',
          'https://www.konnectkashmir.com$path',
          'HTTP://KonnectKashmir.com$path',
        ]) {
          expect(say(link), wanted, reason: link);
        }
      }
    });

    test('other websites, and our pages the app has not got, open in the '
        'browser', () {
      for (final link in [
        'https://mediamosiac.com/',
        'http://example.org/a?b=1#c',
        '$_site/download-app',
        '$_site/delete-account',
        '$_site/admin',
        // Look-alikes of our address are other websites, never the app.
        'https://konnectkashmir.com.evil.example/dashboard',
        'https://evil.example/konnectkashmir.com/business/abc',
        'https://m.konnectkashmir.com.example/deen',
      ]) {
        expect(say(link), startsWith('browser '), reason: link);
      }
    });

    test('unsafe, broken, unknown or missing links are refused', () {
      for (final link in <String?>[
        null,
        '   ',
        'javascript:alert(1)',
        'JavaScript:alert(1)',
        'intent://x#Intent;end',
        'file:///etc/passwd',
        'content://x',
        'tel:9000000000',
        'konnectkashmir://business/abc',
        'market://details?id=x',
        'data:text/html,hi',
        '//evil.example/dashboard',
        'https://konnectkashmir.com@evil.example/',
        'https://user:pass@konnectkashmir.com/deen',
        'https://',
        'konnectkashmir.com/deen',
        'www.example.com',
        'https://exa mple.com/',
        '/de\nen',
        '/\\evil.example',
        'https://example.com/${'a' * 3000}',
        '/no-such-page',
        '/services',
        '/business/not%20an%20id',
        '$_site/business/not%20an%20id',
        '$_site/business/abc/extra',
      ]) {
        expect(say(link), 'nothing', reason: '$link');
      }
    });
  });

  group('a tap is followed once', () {
    test('also after the app has been closed and opened again', () async {
      SharedPreferences.setMockInitialValues({});
      final first = HandledTaps();
      final both = await Future.wait([first.claim('a'), first.claim('a')]);
      expect(both, [true, false]);
      expect(await HandledTaps().claim('a'), isFalse);
      expect(await HandledTaps().claim('b'), isTrue);
      // One that is only for this run is not saved.
      expect(await first.claim('c', remember: false), isTrue);
      expect(await first.claim('c', remember: false), isFalse);
      expect(await HandledTaps().claim('c'), isTrue);
      // Only the latest are kept.
      for (var i = 0; i < 60; i++) {
        await HandledTaps().claim('n$i');
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('handled_notification_taps')!.length, 40);
    });
  });

  group('the app was closed', () {
    testWidgets('a push\'s link waits for the opening animation, then opens '
        'once', (tester) async {
      final auth = await _phone(tester);
      await NotificationService.instance
          .handlePushTap(_push('m1', url: '$_site/business/abc-123'));
      await _show(tester, auth, closed: true);
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(_businessesOpen(tester), isEmpty);

      await _pastSplash(tester);
      expect(_businessesOpen(tester), ['abc-123']);
      // Behind it is the app, as usual.
      expect(find.byType(MainShell, skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a web link is not opened over the animation either',
        (tester) async {
      final auth = await _phone(tester);
      await NotificationService.instance
          .handlePushTap(_push('m1', url: 'https://mediamosiac.com/'));
      await _show(tester, auth, closed: true);
      expect(_browsed, isEmpty);
      await _pastSplash(tester);
      expect(_browsed, ['https://mediamosiac.com/']);
    });

    testWidgets('a tap on the app\'s own copy that started it opens its link',
        (tester) async {
      final auth = await _phone(tester);
      await NotificationService.instance.handleLocalTap(
          _copy('m1', url: '$_site/jobs'),
          openedTheApp: true);
      await _show(tester, auth, closed: true);
      await _pastSplash(tester);
      expect(find.text('PAGE /jobs'), findsOneWidget);
    });

    testWidgets('with no link, such a tap just opens the app, as before',
        (tester) async {
      final auth = await _phone(tester);
      for (final type in ['prayer_alarm', 'lead', 'broadcast']) {
        await NotificationService.instance.handleLocalTap(
            _copy('m-$type', type: type),
            openedTheApp: true);
      }
      await _show(tester, auth, closed: true);
      await _pastSplash(tester);
      expect(_tab(tester), MainShell.tabHome);
      expect(NotificationLinkOpener.instance.waiting, isNull);
      expect(_browsed, isEmpty);
    });

    testWidgets('signed out: a web link opens; a business waits for the '
        'sign-in; My Business is not kept', (tester) async {
      final auth = await _phone(tester, signedIn: false);
      await NotificationService.instance
          .handlePushTap(_push('m1', url: 'https://mediamosiac.com/'));
      // (Wider than a phone: the sign-in button's text has no font of its own,
      // and the tests' stand-in font would not fit.)
      await _show(tester, auth, closed: true, size: const Size(800, 1280));
      await _pastSplash(tester);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_browsed, ['https://mediamosiac.com/']);

      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m2', url: '$_site/dashboard')));
      expect(NotificationLinkOpener.instance.waiting, isNull);

      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m3', url: '$_site/business/abc-123')));
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_businessesOpen(tester), isEmpty);
      // The sign-in ends on the main screen.
      appNavigatorKey.currentState!
          .pushNamedAndRemoveUntil('/home', (r) => false);
      await _settle(tester);
      await _settle(tester);
      expect(_businessesOpen(tester), ['abc-123']);
      expect(tester.takeException(), isNull);
    });
  });

  group('the app was running (behind or in front)', () {
    testWidgets('a business', (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m1', url: '$_site/business/abc-123')));
      expect(_businessesOpen(tester), ['abc-123']);
    });

    testWidgets('a service\'s providers, and in an area', (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m1', url: '$_site/services/plumber')));
      expect(_providerList(tester)!.category!.slug, 'plumber');
      expect(_providerList(tester)!.category!.areaCleared, isFalse);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Plumber')),
          findsOneWidget);

      // Another one, while that list is open: on top of it.
      await _tap(
          tester,
          NotificationService.instance.handlePushTap(
              _push('m2', url: '$_site/services/electrician/srinagar')));
      final inArea = _providerList(tester)!.category!;
      expect(inArea.slug, 'electrician');
      expect([inArea.districtId, inArea.districtName], ['d-sri', 'Srinagar']);

      await _tap(
          tester,
          NotificationService.instance.handlePushTap(
              _push('m3', url: '$_site/services/painter/nowhere')));
      final unknownArea = _providerList(tester)!.category!;
      expect(unknownArea.slug, 'painter');
      expect(unknownArea.districtId, isNull);
      expect(unknownArea.areaCleared, isTrue, reason: 'every area');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a service the app has not got: nothing for a path, the '
        'website\'s page for an address', (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m1', url: '/services/no-such-service')));
      expect(_providerList(tester), isNull);
      expect(_browsed, isEmpty);
      await tester.pump(const Duration(seconds: 7));

      await _tap(
          tester,
          NotificationService.instance.handlePushTap(
              _push('m2', url: '$_site/services/no-such-service')));
      await tester.pump(const Duration(seconds: 7));
      await _settle(tester);
      expect(_providerList(tester), isNull);
      expect(_browsed, ['$_site/services/no-such-service']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a business that is not there says so', (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m1', url: '$_site/business/$_goneId')));
      expect(_businessesOpen(tester), [_goneId]);
      final said = tester
          .element(find.byType(BusinessDetailsScreen))
          .l10n
          .detailsNotFound;
      expect(find.text(said), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page; then a tab, which closes what is over it',
        (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(tester,
          NotificationService.instance.handlePushTap(_push('m1', url: '/jobs')));
      expect(find.text('PAGE /jobs'), findsOneWidget);

      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m2', url: '$_site/dashboard')));
      expect(find.text('PAGE /jobs'), findsNothing);
      expect(_tab(tester), MainShell.tabMyBusiness);

      await _tap(tester,
          NotificationService.instance.handlePushTap(_push('m3', url: '/profile')));
      expect(_tab(tester), MainShell.tabProfile);
      await _tap(tester,
          NotificationService.instance.handlePushTap(_push('m4', url: '$_site/')));
      expect(_tab(tester), MainShell.tabHome);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tap on the copy shown while the app was in front',
        (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(
          tester,
          NotificationService.instance
              .handleLocalTap(_copy('m1', url: '/contact')));
      expect(find.text('PAGE /contact'), findsOneWidget);
    });

    testWidgets('a web link opens in the browser; if it cannot, it says so',
        (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m1', url: 'https://mediamosiac.com/a')));
      expect(_browsed, ['https://mediamosiac.com/a']);
      expect(find.text('Couldn\'t open the link'), findsNothing);

      _browserWorks = false;
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m2', url: 'https://mediamosiac.com/b')));
      expect(find.text('Couldn\'t open the link'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _settle(tester);
    });

    testWidgets('one tap reported again and again opens once', (tester) async {
      final auth = await _phone(tester);
      await _show(tester, auth);
      final service = NotificationService.instance;
      final push = _push('same', url: '$_site/business/abc-123');
      await _tap(
          tester,
          Future.wait([
            service.handlePushTap(push),
            service.handlePushTap(push),
            service.handleLocalTap(
                _copy('same', url: '$_site/business/abc-123')),
          ]));
      expect(_businessesOpen(tester), ['abc-123']);
      // Reported once more after the app has been started again.
      service.useForTaps(auth);
      await _tap(tester, service.handlePushTap(push));
      await _tap(
          tester,
          service.handleLocalTap(_copy('same', url: '$_site/business/abc-123'),
              openedTheApp: true));
      expect(_businessesOpen(tester), ['abc-123']);
      // Another message with the same link is another tap.
      await _tap(tester,
          service.handlePushTap(_push('next', url: '$_site/business/abc-123')));
      expect(_businessesOpen(tester), ['abc-123', 'abc-123']);
    });

    testWidgets('with no link, the type decides, as before', (tester) async {
      await _show(tester, await _phone(tester));
      await _tap(tester,
          NotificationService.instance.handlePushTap(_push('m1')));
      expect(_tab(tester), MainShell.tabHome);
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m2', type: 'lead')));
      expect(_tab(tester), MainShell.tabMyBusiness);
      await _tap(
          tester,
          NotificationService.instance
              .handlePushTap(_push('m3', type: 'credit_added')));
      expect(_tab(tester), MainShell.tabProfile);
      expect(NotificationLinkOpener.instance.waiting, isNull);
      expect(_browsed, isEmpty);
    });

    testWidgets('a bad link opens nothing and breaks nothing; the type still '
        'counts', (tester) async {
      await _show(tester, await _phone(tester));
      var n = 0;
      for (final bad in [
        'javascript:alert(1)',
        '//evil.example/',
        '/no-such-page',
        'not a link',
        '$_site/business/not%20an%20id',
      ]) {
        await _tap(
            tester,
            NotificationService.instance
                .handlePushTap(_push('bad${n++}', url: bad)));
        expect(_tab(tester), MainShell.tabHome, reason: bad);
        expect(_businessesOpen(tester), isEmpty, reason: bad);
        expect(_providerList(tester), isNull, reason: bad);
      }
      await _tap(
          tester,
          NotificationService.instance.handlePushTap(
              _push('lead', url: 'javascript:alert(1)', type: 'lead')));
      expect(_tab(tester), MainShell.tabMyBusiness);
      // A payload that is not even data.
      await _tap(tester,
          NotificationService.instance.handleLocalTap('not json {'));
      await _tap(tester, NotificationService.instance.handleLocalTap(null));
      expect(_browsed, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  group('the list of notifications', () {
    AppNotification row(String id, {String? link, String type = 'broadcast'}) =>
        AppNotification.fromRow({
          'id': id,
          'type': type,
          'title': 'Title $id',
          'body': 'Body',
          'is_read': false,
          'link_url': link,
        });

    test('a row keeps its link, also once read', () {
      expect(row('a', link: ' $_site/deen ').linkUrl, '$_site/deen');
      expect(row('a', link: ' $_site/deen ').asRead().linkUrl, '$_site/deen');
      expect(row('b').linkUrl, isNull);
      expect(row('c', link: '  ').linkUrl, isNull);
    });

    Future<void> openList(WidgetTester tester) async {
      appNavigatorKey.currentState!.push(MaterialPageRoute<void>(
          builder: (_) => const NotificationsScreen()));
      await _settle(tester);
    }

    testWidgets('a tapped row with a link opens it; Back returns to the list',
        (tester) async {
      await _show(tester, await _phone(tester));
      _inbox.rows = [row('a', link: '$_site/business/abc-123')];
      await openList(tester);
      await tester.tap(find.text('Title a'));
      await _settle(tester);
      expect(_businessesOpen(tester), ['abc-123']);
      appNavigatorKey.currentState!.pop();
      await _settle(tester);
      expect(find.byType(NotificationsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without a usable link, a row does what it did before',
        (tester) async {
      await _show(tester, await _phone(tester));
      _inbox.rows = [
        row('plain'),
        row('bad', link: 'javascript:alert(1)'),
        row('photo', type: 'photo_approved'),
      ];
      await openList(tester);
      await tester.tap(find.text('Title plain'));
      await tester.tap(find.text('Title bad'));
      await _settle(tester);
      expect(find.byType(NotificationsScreen), findsOneWidget);
      await tester.tap(find.text('Title photo'));
      await _settle(tester);
      expect(find.byType(NotificationsScreen), findsNothing);
      expect(_tab(tester), MainShell.tabMyBusiness);
      expect(_browsed, isEmpty);
    });
  });
}
