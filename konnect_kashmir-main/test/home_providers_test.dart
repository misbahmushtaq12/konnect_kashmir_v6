import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import 'package:konnect_kashmir/theme/provider_list_colors.dart';
import 'package:konnect_kashmir/widgets/category_thumbnail.dart';
import 'package:konnect_kashmir/widgets/provider_card_skeleton.dart';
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

/// A balance that is known, and no live updates from the server.
class _QuietSync extends LiveSync {
  _QuietSync(super.auth);
  @override
  int? get credits => 14;
  @override
  Future<int?> refreshCredits({bool force = false}) async => 14;
}

Future<void> _pumpHome(
  WidgetTester tester,
  _Backend backend, {
  bool signedIn = false,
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
  if (signedIn) {
    await auth.setSession('token', 'user-1', phone: '9999999999', role: 'user');
  }
  final lang = await tester.runAsync(LocaleProvider.load);
  final themes = await tester.runAsync(ThemeProvider.load);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LocaleProvider>.value(value: lang!),
        ChangeNotifierProvider<ThemeProvider>.value(value: themes!),
        ChangeNotifierProvider<LiveSync>.value(
            value: signedIn ? _QuietSync(AuthProvider()) : LiveSync(auth)),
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

/// Scrolls [finder] to mid-screen: at the top the pinned search covers it.
Future<void> _reach(WidgetTester tester, Finder finder) =>
    Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);

/// Chooses the area on Home: Filters, the district (and locality), Apply.
Future<void> _filterHome(WidgetTester tester, String district,
    [String? locality]) async {
  await _reach(tester, find.byKey(const ValueKey('home-filters')));
  await _settle(tester);
  await tester.tap(find.byKey(const ValueKey('home-filters')));
  await _settle(tester);
  await tester.tap(find.text('All districts').last);
  await _settle(tester);
  await tester.tap(find.text(district).last);
  await _settle(tester);
  if (locality != null) {
    await tester.tap(find.text('All localities').last);
    await _settle(tester);
    await tester.tap(find.text(locality).last);
    await _settle(tester);
  }
  await tester.tap(find.text('Apply'));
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

      expect(find.text('Popular Service Categories'), findsOneWidget);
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
        'Name A–Z',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      for (final id in ['all', 'verified', 'name']) {
        expect(find.byKey(ValueKey('provider-filter-$id')), findsNothing);
      }
      // District and locality are behind the Filters button now.
      expect(find.byKey(const ValueKey('home-filters')), findsOneWidget);
      expect(find.text('All districts'), findsNothing);
      expect(find.text('All localities'), findsNothing);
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
      // Tall enough for "Getting started", under the services, to be built.
      await _pumpHome(tester, backend, size: const Size(390, 2000));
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
      await _filterHome(tester, 'Srinagar');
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

      await tester.tap(find.text('View All'));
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
      expect(find.text('Popular Service Categories'), findsOneWidget);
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
      await tester.fling(find.text('Popular Service Categories'), const Offset(0, 400), 1200);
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
      for (final t in ['All', 'Verified', 'Name A–Z']) {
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
      expect(find.text('Popular Service Categories'), findsOneWidget);
      expect(find.text('Noor Wood Works'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('every service in the live list opens its own list, asked for '
        'by its id', (tester) async {
      final backend = _Backend(const [])..live = true;
      await _pumpHome(tester, backend, size: const Size(900, 9000));
      await tester.tap(find.text('View All'));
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
      await _tapFilter(tester, 'name');
      expect(backend.asked.last['order'], 'business_name.asc,id.asc');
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
      await _filterHome(tester, 'Baramulla');
      await _open(tester, 'carpenter');
      expect(backend.asked.single['localities.district_id'], 'eq.d-bar');
      expect(backend.asked.single['service_type'], 'eq.carpenter');
      expect(find.text('Baramulla'), findsOneWidget);

      // Changing it on the list does not change Home.
      await _pick(tester, 'Baramulla', 'Srinagar');
      await _back(tester);
      await _reach(tester, find.byKey(const ValueKey('home-filters')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('home-filters')));
      await _settle(tester);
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
      await tester.tap(find.text('View All'));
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
      expect(find.text('Popular Service Categories'), findsOneWidget);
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

  group('the provider cards: mint, and all the same', () {
    const warmWhite = Color(0xFFFFFDF7);
    const mintSoft = Color(0xFFE8F6E9);
    const mintFresh = Color(0xFFC9EDCF);
    const forest = Color(0xFF145B40);
    const line = Color(0xFFD5E7D7);
    const carpenter = ProviderCategory(slug: 'carpenter', name: 'Carpenter');

    Map<String, dynamic> full(int i, String name, {bool verified = false}) =>
        _vendor(i, name: name, verified: verified)
          ..['provides_home_service'] = true
          ..['accepts_online_payment'] = true;

    /// The cards of the list: the boxes with a gradient (the search box has none).
    Finder cards() => find.byWidgetPredicate((w) =>
        w is Container &&
        w.decoration is LiftedBoxDecoration &&
        (w.decoration as LiftedBoxDecoration).gradient != null);

    BoxDecoration decoOf(Element e) =>
        (e.widget as Container).decoration! as BoxDecoration;

    Color? textColor(WidgetTester tester, Finder text) =>
        tester.widget<Text>(text.first).style?.color;

    /// The fill of the nearest box round [inner].
    Color? fillAround(Finder inner) {
      final box = find.ancestor(of: inner, matching: find.byType(Container));
      for (final e in box.evaluate()) {
        final d = (e.widget as Container).decoration;
        if (d is BoxDecoration && d.color != null) return d.color;
      }
      return null;
    }

    Future<void> list(WidgetTester tester,
        {List<Map<String, dynamic>>? vendors,
        bool signedIn = false,
        ThemeData? theme}) async {
      await _pumpHome(
        tester,
        _Backend(vendors ??
            [
              full(1, 'Noor Wood Works', verified: true),
              full(2, 'Wani Furniture'),
              full(3, 'Pipe Masters'),
            ]),
        size: const Size(390, 2400),
        signedIn: signedIn,
        theme: theme,
        category: carpenter,
      );
    }

    testWidgets('every card has the same warm white, soft mint, fresh mint '
        'gradient, from top left to bottom right', (tester) async {
      await list(tester);
      final found = cards().evaluate().toList();
      expect(found, hasLength(3));
      final first = decoOf(found.first) as LiftedBoxDecoration;
      for (final e in found) {
        final d = decoOf(e) as LiftedBoxDecoration;
        final g = d.gradient! as LinearGradient;
        expect(g.colors, const [warmWhite, mintSoft, mintFresh]);
        expect(g.stops, const [0.0, 0.5, 1.0]);
        expect(g.begin, Alignment.topLeft);
        expect(g.end, Alignment.bottomRight);
        expect(d.color, isNull, reason: 'the colour comes from the gradient');
        // Rounded, a thin light border, a soft shadow.
        expect(d.borderRadius, BorderRadius.circular(22));
        expect(d.border, Border.all(color: line));
        expect(d.lift, isNotEmpty);
        // The very same as the first one: nothing differs card to card.
        expect(d, first);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('the chips are soft mint with dark green words', (tester) async {
      await list(tester);
      final card = cards().first;
      for (final chip in ['Home visit', 'Online pay']) {
        final words = find.descendant(of: card, matching: find.text(chip));
        expect(fillAround(words), const Color(0xFFD8EEDB), reason: chip);
        expect(textColor(tester, words), forest, reason: chip);
      }
    });

    testWidgets('the service and the place share one mint pill, with their '
        'icons; "See more" stays deep forest', (tester) async {
      await list(tester);
      final card = cards().first;
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);

      for (final words in ['Carpenter', 'Noorbagh']) {
        final text = inCard(find.text(words));
        final style = tester.widget<Text>(text).style!;
        expect(style.color, AppTheme.light.colorScheme.onSurface,
            reason: words);
        expect(style.fontWeight, FontWeight.w500, reason: words);
        expect(style.fontSize, AppText.secondary, reason: words);
        expect(fillAround(text), const Color(0xFFD8EEDB), reason: words);
      }
      for (final data in [
        Icons.home_work_outlined,
        Icons.location_on_outlined,
      ]) {
        final icon = tester.widget<Icon>(inCard(find.byIcon(data)));
        expect(icon.color, forest);
        expect(icon.size, 16);
      }

      expect(textColor(tester, inCard(find.text('Contact'))),
          const Color(0xFF607568));
      expect(textColor(tester, inCard(find.text('See more'))), forest);
    });

    testWidgets('however long the place is, it stays on one line with the '
        'service, in full, and every card is as tall', (tester) async {
      await tester.runAsync(_loadRoboto);
      const long = 'Chanapora Natipora Bypass Road Extension';
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final width in [320.0, 360.0, 411.0]) {
          final reason = '$width ${theme.brightness}';
          await _pumpHome(
            tester,
            _Backend([
              full(1, 'Noor Wood Works'),
              full(2, 'Wani Furniture and Interiors of Kashmir', verified: true)
                ..['localities'] = {'name': long},
              // No chips at all: it still has its "See more" line.
              _vendor(3, name: 'Pipe Masters'),
            ]),
            size: Size(width, 2400),
            theme: theme,
            category: carpenter,
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(cards(), findsNWidgets(3), reason: reason);

          final place = find.text(long);
          final words = tester.widget<Text>(place);
          expect(words.maxLines, 1, reason: reason);
          expect(words.softWrap, isFalse, reason: reason);
          expect(words.overflow, isNull, reason: 'no ellipsis, $reason');
          final line = tester.renderObject<RenderParagraph>(place);
          expect(line.didExceedMaxLines, isFalse, reason: reason);
          expect(line.size.width,
              greaterThanOrEqualTo(line.getMaxIntrinsicWidth(double.infinity)),
              reason: 'laid out whole, $reason');

          // All of it is drawn inside the card, on the service's own line.
          final card = tester.getRect(cards().at(1));
          final drawn = tester.getRect(place);
          final service = tester.getRect(find.descendant(
              of: cards().at(1), matching: find.text('Carpenter')));
          expect(drawn.left, greaterThan(service.right), reason: reason);
          expect(drawn.right, lessThanOrEqualTo(card.right - 14),
              reason: reason);
          expect(drawn.center.dy, moreOrLessEquals(service.center.dy),
              reason: reason);

          final heights = [
            for (var i = 0; i < 3; i++) tester.getSize(cards().at(i)).height,
          ];
          for (final h in heights) {
            expect(h, moreOrLessEquals(heights.first), reason: reason);
          }
          expect(find.text('See more'), findsNWidgets(3), reason: reason);
        }
      }
    });

    testWidgets('every card, and every service, gets the pill styled the '
        'same way', (tester) async {
      await _pumpHome(
        tester,
        _Backend([
          _vendor(1, name: 'A', service: 'plumber'),
          _vendor(2, name: 'B', service: 'plumber'),
        ])
          ..services = 3, // (so that the server names Plumber)
        size: const Size(390, 2400),
        category: const ProviderCategory(slug: 'plumber', name: 'Plumber'),
      );
      expect(cards(), findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final card = cards().at(i);
        final name =
            find.descendant(of: card, matching: find.text('Plumber'));
        expect(textColor(tester, name), AppTheme.light.colorScheme.onSurface);
        expect(fillAround(name), const Color(0xFFD8EEDB));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Unlock Contact is deep forest green with white words, and '
        'keeps its size', (tester) async {
      await list(tester, signedIn: true);
      final button = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Unlock Contact').first);
      expect(button.style!.backgroundColor!.resolve({}),
          const Color(0xFF086344));
      expect(button.style!.foregroundColor!.resolve({}), Colors.white);
      // The button's own (compact) size and rounding, as before.
      expect(button.style!.minimumSize!.resolve({}), const Size(0, 40));
      expect(button.style!.shape!.resolve({}),
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)));
      expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);
    });

    testWidgets('the search box is warm white; the district and locality '
        'filters are mint; All is solid forest, the others light',
        (tester) async {
      await list(tester);
      final search = find.byWidgetPredicate((w) =>
          w is Container &&
          w.decoration is LiftedBoxDecoration &&
          (w.decoration as LiftedBoxDecoration).gradient == null &&
          (w.decoration as LiftedBoxDecoration).color == warmWhite);
      expect(search, findsOneWidget);
      expect((tester.widget<Container>(search).decoration! as BoxDecoration).border,
          Border.all(color: line));

      for (final label in ['All districts', 'All localities']) {
        final words = find.text(label).first;
        expect(fillAround(words), mintSoft, reason: label);
        expect(textColor(tester, find.text(label)), forest, reason: label);
      }

      Material quick(String id) => tester.widget<Material>(find
          .ancestor(
              of: find.byKey(ValueKey('provider-filter-$id')),
              matching: find.byType(Material))
          .first);
      expect(quick('all').color, forest);
      expect(textColor(tester, find.text('All')), Colors.white);
      expect(quick('verified').color, warmWhite);
      expect(quick('name').color, warmWhite);
      final border = tester
          .widget<Container>(find.descendant(
              of: find.byKey(const ValueKey('provider-filter-verified')),
              matching: find.byType(Container)))
          .decoration! as BoxDecoration;
      expect(border.border, Border.all(color: line));
    });

    testWidgets('a card on its way has the same look', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: ProviderCardSkeleton()),
      ));
      final d = tester
          .widget<Container>(find
              .descendant(
                  of: find.byType(ProviderCardSkeleton),
                  matching: find.byType(Container))
              .first)
          .decoration! as BoxDecoration;
      expect(d.gradient, ProviderListColors.lightCardGradient);
      expect(d.border, Border.all(color: line));
      expect(d.borderRadius, BorderRadius.circular(22));
    });

    testWidgets('the dark theme keeps its forest greens: no mint, the same '
        'gradient on every card', (tester) async {
      await list(tester, signedIn: true, theme: AppTheme.dark);
      final found = cards().evaluate().toList();
      expect(found, hasLength(3));
      final first = (decoOf(found.first).gradient! as LinearGradient);
      for (final e in found) {
        final g = decoOf(e).gradient! as LinearGradient;
        expect(g, first);
        for (final c in g.colors) {
          // Dark and green, nothing like the light theme's mint.
          expect(c.computeLuminance(), lessThan(0.06));
          expect(c.g, greaterThan(c.r));
        }
      }
      final button = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Unlock Contact').first);
      expect(button.style!.backgroundColor!.resolve({}), AppColors.primary);
      expect(tester.takeException(), isNull);
    });

    testWidgets('they hold at a small screen with large text, and in every '
        'language', (tester) async {
      for (final (size, lang, scale) in [
        (const Size(320, 640), 'en', 1.0),
        (const Size(320, 640), 'hi', 1.6),
        (const Size(360, 780), 'ur', 1.3),
        (const Size(900, 1200), 'en', 1.0),
      ]) {
        await _pumpHome(
          tester,
          _Backend([full(1, 'Noor Wood Works Of Kashmir And Beyond')]),
          size: size,
          textScale: scale,
          locale: Locale(lang),
          signedIn: true,
          category: carpenter,
        );
        expect(tester.takeException(), isNull, reason: '$size $lang x$scale');
        expect(cards(), findsOneWidget);
      }
    });
  });

  group('the services heading: Filters, Sort and View All', () {
    final filtersButton = find.byKey(const ValueKey('home-filters'));
    final sortButton = find.byKey(const ValueKey('home-sort'));

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await _settle(tester);
    }

    String badge(WidgetTester tester) {
      final b = tester.widget<Badge>(
          find.descendant(of: filtersButton, matching: find.byType(Badge)));
      return b.isLabelVisible ? (b.label! as Text).data! : '';
    }

    testWidgets('heading, subtitle, and a sheet with district and locality '
        'only; Apply keeps the choice and Reset clears it', (tester) async {
      final backend = _Backend(mixed())..services = 3;
      await _pumpHome(tester, backend);
      expect(find.text('Popular Service Categories'), findsOneWidget);
      expect(find.text('Explore services, filter and sort as per your need.'),
          findsOneWidget);
      expect(find.text('Our services'), findsNothing);
      expect(badge(tester), '');

      await tap(tester, filtersButton);
      expect(find.text('District'), findsOneWidget);
      expect(find.text('Locality'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);
      expect(find.text('Apply'), findsOneWidget);
      for (final other in [
        'Verified providers only',
        'Saved providers only',
        'Sort by',
        'Show results',
      ]) {
        expect(find.text(other), findsNothing, reason: other);
      }
      await tap(tester, find.text('Apply'));

      await _filterHome(tester, 'Srinagar', 'Noorbagh');
      expect(badge(tester), '2');

      // Left without Apply: nothing changes.
      await tap(tester, filtersButton);
      await tap(tester, find.text('Reset'));
      await tester.tapAt(const Offset(10, 10));
      await _settle(tester);
      expect(badge(tester), '2');

      // The next service opens in that area.
      await _open(tester, 'carpenter');
      expect(backend.asked.last['locality_id'], 'eq.loc-1');
      await _back(tester);

      await _reach(tester, filtersButton);
      await _settle(tester);
      await tap(tester, filtersButton);
      await tap(tester, find.text('Reset'));
      await tap(tester, find.text('Apply'));
      expect(badge(tester), '');
      await _open(tester, 'carpenter');
      expect(backend.asked.last.containsKey('locality_id'), isFalse);
      expect(backend.asked.last.containsKey('localities.district_id'), isFalse);
      expect(tester.takeException(), isNull);
    });

    for (final (choice, order, chip) in [
      (
        'Verified first',
        'is_verified.desc.nullslast,created_at.desc',
        'verified-first'
      ),
      ('Name A–Z', 'business_name.asc,id.asc', 'name'),
      ('Newest', 'created_at.desc', 'all'),
    ]) {
      testWidgets('Sort "$choice" orders the list opened from Home',
          (tester) async {
        final backend = _Backend(mixed())..services = 3;
        await _pumpHome(tester, backend);
        await tap(tester, sortButton);
        // Three orders, each on something businesses really have.
        expect(find.byType(CheckedPopupMenuItem<String>), findsNWidgets(3));
        await tap(
            tester,
            find.widgetWithText(CheckedPopupMenuItem<String>, choice));
        expect(find.text('Sort: $choice'), findsOneWidget);
        expect(backend.asked, isEmpty, reason: 'Home lists nothing');

        await _open(tester, 'carpenter');
        expect(backend.asked.last['order'], order);
        expect(find.byKey(ValueKey('provider-filter-$chip')), findsOneWidget);
        // Its chip, tapped again, goes back to the newest.
        if (chip != 'all') {
          await _tapFilter(tester, chip);
          expect(backend.asked.last['order'], 'created_at.desc');
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Apply stays above the phone\'s navigation buttons',
        (tester) async {
      await _pumpHome(tester, _Backend(mixed())..services = 3,
          size: const Size(411, 731));
      tester.view.padding = const FakeViewPadding(bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(bottom: 48);
      addTearDown(tester.view.reset);
      await _settle(tester);
      await _reach(tester, filtersButton);
      await _settle(tester);
      await tap(tester, filtersButton);
      expect(tester.getRect(find.byType(ElevatedButton).last).bottom,
          lessThanOrEqualTo(731 - 48));
      expect(tester.takeException(), isNull);
    });

    testWidgets('View All opens every service, Show less closes them',
        (tester) async {
      final backend = _Backend(mixed())..services = 40;
      await _pumpHome(tester, backend, size: const Size(390, 6000));
      final cards = find.byType(CategoryThumbnail);
      final collapsed = cards.evaluate().length;
      await tap(tester, find.text('View All'));
      expect(cards.evaluate().length, greaterThan(collapsed));
      await tap(tester, find.text('Show less'));
      expect(cards.evaluate().length, collapsed);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the pinned bar keeps the filters within reach once the '
        'heading has scrolled away', (tester) async {
      final backend = _Backend(mixed())..services = 40;
      await _pumpHome(tester, backend);
      await tap(tester, find.text('View All'));
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
      await _settle(tester);
      await tap(tester, find.byKey(const ValueKey('sticky-filters')));
      expect(find.text('District'), findsOneWidget);
      expect(find.text('Apply'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing overflows with the count on Filters', (tester) async {
      for (final width in [320.0, 360.0, 411.0]) {
        for (final scale in [1.0, 1.3]) {
          await _pumpHome(tester, _Backend(mixed())..services = 3,
              size: Size(width, 2400), textScale: scale);
          await _filterHome(tester, 'Srinagar', 'Noorbagh');
          await _reach(tester, sortButton);
          await _settle(tester);
          await tap(tester, sortButton);
          await tap(
              tester, find.byType(CheckedPopupMenuItem<String>).at(1));
          expect(badge(tester), '2');
          for (final control in [
            filtersButton,
            sortButton,
            find.byKey(const ValueKey('home-view-all')),
          ]) {
            final rect = tester.getRect(control);
            expect(rect.left, greaterThanOrEqualTo(0), reason: '$width x$scale');
            expect(rect.right, lessThanOrEqualTo(width),
                reason: '$width x$scale');
          }
          expect(tester.takeException(), isNull, reason: '$width x$scale');
        }
      }
    });

    for (final locale in ['en', 'hi', 'ur']) {
      testWidgets('nothing overflows on small phones ($locale)',
          (tester) async {
        for (final width in [320.0, 360.0, 411.0]) {
          for (final scale in [1.0, 1.3, 2.0]) {
            await _pumpHome(tester, _Backend(mixed())..services = 3,
                size: Size(width, 2400),
                textScale: scale,
                locale: Locale(locale));
            await tap(tester, sortButton);
            await tap(
                tester,
                find.byType(CheckedPopupMenuItem<String>).at(1));
            expect(tester.takeException(), isNull,
                reason: '$locale $width x$scale');
            for (final control in [
              filtersButton,
              sortButton,
              find.byKey(const ValueKey('home-view-all')),
            ]) {
              final rect = tester.getRect(control);
              expect(rect.left, greaterThanOrEqualTo(0),
                  reason: '$locale $width x$scale');
              expect(rect.right, lessThanOrEqualTo(width),
                  reason: '$locale $width x$scale');
            }
          }
        }
      });
    }
  });
}
