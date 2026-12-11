import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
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
import 'package:konnect_kashmir/screens/main_shell.dart';
import 'package:konnect_kashmir/screens/provider_category.dart';
import 'package:konnect_kashmir/services/api_service.dart';
import 'package:konnect_kashmir/services/home_banner.dart';
import 'package:konnect_kashmir/services/home_banners_controller.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/floating_nav_bar.dart';
import 'package:konnect_kashmir/widgets/home_banner_carousel.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Home's banners (`GET /functions/v1/home-ads`).

// ── A fake network: the banners function answers; nothing else does. ─────────

typedef _Reply = ({int status, List<int> body});
typedef _Asked = ({String method, Uri url, Map<String, String> headers});

class _Server {
  /// What the function answers: a status and a body.
  int status = 200;
  List<Map<String, dynamic>> banners = [];
  String? rawBody;
  final List<_Asked> asked = [];

  _Reply reply(Uri uri) {
    if (!uri.path.endsWith('/functions/v1/home-ads')) {
      return (status: 404, body: utf8.encode('{}'));
    }
    return (
      status: status,
      body: utf8.encode(rawBody ??
          jsonEncode(status == 200
              ? {'success': true, 'banners': banners}
              : {'success': false, 'error': 'Banners temporarily unavailable'})),
    );
  }

  int get bannerRequests => asked
      .where((a) => a.url.path.endsWith('/functions/v1/home-ads'))
      .length;
}

_Server _server = _Server();

class _Overrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _Request(method, url);
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Headers implements HttpHeaders {
  _Headers([Map<String, String>? values]) : values = values ?? {};
  final Map<String, String> values;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      values[name.toLowerCase()] = '$value';
  @override
  void forEach(void Function(String name, List<String> values) action) =>
      values.forEach((k, v) => action(k, [v]));
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.method, this.url);
  @override
  final String method;
  final Uri url;
  final _Headers _headers = _Headers();
  @override
  HttpHeaders get headers => _headers;
  @override
  void add(List<int> data) {}
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();
  @override
  Future<HttpClientResponse> close() async {
    _server.asked
        .add((method: method, url: url, headers: Map.of(_headers.values)));
    return _Response(_server.reply(url));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.reply);
  final _Reply reply;
  @override
  int get statusCode => reply.status;
  @override
  String get reasonPhrase => 'OK';
  @override
  int get contentLength => reply.body.length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  List<RedirectInfo> get redirects => const [];
  // (No charset named: Hindi and Urdu must still be read as UTF-8.)
  @override
  HttpHeaders get headers => _Headers({'content-type': 'application/json'});
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(reply.body).listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ── Pictures without a network ───────────────────────────────────────────────

class _Pictures {
  final Map<String, ui.Image> bySize = {};
  final Set<String> broken = {};
  final List<String> loaded = [];

  /// Each picture's size, by its path (else 1600 x 914, the live test banner's).
  final Map<String, Size> sizes = {};

  Future<void> make(WidgetTester tester, Iterable<Size> wanted) async {
    for (final s in wanted) {
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
            Offset.zero & s, Paint()..color = const Color(0xFF223344));
        bySize['$s'] = await recorder
            .endRecording()
            .toImage(s.width.round(), s.height.round());
      });
    }
  }
}

/// Equal when the picture's own name is the same, as the real cache's is.
class _Picture extends ImageProvider<_Picture> {
  const _Picture(this.pictures, this.path);
  final _Pictures pictures;
  final String path;

  @override
  Future<_Picture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_Picture>(this);

  @override
  ImageStreamCompleter loadImage(_Picture key, ImageDecoderCallback decode) {
    pictures.loaded.add(path);
    if (pictures.broken.contains(path)) {
      return OneFrameImageStreamCompleter(
          Future<ImageInfo>.error(Exception('no picture')));
    }
    final size = pictures.sizes[path] ?? const Size(1600, 914);
    return OneFrameImageStreamCompleter(SynchronousFuture<ImageInfo>(
        ImageInfo(image: pictures.bySize['$size']!.clone())));
  }

  @override
  bool operator ==(Object other) => other is _Picture && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

const _usual = Size(1600, 914), _wide = Size(1920, 600), _square = Size(800, 800);

Future<_Pictures> _pictures(WidgetTester tester) async {
  void forget() => PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  forget();
  addTearDown(forget);
  final pictures = _Pictures();
  await pictures.make(tester, [_usual, _wide, _square]);
  final before = HomeBannerImages.factory;
  HomeBannerImages.factory = (b) => _Picture(pictures, b.imagePath);
  addTearDown(() => HomeBannerImages.factory = before);
  return pictures;
}

// ── Test data ────────────────────────────────────────────────────────────────

/// A banner as the function sends one.
Map<String, dynamic> _row(
  String id, {
  String? title,
  String? subtitle,
  String? cta,
  String alt = 'Banner description',
  String link = 'https://mediamosiac.com/',
  bool external = true,
  String? token,
}) =>
    {
      'id': id,
      'image_path': '$id.webp',
      'image_url': 'https://example.supabase.co/storage/v1/object/sign/'
          'home-ads/$id.webp?token=${token ?? 'a'}',
      'title': title,
      'subtitle': subtitle,
      'alt_text': alt,
      'cta_text': cta,
      'link_type': external ? 'link' : 'page',
      'link_value': link,
      'link': link,
      'link_url': link,
      'is_external': external,
      'starts_at': null,
      'ends_at': null,
      'is_active': true,
      'display_order': 10,
      'created_at': '2026-11-24T10:39:47.96679+00:00',
    };

HomeBanner _banner(String link, {bool external = false}) => HomeBanner(
    id: 'b',
    imageUrl: Uri.parse('https://example.com/b.webp'),
    imagePath: 'b.webp',
    link: link,
    isExternal: external);

// ── Home ─────────────────────────────────────────────────────────────────────

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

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

Future<void> _home(
  WidgetTester tester, {
  Size size = const Size(411, 2000),
  double textScale = 1,
  String language = 'en',
  ThemeData? theme,
  bool shell = false,
  ValueNotifier<bool>? active,
  ProviderCategory? category,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  SharedPreferences.setMockInitialValues({
    'service_catalog_cache':
        File('test/fixtures/service_category_catalog_sample.json')
            .readAsStringSync(),
  });
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final auth = AuthProvider();
  final lang = await tester.runAsync(LocaleProvider.load);
  final themes = await tester.runAsync(ThemeProvider.load);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LocaleProvider>.value(value: lang!),
        ChangeNotifierProvider<ThemeProvider>.value(value: themes!),
        ChangeNotifierProvider<LiveSync>.value(value: LiveSync(auth)),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routes: {'/contact': (_) => const Material(child: Text('CONTACT PAGE'))},
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: shell
            ? const MainShell()
            : active == null
                ? CustomerScreen(category: category)
                : ValueListenableBuilder<bool>(
                    valueListenable: active,
                    builder: (_, on, __) => CustomerScreen(isActive: on),
                  ),
      ),
    ),
  );
  await _settle(tester);
}

Finder get _carousel => find.byType(HomeBannerCarousel);

Finder _slide(String id) => find.byKey(ValueKey('banner-$id'));

InkWell _tapArea(WidgetTester tester, String id) => tester.widget<InkWell>(
    find.descendant(of: _slide(id), matching: find.byType(InkWell)));

void main() {
  setUpAll(() => HttpOverrides.global = _Overrides());
  setUp(() {
    _server = _Server();
    SharedPreferences.setMockInitialValues({});
  });
  tearDownAll(() => HttpOverrides.global = null);

  group('reading the answer', () {
    test('a banner as documented', () {
      final b = HomeBanner.listFrom({
        'success': true,
        'banners': [
          _row('13a913d7', title: 'Sale', subtitle: 'Today', cta: 'See')
        ],
      })!
          .single;
      expect(b.id, '13a913d7');
      expect(b.imagePath, '13a913d7.webp');
      expect(b.imageUrl.queryParameters['token'], 'a');
      expect([b.title, b.subtitle, b.ctaText], ['Sale', 'Today', 'See']);
      expect(b.altText, 'Banner description');
      expect(b.link, 'https://mediamosiac.com/');
      expect(b.isExternal, isTrue);
      final plain = HomeBanner.fromJson(_row('x'))!;
      expect([plain.title, plain.subtitle, plain.ctaText], [null, null, null]);
    });

    test('no banners is a good answer; anything else is not one', () {
      expect(HomeBanner.listFrom({'success': true, 'banners': <Object>[]}),
          isEmpty);
      for (final bad in <Object?>[
        null,
        <Object>[],
        'down',
        {'success': false, 'error': 'Banners temporarily unavailable'},
        {'success': true},
        {'banners': <Object>[]},
      ]) {
        expect(HomeBanner.listFrom(bad), isNull, reason: '$bad');
      }
    });

    test('a row with no id or no secure picture address is left out, and the '
        'rest keep their order', () {
      final list = HomeBanner.listFrom({
        'success': true,
        'banners': [
          _row('c'),
          {..._row('no-id')}..remove('id'),
          {..._row('no-image'), 'image_url': ''},
          {..._row('http'), 'image_url': 'http://example.com/a.webp'},
          {..._row('path-only'), 'image_url': 'a.webp'},
          'nonsense',
          _row('a'),
        ],
      })!;
      expect([for (final b in list) b.id], ['c', 'a']);
    });
  });

  group('where a tap leads', () {
    BannerDestination? to(String link, {bool external = false}) =>
        BannerDestination.of(_banner(link, external: external));

    test('a web address opens in the browser, only if it is secure', () {
      final web = to('https://mediamosiac.com/a?b=1', external: true);
      expect((web! as BannerWebsite).uri.toString(),
          'https://mediamosiac.com/a?b=1');
      for (final bad in [
        'http://mediamosiac.com/',
        'javascript:alert(1)',
        'tel:123',
        'https://',
        '/contact',
      ]) {
        expect(to(bad, external: true), isNull, reason: bad);
      }
    });

    test('a business, a service, a page, My Business', () {
      expect((to('/business/13a913d7-15ad')! as BannerBusiness).id,
          '13a913d7-15ad');
      expect((to('/services/plumber')! as BannerService).key, 'plumber');
      expect((to('/services/Furniture & Fixture')! as BannerService).key,
          'Furniture & Fixture');
      for (final page in BannerDestination.pages) {
        expect((to(page)! as BannerPage).route, page);
      }
      expect((to('/contact/?from=banner')! as BannerPage).route, '/contact');
      expect(to('/vendor/dashboard'), isA<BannerMyBusiness>());
      expect(to('/go?utm_campaign=new_lead'), isA<BannerMyBusiness>());
    });

    test('nowhere: "/", a page the app has not got, or anything that leaves the '
        'app without saying so', () {
      for (final link in [
        '/',
        '',
        '/about',
        '/services',
        '/business/not%20an%20id',
        '//evil.example/x',
        'https://evil.example/',
        'contact',
      ]) {
        expect(to(link), isNull, reason: '"$link"');
      }
    });
  });

  group('the request', () {
    test('a GET with the public key only, even when signed in', () async {
      _server.banners = [_row('a', title: 'नया ऑफ़र')];
      final list =
          await ApiService(token: 'a-signed-in-token', userId: 'u')
              .getHomeBanners();
      expect(list!.single.title, 'नया ऑफ़र');
      final asked = _server.asked.single;
      expect(asked.method, 'GET');
      expect(asked.url.path, '/functions/v1/home-ads');
      expect(asked.url.query, isEmpty);
      expect(asked.headers['apikey'], isNotEmpty);
      expect(asked.headers.containsKey('authorization'), isFalse);
      expect(asked.headers.values, isNot(contains(contains('signed-in'))));
    });

    test('null when it cannot be had (503, or not an answer at all)', () async {
      _server.status = 503;
      expect(await ApiService().getHomeBanners(), isNull);
      _server
        ..status = 200
        ..rawBody = '<html>busy</html>';
      expect(await ApiService().getHomeBanners(), isNull);
      _server.rawBody = null;
      expect(await ApiService().getHomeBanners(), isEmpty);
    });
  });

  group('keeping them up to date', () {
    HomeBanner b(String id, {String token = 'a'}) =>
        HomeBanner.fromJson(_row(id, token: token))!;

    testWidgets('only banners whose picture loads, in the order sent',
        (tester) async {
      final pictures = await _pictures(tester);
      pictures.broken.add('two.webp');
      final c = HomeBannersController(
          () async => [b('one'), b('two'), b('three')]);
      addTearDown(c.dispose);
      unawaited(c.refresh());
      await _settle(tester);
      expect([for (final r in c.banners) r.banner.id], ['one', 'three']);
      expect(c.banners.first.aspectRatio, closeTo(1600 / 914, 0.001));
    });

    testWidgets('when the server cannot be asked, they stay while their '
        'addresses still work, then go', (tester) async {
      await _pictures(tester);
      var now = DateTime(2026, 12, 1, 9);
      List<HomeBanner>? answer = [b('one')];
      final c = HomeBannersController(() async => answer, now: () => now);
      addTearDown(c.dispose);
      unawaited(c.refresh());
      await _settle(tester);
      expect(c.banners.length, 1);

      answer = null;
      now = now.add(const Duration(hours: 5, minutes: 59));
      unawaited(c.refresh());
      await _settle(tester);
      expect(c.banners.length, 1);

      now = now.add(const Duration(minutes: 1));
      unawaited(c.refresh());
      await _settle(tester);
      expect(c.banners, isEmpty);
    });

    testWidgets('an empty answer clears them; a new address does not load the '
        'same picture again', (tester) async {
      final pictures = await _pictures(tester);
      var answer = [b('one')];
      final c = HomeBannersController(() async => answer);
      addTearDown(c.dispose);
      unawaited(c.refresh());
      await _settle(tester);

      answer = [b('one', token: 'fresh'), b('two')];
      unawaited(c.refresh());
      await _settle(tester);
      expect([for (final r in c.banners) r.banner.id], ['one', 'two']);
      expect(c.banners.first.banner.imageUrl.queryParameters['token'], 'fresh');
      expect(pictures.loaded.where((p) => p == 'one.webp').length, 1);

      answer = [];
      unawaited(c.refresh());
      await _settle(tester);
      expect(c.banners, isEmpty);
    });

    testWidgets('one request at a time; a banner can be dropped',
        (tester) async {
      await _pictures(tester);
      var asked = 0;
      final gate = Completer<List<HomeBanner>?>();
      final c = HomeBannersController(() {
        asked++;
        return gate.future;
      });
      addTearDown(c.dispose);
      unawaited(c.refresh());
      unawaited(c.refresh());
      gate.complete([b('one'), b('two')]);
      await _settle(tester);
      expect(asked, 1);
      c.drop(c.banners.first);
      expect([for (final r in c.banners) r.banner.id], ['two']);
    });
  });

  group('on Home', () {
    double servicesTop(WidgetTester tester) =>
        tester.getTopLeft(find.text('Popular Service Categories')).dy;

    testWidgets('one banner sits between the search and the services, '
        'under "Sponsored", its picture whole', (tester) async {
      await tester.runAsync(_loadRoboto);
      await _pictures(tester);
      _server.banners = [_row('one')];
      await _home(tester);

      final search = tester.getRect(find.byType(TextField));
      final label = tester.getRect(find.text('Sponsored'));
      final box = tester.getRect(_slide('one'));
      expect(label.top, greaterThan(search.bottom));
      expect(box.top, greaterThan(label.bottom));
      expect(servicesTop(tester), greaterThan(box.bottom));
      expect(box.width, 411 - 32);
      expect(box.width / box.height, closeTo(1600 / 914, 0.01));
      final picture = tester.widget<RawImage>(find.descendant(
          of: _slide('one'), matching: find.byType(RawImage)));
      expect(picture.fit, BoxFit.contain);
      // The words for screen readers are never shown.
      expect(find.text('Banner description'), findsNothing);
      expect(find.byKey(const ValueKey('banner-dot-0')), findsNothing,
          reason: 'one banner needs no dots');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a screen reader hears its description, as one thing to tap',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pictures(tester);
      _server.banners = [_row('one', alt: 'Winter offers')];
      await _home(tester);
      expect(tester.getSemantics(_slide('one')),
          isSemantics(label: 'Winter offers', hasTapAction: true));
      handle.dispose();
    });

    testWidgets('with none, not found or unavailable, there is no label, no '
        'room and no gap', (tester) async {
      await tester.runAsync(_loadRoboto);
      await _pictures(tester);
      final tops = <double>{};
      for (final status in [200, 503, 404]) {
        _server = _Server()..status = status;
        await _home(tester);
        expect(_carousel, findsNothing, reason: '$status');
        expect(find.text('Sponsored'), findsNothing, reason: '$status');
        tops.add(servicesTop(tester));
      }
      expect(tops.length, 1);
      // With a banner the services move down by exactly its own height: the
      // gap above them is the same as without one.
      _server = _Server()..banners = [_row('one')];
      await _home(tester);
      final block = tester.getRect(_carousel);
      expect(servicesTop(tester) - tops.single, closeTo(block.height + 14, 0.5));
    });

    testWidgets('words are laid over a picture only when it has a title',
        (tester) async {
      await tester.runAsync(_loadRoboto);
      await _pictures(tester);
      _server.banners = [_row('one', subtitle: 'A line', cta: 'Open')];
      await _home(tester);
      expect(find.text('A line'), findsNothing);
      expect(find.text('Open'), findsNothing);

      _server.banners = [
        _row('two', title: 'Winter sale', subtitle: 'A line', cta: 'Open')
      ];
      await _home(tester);
      for (final words in ['Winter sale', 'A line', 'Open']) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a picture that fails is not shown; if all fail, nothing is',
        (tester) async {
      final pictures = await _pictures(tester);
      pictures.broken.add('bad.webp');
      _server.banners = [_row('bad'), _row('good')];
      await _home(tester);
      expect(_slide('good'), findsOneWidget);
      expect(_slide('bad'), findsNothing);
      expect(find.byKey(const ValueKey('banner-dot-0')), findsNothing);

      pictures.broken.add('good.webp');
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await _home(tester);
      expect(_carousel, findsNothing);
      expect(find.text('Sponsored'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('several are swiped between, with a dot for each',
        (tester) async {
      await _pictures(tester);
      _server.banners = [_row('one'), _row('two')];
      await _home(tester, size: const Size(411, 844));
      double dot(int i) =>
          tester.getSize(find.byKey(ValueKey('banner-dot-$i'))).width;
      expect(dot(0), greaterThan(dot(1)));
      await tester.drag(_carousel, const Offset(-350, 0));
      await _settle(tester);
      expect(_slide('two'), findsOneWidget);
      expect(dot(1), greaterThan(dot(0)));
      // One fewer on the next look: back to one that is there.
      _server.banners = [_row('one')];
      await tester.fling(find.text('Popular Service Categories'), const Offset(0, 500), 1500);
      await _settle(tester);
      await _settle(tester);
      expect(_slide('one'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('searching hides it, as it hides the services', (tester) async {
      await _pictures(tester);
      _server.banners = [_row('one')];
      await _home(tester);
      await tester.tap(find.byType(TextField));
      await _settle(tester);
      expect(_carousel, findsNothing);
    });

    testWidgets('it is asked for on opening, coming back to the app, returning '
        'to Home and pulling down, and shows what is new', (tester) async {
      await _pictures(tester);
      _server.banners = [_row('one')];
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await _home(tester, size: const Size(411, 844), active: active);
      expect(_server.bannerRequests, 1);

      _server.banners = [_row('two')];
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await _settle(tester);
      expect(_server.bannerRequests, 2);
      expect(_slide('two'), findsOneWidget);
      expect(_slide('one'), findsNothing);

      active.value = false;
      await _settle(tester);
      expect(_server.bannerRequests, 2);
      active.value = true;
      await _settle(tester);
      expect(_server.bannerRequests, 3);

      _server.banners = [];
      await tester.fling(find.text('Popular Service Categories'), const Offset(0, 500), 1500);
      await _settle(tester);
      await _settle(tester);
      expect(_server.bannerRequests, 4);
      expect(_carousel, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a service\'s own list does not ask for it', (tester) async {
      await _pictures(tester);
      await _home(tester,
          category: const ProviderCategory(
              slug: 'plumber',
              name: 'Plumber',
              categories: [],
              districts: [],
              localities: []));
      expect(_server.bannerRequests, 0);
    });

    testWidgets('a web banner opens in the browser; if it cannot, it says so',
        (tester) async {
      await _pictures(tester);
      final opened = <Uri>[];
      var works = true;
      final before = BannerWebsite.openInBrowser;
      BannerWebsite.openInBrowser = (uri) async {
        opened.add(uri);
        return works;
      };
      addTearDown(() => BannerWebsite.openInBrowser = before);
      _server.banners = [_row('one')];
      await _home(tester);

      await tester.tap(_slide('one'));
      await _settle(tester);
      expect(opened.single.toString(), 'https://mediamosiac.com/');
      expect(find.text('Couldn\'t open the link'), findsNothing);

      works = false;
      await tester.tap(_slide('one'));
      await _settle(tester);
      expect(find.text('Couldn\'t open the link'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _settle(tester);
    });

    testWidgets('a business banner opens that business', (tester) async {
      await _pictures(tester);
      _server.banners = [
        _row('one', link: '/business/13a913d7-15ad', external: false)
      ];
      await _home(tester);
      await tester.tap(_slide('one'));
      await _settle(tester);
      expect(
          tester
              .widget<BusinessDetailsScreen>(
                  find.byType(BusinessDetailsScreen))
              .vendorId,
          '13a913d7-15ad');
    });

    testWidgets('a service banner opens that service\'s providers',
        (tester) async {
      await _pictures(tester);
      _server.banners = [
        _row('one', link: '/services/plumber', external: false)
      ];
      await _home(tester, shell: true, size: const Size(411, 915));
      await tester.tap(_slide('one'));
      await _settle(tester);
      expect(find.descendant(
              of: find.byType(AppBar), matching: find.text('Plumber')),
          findsOneWidget);
    });

    testWidgets('a page banner opens the page; a My Business one, that tab',
        (tester) async {
      await _pictures(tester);
      _server.banners = [_row('one', link: '/contact', external: false)];
      await _home(tester);
      await tester.tap(_slide('one'));
      await _settle(tester);
      expect(find.text('CONTACT PAGE'), findsOneWidget);

      _server.banners = [
        _row('two', link: '/vendor/dashboard', external: false)
      ];
      await _home(tester, shell: true, size: const Size(411, 915));
      await tester.tap(_slide('two'));
      await _settle(tester);
      expect(
          tester
              .widget<FloatingNavBar>(find.byType(FloatingNavBar))
              .selectedIndex,
          MainShell.tabMyBusiness);
    });

    testWidgets('a banner that leads nowhere is only a picture', (tester) async {
      await _pictures(tester);
      for (final link in ['/', '/about', '/services/no-such-service']) {
        _server.banners = [_row('one', link: link, external: false)];
        await _home(tester);
        expect(_tapArea(tester, 'one').onTap, isNull, reason: link);
      }
      _server.banners = [_row('one', link: 'http://plain.example/')];
      await _home(tester);
      expect(_tapArea(tester, 'one').onTap, isNull);
    });

    testWidgets('long words fit on small and wide screens, with large text, in '
        'three languages, dark too; every picture shape is shown whole',
        (tester) async {
      await tester.runAsync(_loadRoboto);
      final pictures = await _pictures(tester);
      pictures.sizes['wide.webp'] = _wide;
      pictures.sizes['square.webp'] = _square;
      const long = 'A very long banner title about winter offers across the '
          'whole of the Kashmir valley this season';
      for (final first in ['one', 'wide', 'square']) {
        for (final title in [null, long]) {
          _server = _Server()
            ..banners = [
              _row(first,
                  title: title,
                  subtitle: title == null ? null : long,
                  cta: title == null ? null : 'See all the winter offers now')
            ];
          for (final width in [320.0, 411.0, 800.0]) {
            for (final (scale, lang) in [(1.0, 'en'), (2.0, 'en'), (1.3, 'ur'), (2.0, 'hi')]) {
              await _home(tester,
                  size: Size(width, 3000),
                  textScale: scale,
                  language: lang,
                  theme: lang == 'ur' ? AppTheme.dark : null);
              final why = '$first ${title != null} $width x$scale $lang';
              expect(tester.takeException(), isNull, reason: why);
              final box = tester.getRect(_slide(first));
              expect(box.left, greaterThanOrEqualTo(0), reason: why);
              expect(box.right, lessThanOrEqualTo(width), reason: why);
              if (title == null) {
                final shape = {'one': 1600 / 914, 'wide': 3.2, 'square': 1.6};
                expect(box.width / box.height, closeTo(shape[first]!, 0.01),
                    reason: why);
              }
            }
          }
        }
      }
    });
  });
}
