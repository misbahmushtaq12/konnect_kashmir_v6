import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/providers/locale_provider.dart';
import 'package:konnect_kashmir/providers/theme_provider.dart';
import 'package:konnect_kashmir/screens/customer_screen.dart';
import 'package:konnect_kashmir/screens/main_shell.dart';
import 'package:konnect_kashmir/screens/provider_category.dart';
import 'package:konnect_kashmir/services/customer_location.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/category_thumbnail.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Home lists no providers: tapping a service opens that service's own list,
/// with the search, area and quick choices working inside it.

// ── A fake network: only the providers list and the services answer. ─────────

typedef _Reply = ({int status, String body});

class _FakeOverrides extends HttpOverrides {
  final _Reply Function(Uri uri, String body) respond;
  _FakeOverrides(this.respond);
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient(respond);
}

class _FakeClient implements HttpClient {
  _FakeClient(this.respond);
  final _Reply Function(Uri uri, String body) respond;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(url, respond);
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.url, this.respond);
  final Uri url;
  final _Reply Function(Uri uri, String body) respond;
  final List<int> _body = [];
  @override
  HttpHeaders get headers => _FakeHeaders(const {});
  @override
  void add(List<int> data) => _body.addAll(data);
  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      stream.forEach(_body.addAll);
  @override
  Future<HttpClientResponse> close() async =>
      _FakeResponse(respond(url, utf8.decode(_body)));
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  _FakeHeaders(this.values);
  final Map<String, String> values;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void forEach(void Function(String name, List<String> values) action) =>
      values.forEach((k, v) => action(k, [v]));
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.reply) : _bytes = utf8.encode(reply.body);
  final _Reply reply;
  final List<int> _bytes;
  @override
  int get statusCode => reply.status;
  @override
  String get reasonPhrase => reply.status == 200 ? 'OK' : 'Error';
  @override
  int get contentLength => _bytes.length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  HttpHeaders get headers =>
      _FakeHeaders(const {'content-type': 'application/json; charset=utf-8'});
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ── Test data ────────────────────────────────────────────────────────────────

Map<String, dynamic> _vendor(int i,
        {String? name, bool verified = false, String service = 'carpenter'}) =>
    {
  'id': 'v$i',
  'business_name': name ?? 'Vendor $i',
  'service_type': service,
  'locality_id': 'loc-1',
  'localities': {'name': 'Noorbagh'},
  'description': 'Fine woodwork.',
  'is_verified': verified,
  'logo_url': null,
  'created_at': '2026-01-01T00:00:00Z',
  'min_price': null,
  'max_price': null,
  'experience_years': null,
  'provides_home_service': false,
  'accepts_online_payment': false,
  'phone': '9876543210',
  'address': 'Lane 4, Noorbagh',
};

/// The providers list answers with a page of [list], narrowed by the filters
/// asked for, as the database would; what it was asked is kept.
class _Backend {
  _Backend(this.list);
  final List<Map<String, dynamic>> list;
  final List<Map<String, String>> asked = [];

  /// What the ranked search (rpc/search_vendors) was sent.
  final List<Map<String, dynamic>> searched = [];
  bool fails = false;

  /// How many services there are: Carpenter, then Plumber, then made-up ones.
  int services = 1;

  /// Answer with the snapshot of the live database's services instead.
  bool live = false;

  /// What the catalog function answers. Null: there is none (an error), so the
  /// plain category list below is what the app gets.
  Map<String, dynamic>? catalog;

  /// How often the catalog, and the plain list, were asked for.
  int catalogAsked = 0, tableAsked = 0;

  /// The plain list does not answer either.
  bool noServices = false;

  _Reply respond(Uri uri, [String body = '']) {
    if (uri.path.endsWith('/rest/v1/rpc/search_vendors')) {
      final p = Map<String, dynamic>.from(jsonDecode(body) as Map);
      searched.add(p);
      if (fails) return (status: 500, body: '{}');
      final words = '${p['p_query']}'.toLowerCase();
      bool says(Map<String, dynamic> v, String key) =>
          '${v[key]}'.toLowerCase().contains(words);
      // (The real function matches more and ranks it; here: the name, then
      // the description.)
      final found = [
        for (final v in list)
          if ((p['p_service_type'] == null ||
                  p['p_service_type'] == v['service_type']) &&
              (p['p_locality_id'] == null ||
                  p['p_locality_id'] == v['locality_id']) &&
              (p['p_verified_only'] != true || v['is_verified'] == true) &&
              (says(v, 'business_name') || says(v, 'description')))
            v,
      ];
      final ranked = [
        for (final v in found) if (says(v, 'business_name')) v,
        for (final v in found) if (!says(v, 'business_name')) v,
      ];
      final offset = (p['p_offset'] as int?) ?? 0;
      final limit = (p['p_limit'] as int?) ?? 20;
      return (
        status: 200,
        body: jsonEncode({
          'items': [
            for (final v in ranked.skip(offset).take(limit))
              {
                'id': v['id'],
                'business_name': v['business_name'],
                'service_type': v['service_type'],
                'locality_id': v['locality_id'],
                'locality_name': (v['localities'] as Map)['name'],
                'phone': null,
                'description': v['description'],
                'is_approved': true,
                'is_verified': v['is_verified'],
                'created_at': v['created_at'],
              },
          ],
          'total_count': ranked.length,
          'limit': limit,
          'offset': offset,
        }),
      );
    }
    if (uri.path.endsWith('/rest/v1/rpc/get_service_category_catalog')) {
      catalogAsked++;
      return catalog == null
          ? (status: 404, body: '{}')
          : (status: 200, body: jsonEncode(catalog));
    }
    if (uri.path.endsWith('/service_categories')) {
      // (Home's counters ask this table too, for ids only.)
      if (uri.queryParameters.containsKey('order')) tableAsked++;
      if (noServices) return (status: 500, body: '{}');
      if (live) {
        return (
          status: 200,
          body: File('test/fixtures/service_categories_live.json')
              .readAsStringSync(),
        );
      }
      return (
        status: 200,
        body: jsonEncode([
          {'slug': 'carpenter', 'name': 'Carpenter', 'group_key': 'home_repair'},
          if (services > 1)
            {
              'slug': 'plumber',
              'name': 'Plumber',
              'group_key': 'home_repair',
              'display_order': 1,
            },
          for (var i = 2; i < services; i++)
            {
              'slug': 's$i',
              'name': 'Service $i',
              'group_key': 'home_repair',
              'display_order': i,
            },
        ]),
      );
    }
    if (uri.path.endsWith('/rest/v1/districts')) {
      return (
        status: 200,
        body: jsonEncode([
          {'id': 'd-bar', 'name': 'Baramulla'},
          {'id': 'd-sri', 'name': 'Srinagar'},
        ]),
      );
    }
    if (uri.path.endsWith('/rest/v1/localities')) {
      return (
        status: 200,
        body: jsonEncode([
          {'id': 'loc-1', 'name': 'Noorbagh'},
        ]),
      );
    }
    if (!uri.path.endsWith('/vendors_public')) return (status: 404, body: '{}');
    final q = uri.queryParameters;
    // The full rows of the businesses a search found (the database answers in
    // no order of its own).
    final inIds = q['id'] ?? '';
    if (!q.containsKey('offset') && inIds.startsWith('in.(')) {
      final ids = inIds.substring(4, inIds.length - 1).split(',');
      return (
        status: 200,
        body: jsonEncode([
          for (final v in list.reversed)
            if (ids.contains(v['id'])) v,
        ]),
      );
    }
    // Only the lists count here: Home also asks this table how many
    // businesses there are.
    if (!q.containsKey('offset')) return (status: 200, body: '[]');
    asked.add(q);
    if (fails) return (status: 500, body: '{}');
    final words = q['business_name']
        ?.replaceFirst('ilike.%', '')
        .replaceFirst(RegExp(r'%$'), '')
        .toLowerCase();
    final found = [
      for (final v in list)
        if ((q['service_type'] == null ||
                q['service_type'] == 'eq.${v['service_type']}') &&
            (q['is_verified'] == null || v['is_verified'] == true) &&
            (words == null ||
                (v['business_name'] as String).toLowerCase().contains(words)))
          v,
    ];
    final offset = int.parse(q['offset'] ?? '0');
    final limit = int.parse(q['limit'] ?? '20');
    return (
      status: 200,
      body: jsonEncode(found.skip(offset).take(limit).toList()),
    );
  }
}

// The app's shared HTTP client is created once per process, with the first fake
// it meets. So the fake is installed once and answers from the current backend.
_Backend _current = _Backend(const []);
bool _installed = false;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpHome(
  WidgetTester tester,
  _Backend backend, {
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  ThemeData? theme,
  double textScale = 1,
  bool shell = false,
  ProviderCategory? category,
  ValueNotifier<bool>? active,
}) async {
  _current = backend;
  if (!_installed) {
    HttpOverrides.global =
        _FakeOverrides((uri, body) => _current.respond(uri, body));
    _installed = true;
  }
  await tester.pumpWidget(const SizedBox.shrink());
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
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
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

/// The page's own (up and down) list of the screen on top.
Finder _page() => find
    .descendant(
      of: find.byType(CustomerScreen),
      matching: find.byType(Scrollable),
    )
    .first;

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_page()).position;

Finder _tile(String slug) => find.byKey(ValueKey('service-$slug'));

Future<void> _open(WidgetTester tester, String slug) async {
  await tester.ensureVisible(_tile(slug).first);
  await _settle(tester);
  await tester.tap(_tile(slug).first);
  await _settle(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await _settle(tester);
}

Future<void> _tapFilter(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(ValueKey('provider-filter-$id')));
  await _settle(tester);
}

/// Picks [name] in the district or locality sheet the chip [chip] opens.
Future<void> _pick(WidgetTester tester, String chip, String name) async {
  // (Home's hidden pinned bar says the same; the first is the page's own.)
  await tester.tap(find.text(chip).first);
  await _settle(tester);
  await tester.tap(find.widgetWithText(ListTile, name));
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(TextField).first, words);
  await _settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDownAll(() => HttpOverrides.global = null);

  List<Map<String, dynamic>> many(int n) => [
    for (var i = 1; i <= n; i++) _vendor(i),
  ];

  /// Two carpenters (one verified) and a plumber.
  List<Map<String, dynamic>> mixed() => [
    _vendor(1, name: 'Noor Wood Works', verified: true),
    _vendor(2, name: 'Wani Furniture'),
    _vendor(3, name: 'Pipe Masters', service: 'plumber'),
  ];

  group('Home', () {
    testWidgets('shows the services and how the app works, and no providers; '
        'none are even asked for', (tester) async {
      final backend = _Backend(mixed());
      await _pumpHome(tester, backend, size: const Size(390, 2000));

      expect(find.text('Our services'), findsOneWidget);
      expect(find.text('Getting started is easy'), findsOneWidget);
      for (final t in ['Discover', 'Compare', 'Connect']) {
        expect(find.text(t), findsOneWidget);
      }
      for (final gone in [
        'Local providers',
        'Popular local service providers',
        'View all',
        'Noor Wood Works',
        'Pipe Masters',
        'Verified',
        'Most experienced',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      for (final id in ['all', 'verified', 'experienced']) {
        expect(find.byKey(ValueKey('provider-filter-$id')), findsNothing);
      }
      expect(find.text('All districts'), findsWidgets);
      expect(backend.asked, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('above the headline: where the customer is, in place of the '
        'greeting', (tester) async {
      SharedPreferences.setMockInitialValues({
        'cust_lat': 34.0712,
        'cust_lng': 74.8105,
        'cust_loc_at': DateTime.now().millisecondsSinceEpoch,
        'cust_place_spot': '34.07,74.81',
        'cust_place': 'Rajbagh, Srinagar',
      });
      await _pumpHome(tester, _Backend(many(3)));
      expect(find.text('Delivering around Rajbagh, Srinagar'), findsOneWidget);
      expect(find.text('Aadab'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with no location known, the greeting stays; no place is made '
        'up', (tester) async {
      await _pumpHome(tester, _Backend(many(3)));
      expect(find.text('Aadab'), findsOneWidget);
      expect(find.textContaining('Delivering around'), findsNothing);
    });

    test('the place is named by its area and town, or the closest name there is',
        () {
      expect(
        CustomerLocation.labelOf(area: 'Rajbagh', town: 'Srinagar'),
        'Rajbagh, Srinagar',
      );
      expect(
        CustomerLocation.labelOf(area: 'Sopore', town: 'sopore'),
        'sopore',
      );
      expect(CustomerLocation.labelOf(area: ' ', town: 'Srinagar'), 'Srinagar');
      expect(CustomerLocation.labelOf(area: 'Rajbagh', town: ''), 'Rajbagh');
      expect(
        CustomerLocation.labelOf(district: 'Baramulla', state: 'J&K'),
        'Baramulla',
      );
      expect(CustomerLocation.labelOf(state: 'J&K'), 'J&K');
      expect(CustomerLocation.labelOf(area: '', town: null), isNull);
    });

    testWidgets('search still finds providers of every service', (tester) async {
      final backend = _Backend(mixed());
      await _pumpHome(tester, backend);
      await tester.tap(find.byType(TextField));
      await _settle(tester);
      expect(backend.asked, isEmpty, reason: 'nothing typed or chosen yet');

      await _type(tester, 'Pipe');
      expect(backend.searched.last['p_query'], 'Pipe');
      expect(backend.searched.last.containsKey('p_service_type'), isFalse);
      expect(backend.asked, isEmpty, reason: 'the search is the backend\'s own');
      expect(find.text('Pipe Masters'), findsOneWidget);
      expect(find.text('Noor Wood Works'), findsNothing);

      // Leaving search leaves no providers on Home.
      await tester.tap(find.text('Cancel'));
      await _settle(tester);
      expect(find.text('Pipe Masters'), findsNothing);
      expect(find.text('Getting started is easy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('search also finds a provider by what its description says, '
        'and lists the name matches first', (tester) async {
      final backend = _Backend([
        _vendor(1, name: 'Aqua Services')
          ..['description'] = 'Taps, pipes and tanks.',
        _vendor(2, name: 'Noor Wood Works'),
        _vendor(3, name: 'Tap House'),
      ]);
      await _pumpHome(tester, backend);
      await tester.tap(find.byType(TextField));
      await _settle(tester);

      await _type(tester, 'tap');
      expect(find.text('Noor Wood Works'), findsNothing);
      // Aqua Services is only found through its description, and Tap House has
      // the word in its name: that one first, though it is later in the list.
      expect(find.text('Aqua Services'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Tap House')).dy,
          lessThan(tester.getTopLeft(find.text('Aqua Services')).dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('with an area chosen, opening search shows that area\'s '
        'providers', (tester) async {
      final backend = _Backend(mixed());
      await _pumpHome(tester, backend);
      await _pick(tester, 'All districts', 'Srinagar');
      expect(backend.asked, isEmpty, reason: 'Home lists nothing yet');

      await tester.tap(find.byType(TextField));
      await _settle(tester);
      expect(backend.asked.last['localities.district_id'], 'eq.d-sri');
      expect(backend.asked.last.containsKey('service_type'), isFalse);
      expect(find.text('Pipe Masters'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the service catalog', () {
    String photo(String slug) => 'https://example.test/$slug.webp';

    Map<String, dynamic> service(String slug, String name,
            {bool pinned = false, String? hindi}) =>
        {
          'slug': slug,
          'name': name,
          'name_en': name,
          'name_hi': hindi ?? name,
          'name_ur': name,
          'is_pinned': pinned,
          'image_url': photo(slug),
        };

    Map<String, dynamic> group(
            String id, String name, List<Map<String, dynamic>> categories,
            {String kind = 'regular'}) =>
        {
          'id': id,
          'name_en': name,
          'name_hi': name,
          'name_ur': name,
          'kind': kind,
          'categories': categories,
        };

    /// A pinned service, and a group the app has never heard of.
    Map<String, dynamic> catalog({List<Map<String, dynamic>> more = const []}) {
      final shops = service('instagram-shops', 'Instagram Shops', pinned: true);
      return {
        'groups': [
          group('featured', 'Featured', [shops], kind: 'featured'),
          group('home_repair', 'Home & Repair', [
            // (In the order sent, which is not the order of the names.)
            service('plumber', 'Plumber'),
            service('carpenter', 'Carpenter'),
            ...more,
          ]),
          group('pet_care', 'Pet Care', [
            service('pet-groomer', 'Pet Groomer', hindi: 'पालतू सेवा'),
            shops,
          ]),
        ],
      };
    }

    String? shownPhoto(WidgetTester tester, String slug) => tester
        .widget<CategoryThumbnail>(find.descendant(
            of: _tile(slug).first, matching: find.byType(CategoryThumbnail)))
        .imageUrl;

    Finder photoOf(String slug) => find.descendant(
        of: _tile(slug).first, matching: find.byType(CategoryThumbnail));

    Size photoSize(WidgetTester tester, String slug) =>
        tester.getSize(photoOf(slug));

    /// The photo is the card's whole top: no gap above it or at its sides, a
    /// little shorter than it is wide, and the name under it, inside the card.
    void expectFillsTheTop(WidgetTester tester, String slug) {
      final card = tester.getRect(_tile(slug).first);
      final picture = tester.getRect(photoOf(slug));
      expect(picture.topLeft, card.topLeft, reason: slug);
      expect(picture.topRight, card.topRight, reason: slug);
      expect(picture.height, closeTo(picture.width * 0.88, 0.01), reason: slug);
      final name = tester.getRect(find.descendant(
          of: _tile(slug).first, matching: find.byType(Text)));
      expect(name.top, greaterThanOrEqualTo(picture.bottom), reason: slug);
      expect(name.bottom, lessThanOrEqualTo(card.bottom), reason: slug);
    }

    testWidgets('Home draws it: its groups, names and order, each service with '
        'its photo in place of the icon', (tester) async {
      // (A real font: the cards are sized from the width of the names.)
      await tester.runAsync(_loadRoboto);
      final backend = _Backend(const [])..catalog = catalog();
      await _pumpHome(tester, backend, size: const Size(390, 2000));

      final headings = ['Featured', 'Home & Repair', 'Pet Care'];
      for (final h in headings) {
        expect(find.text(h), findsOneWidget, reason: h);
      }
      final tops = [for (final h in headings) tester.getTopLeft(find.text(h)).dy];
      expect(tops, [...tops]..sort());
      expect(tester.getTopLeft(_tile('plumber')).dx,
          lessThan(tester.getTopLeft(_tile('carpenter')).dx));
      // Pinned: first under Featured, and still in its own group.
      expect(_tile('instagram-shops'), findsNWidgets(2));

      for (final slug in ['instagram-shops', 'plumber', 'pet-groomer']) {
        expect(shownPhoto(tester, slug), photo(slug));
        expect(
            find.descendant(
                of: _tile(slug).first, matching: find.byType(Icon)),
            findsNothing,
            reason: slug);
      }
      // 390 wide: three to a row.
      expect(tester.getSize(_tile('plumber')).width,
          closeTo((390 - 32 - 2 * 8) / 3, 0.01));
      final cards = <Size>{}, photos = <Size>{};
      for (final slug in [
        'instagram-shops',
        'plumber',
        'carpenter',
        'pet-groomer',
      ]) {
        expectFillsTheTop(tester, slug);
        cards.add(tester.getSize(_tile(slug).first));
        photos.add(photoSize(tester, slug));
      }
      expect(cards.length, 1, reason: 'every card is the same size');
      expect(photos.length, 1, reason: 'and every photo');
      // A strip for two lines of the name, and a little room, under the photo.
      expect(cards.single.height - photos.single.height,
          inInclusiveRange(27.6 + 16, 46));
      expect(
          find.descendant(
              of: _tile('plumber'), matching: find.byType(ClipOval)),
          findsNothing);
      expect(backend.catalogAsked, 1);
      expect(backend.tableAsked, 0, reason: 'one call brings everything');
      expect(tester.takeException(), isNull);
    });

    testWidgets('collapsed, it shows two whole rows besides Featured',
        (tester) async {
      final backend = _Backend(const [])
        ..catalog = catalog(more: [
          for (var i = 1; i <= 9; i++) service('extra-$i', 'Extra $i'),
        ]);
      await _pumpHome(tester, backend, size: const Size(390, 2000));

      // Three to a row here: plumber, carpenter and the first four of these.
      expect(_tile('extra-4'), findsOneWidget);
      expect(_tile('extra-5'), findsNothing);
      expect(find.text('Pet Care'), findsNothing);
      expect(find.text('Featured'), findsOneWidget);

      await tester.tap(find.text('Show all'));
      await _settle(tester);
      expect(_tile('extra-9'), findsOneWidget);
      expect(find.text('Pet Care'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a service from it opens its own list, asked for by its id, '
        'under its name', (tester) async {
      final backend = _Backend(const [])..catalog = catalog();
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'plumber');
      expect(find.descendant(of: find.byType(AppBar), matching: find.text('Plumber')),
          findsOneWidget);
      expect(backend.asked.map((q) => q['service_type']).toSet(),
          {'eq.plumber'});
      expect(tester.takeException(), isNull);
    });

    testWidgets('a press on the photo opens it too, and a screen reader gets '
        'one thing to tap, by name', (tester) async {
      final handle = tester.ensureSemantics();
      final backend = _Backend(const [])..catalog = catalog();
      await _pumpHome(tester, backend, shell: true);
      await tester.ensureVisible(_tile('plumber'));
      await _settle(tester);
      expect(tester.getSemantics(find.text('Plumber')),
          isSemantics(label: 'Plumber', hasTapAction: true));

      await tester.tapAt(tester.getCenter(photoOf('plumber')));
      await _settle(tester);
      expect(find.byType(BackButton), findsOneWidget);
      expect(backend.asked.map((q) => q['service_type']).toSet(),
          {'eq.plumber'});
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('without it, the plain category list is shown, with the photos '
        'its rows have', (tester) async {
      final backend = _Backend(const [])..live = true;
      await _pumpHome(tester, backend, size: const Size(390, 2000));
      expect(backend.catalogAsked, 1);
      expect(backend.tableAsked, 1);
      expect(find.text('Our services'), findsOneWidget);
      // (That list was saved before photos existed: the "Other" photo shows.)
      expect(
          tester
              .widgetList<CategoryThumbnail>(find.byType(CategoryThumbnail))
              .every((t) => t.imageUrl == null),
          isTrue);
      expect(find.byType(CategoryThumbnail), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the last one is kept on the phone and shown when nothing '
        'answers', (tester) async {
      await _pumpHome(tester, _Backend(const [])..catalog = catalog(),
          size: const Size(390, 2000));
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('service_catalog_cache')!), catalog());
      expect(prefs.getString('service_categories_cache'), isNull);

      final offline = _Backend(const [])..noServices = true;
      await _pumpHome(tester, offline, size: const Size(390, 2000));
      expect(offline.catalogAsked, 1);
      expect(find.text('Pet Care'), findsOneWidget);
      expect(shownPhoto(tester, 'plumber'), photo('plumber'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('it is asked for again on coming back to the app',
        (tester) async {
      final backend = _Backend(const [])..catalog = catalog();
      await _pumpHome(tester, backend, size: const Size(390, 2000));
      expect(_tile('mason'), findsNothing);

      backend.catalog = catalog(more: [service('mason', 'Mason')]);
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
      expect(backend.catalogAsked, 2);
      expect(_tile('mason'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on coming back to the Home tab', (tester) async {
      final backend = _Backend(const [])..catalog = catalog();
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await _pumpHome(tester, backend,
          size: const Size(390, 2000), active: active);

      backend.catalog = catalog(more: [service('mason', 'Mason')]);
      active.value = false;
      await _settle(tester);
      expect(backend.catalogAsked, 1, reason: 'not while Home is out of sight');
      active.value = true;
      await _settle(tester);
      expect(backend.catalogAsked, 2);
      expect(_tile('mason'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('and on pulling the page down', (tester) async {
      final backend = _Backend(const [])..catalog = catalog();
      await _pumpHome(tester, backend);

      backend.catalog = catalog(more: [service('mason', 'Mason')]);
      await tester.fling(find.text('Our services'), const Offset(0, 400), 1200);
      await _settle(tester);
      await _settle(tester);
      expect(backend.catalogAsked, 2);
      expect(_tile('mason'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a refresh that brings nothing leaves the services on screen',
        (tester) async {
      final backend = _Backend(const [])..catalog = catalog();
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await _pumpHome(tester, backend,
          size: const Size(390, 2000), active: active);

      backend
        ..catalog = null
        ..noServices = true;
      active.value = false;
      await _settle(tester);
      active.value = true;
      await _settle(tester);
      expect(find.text('Pet Care'), findsOneWidget);
      expect(shownPhoto(tester, 'carpenter'), photo('carpenter'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('in Hindi: its translation where it has a real one, else the '
        'app\'s own', (tester) async {
      final backend = _Backend(const [])..catalog = catalog();
      await _pumpHome(tester, backend,
          size: const Size(390, 2000), locale: const Locale('hi'));
      String label(String slug) => tester
          .widget<Text>(find.descendant(
              of: _tile(slug).first, matching: find.byType(Text)))
          .data!;
      expect(label('pet-groomer'), 'पालतू सेवा');
      // The backend sent "Plumber" as its Hindi name.
      expect(label('plumber'), matches(RegExp(r'[ऀ-ॿ]')));
      // And "Home & Repair" as the group's.
      expect(find.text('Home & Repair'), findsNothing);
      expect(find.text('Pet Care'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('a service\'s own list', () {
    testWidgets('tapping a service opens it: its name and Back on top, search, '
        'area, quick choices, and only its providers', (tester) async {
      final backend = _Backend(mixed())..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'carpenter');

      expect(find.byType(BackButton), findsOneWidget);
      expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.text('Carpenter')),
        findsOneWidget,
      );
      expect(find.text('Search in Carpenter'), findsOneWidget);
      expect(find.text('All districts'), findsOneWidget);
      expect(find.text('All localities'), findsOneWidget);
      for (final t in ['All', 'Verified', 'Most experienced']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('2 providers'), findsOneWidget);
      expect(find.text('Noor Wood Works'), findsOneWidget);
      expect(find.text('Wani Furniture'), findsOneWidget);
      expect(find.text('Pipe Masters'), findsNothing);
      expect(backend.asked, isNotEmpty);
      expect(backend.asked.map((q) => q['service_type']).toSet(),
          {'eq.carpenter'});

      await _back(tester);
      expect(find.text('Our services'), findsOneWidget);
      expect(find.text('Noor Wood Works'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('every service in the live list opens its own list, asked for '
        'by its id', (tester) async {
      final backend = _Backend(const [])..live = true;
      await _pumpHome(tester, backend, size: const Size(900, 9000));
      await tester.tap(find.text('Show all'));
      await _settle(tester);

      final rows = [
        for (final r in jsonDecode(
            File('test/fixtures/service_categories_live.json')
                .readAsStringSync()) as List)
          r as Map<String, dynamic>,
      ];
      expect(rows.length, greaterThan(40));
      for (final row in rows) {
        final slug = row['slug'] as String;
        final label = tester
            .widget<Text>(find.descendant(
                of: _tile(slug).first, matching: find.byType(Text)))
            .data!;
        backend.asked.clear();
        await tester.tap(_tile(slug).first);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(label)),
          findsOneWidget,
          reason: slug,
        );
        expect(backend.asked.map((q) => q['service_type']).toSet(), {'eq.$slug'},
            reason: slug);
        expect(find.text('No $label providers yet'), findsOneWidget,
            reason: slug);
        await tester.tap(find.byType(BackButton));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(BackButton), findsNothing, reason: slug);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('search, district, locality and the quick choices all work '
        'inside the service', (tester) async {
      final backend = _Backend(mixed())..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'carpenter');

      await _type(tester, 'Wood');
      expect(backend.searched.last['p_query'], 'Wood');
      expect(backend.searched.last['p_service_type'], 'carpenter');
      expect(find.text('Noor Wood Works'), findsOneWidget);
      // Its description ("Fine woodwork.") says it too: found, and after the
      // one with the word in its name. The plumber is not in this service.
      expect(find.text('Wani Furniture'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Noor Wood Works')).dy,
          lessThan(tester.getTopLeft(find.text('Wani Furniture')).dy));
      expect(find.text('Pipe Masters'), findsNothing);
      await _type(tester, 'Wo');
      expect(find.text('Enter at least 3 characters to search'), findsOneWidget);
      await _type(tester, '');

      await _pick(tester, 'All districts', 'Srinagar');
      expect(backend.asked.last['localities.district_id'], 'eq.d-sri');
      await _pick(tester, 'All localities', 'Noorbagh');
      expect(backend.asked.last['locality_id'], 'eq.loc-1');

      await _tapFilter(tester, 'verified');
      expect(backend.asked.last['is_verified'], 'eq.true');
      expect(find.text('Noor Wood Works'), findsOneWidget);
      expect(find.text('Wani Furniture'), findsNothing);
      await _tapFilter(tester, 'experienced');
      expect(backend.asked.last['order'], 'experience_years.desc.nullslast');
      expect(backend.asked.last['is_verified'], 'eq.true');
      await _tapFilter(tester, 'all');
      expect(backend.asked.last['order'], 'created_at.desc');
      expect(backend.asked.last.containsKey('is_verified'), isFalse);

      // Whatever was changed, no request ever left the service.
      expect(backend.asked.map((q) => q['service_type']).toSet(),
          {'eq.carpenter'});
      expect(backend.searched.map((p) => p['p_service_type']).toSet(),
          {'carpenter'});
      expect(find.text('Pipe Masters'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Clear all filters clears everything but the service', (
      tester,
    ) async {
      final backend = _Backend([
        _vendor(2, name: 'Wani Furniture'),
        _vendor(3, name: 'Pipe Masters', service: 'plumber', verified: true),
      ])..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'carpenter');
      await _tapFilter(tester, 'verified');
      expect(find.text('No providers found'), findsOneWidget);
      expect(find.text('Pipe Masters'), findsNothing);

      await tester.tap(find.text('Clear all filters'));
      await _settle(tester);
      expect(backend.asked.last['service_type'], 'eq.carpenter');
      expect(backend.asked.last.containsKey('is_verified'), isFalse);
      expect(find.text('Wani Furniture'), findsOneWidget);
      expect(find.text('Pipe Masters'), findsNothing);
      expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.text('Carpenter')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a service with nobody listed yet says so: nothing to clear, '
        'no one from another service, no sample providers', (tester) async {
      final backend = _Backend([_vendor(1, name: 'Noor Wood Works')])
        ..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'plumber');

      expect(find.text('No Plumber providers yet'), findsOneWidget);
      expect(find.text('New providers will show here as they join.'),
          findsOneWidget);
      expect(find.text('Clear all filters'), findsNothing);
      expect(find.text('0 providers'), findsNothing);
      expect(find.text('Noor Wood Works'), findsNothing);
      expect(find.text('Kashmir Plumbers'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('opens in the area chosen on Home, and Home keeps it', (
      tester,
    ) async {
      final backend = _Backend(mixed())..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await _pick(tester, 'All districts', 'Baramulla');
      await _open(tester, 'carpenter');
      expect(backend.asked.single['localities.district_id'], 'eq.d-bar');
      expect(backend.asked.single['service_type'], 'eq.carpenter');
      expect(find.text('Baramulla'), findsOneWidget);

      // Changing it on the list does not change Home.
      await _pick(tester, 'Baramulla', 'Srinagar');
      await _back(tester);
      expect(find.text('Baramulla'), findsWidgets);
      expect(find.text('Srinagar'), findsNothing);
    });

    testWidgets('a locality chosen before stays chosen while the localities are '
        'fetched', (tester) async {
      final backend = _Backend(mixed());
      await _pumpHome(
        tester,
        backend,
        category: const ProviderCategory(
          slug: 'carpenter',
          name: 'Carpenter',
          districtId: 'd-sri',
          districtName: 'Srinagar',
          localityId: 'loc-1',
          localityName: 'Noorbagh',
        ),
      );
      expect(backend.asked.last['locality_id'], 'eq.loc-1');
      // Open the locality sheet, which fetches the district's list, and leave.
      await tester.tap(find.text('Noorbagh').first);
      await _settle(tester);
      await tester.tapAt(const Offset(10, 10));
      await _settle(tester);
      expect(find.text('All localities'), findsNothing);
      await _tapFilter(tester, 'verified');
      expect(backend.asked.last['locality_id'], 'eq.loc-1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Back finds Home as it was: the services still open, the same '
        'place in the page', (tester) async {
      final backend = _Backend(many(3))..services = 40;
      await _pumpHome(tester, backend, shell: true);
      await tester.tap(find.text('Show all'));
      await _settle(tester);
      // (In the middle of the screen: at the top, the pinned search is over it.)
      await Scrollable.ensureVisible(tester.element(_tile('s30')),
          alignment: 0.5);
      await _settle(tester);
      final at = _position(tester).pixels;
      expect(at, greaterThan(300));

      await tester.tap(_tile('s30'));
      await _settle(tester);
      expect(find.byType(BackButton), findsOneWidget);
      // The phone's own Back, as well as the arrow.
      await tester.binding.handlePopRoute();
      await _settle(tester);

      expect(find.byType(BackButton), findsNothing);
      expect(find.text('Show less'), findsOneWidget);
      expect(_position(tester).pixels, at);
      expect(tester.takeException(), isNull);
    });

    testWidgets('two quick taps open one list', (tester) async {
      final backend = _Backend(mixed())..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await tester.tap(_tile('carpenter').first);
      await tester.tap(_tile('carpenter').first, warnIfMissed: false);
      await _settle(tester);
      await _back(tester);
      expect(find.byType(BackButton), findsNothing);
      expect(find.text('Our services'), findsOneWidget);
    });

    testWidgets('further pages come as the list is scrolled, still of the '
        'service', (tester) async {
      final backend = _Backend(many(45))..services = 3;
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'carpenter');
      expect(backend.asked.map((q) => q['offset']), ['0']);

      for (var i = 0; i < 40; i++) {
        await tester.drag(
            find.byKey(const ValueKey('category-list')), const Offset(0, -900));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _settle(tester);
      expect(backend.asked.map((q) => q['offset']), ['0', '20', '40']);
      expect(backend.asked.map((q) => q['service_type']).toSet(),
          {'eq.carpenter'});
      expect(find.text('Vendor 45'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('when it cannot be loaded there is a retry', (tester) async {
      final backend = _Backend(mixed())
        ..services = 3
        ..fails = true;
      await _pumpHome(tester, backend, shell: true);
      await _open(tester, 'carpenter');
      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('providers yet'), findsNothing);

      backend.fails = false;
      await tester.tap(find.text('Retry'));
      await _settle(tester);
      expect(find.text('Noor Wood Works'), findsOneWidget);
    });

    testWidgets('nothing overflows: small and wide screens, large text, three '
        'languages, dark theme', (tester) async {
      await tester.runAsync(_loadRoboto);
      for (final (size, scale, lang, theme) in [
        (const Size(320, 568), 1.0, 'en', AppTheme.light),
        (const Size(320, 568), 2.0, 'en', AppTheme.dark),
        (const Size(360, 780), 1.3, 'hi', AppTheme.light),
        (const Size(360, 780), 1.3, 'ur', AppTheme.dark),
        (const Size(900, 1200), 1.0, 'en', AppTheme.light),
      ]) {
        for (final list in [mixed(), <Map<String, dynamic>>[]]) {
          await _pumpHome(
            tester,
            _Backend(list),
            size: size,
            textScale: scale,
            locale: Locale(lang),
            theme: theme,
            category: const ProviderCategory(
                slug: 'carpenter', name: 'Carpenter'),
          );
          expect(tester.takeException(), isNull,
              reason: '$size x$scale $lang, ${list.length} listed');
        }
      }
    });
  });
}
