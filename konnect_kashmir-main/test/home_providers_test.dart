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
import 'package:konnect_kashmir/services/customer_location.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Home tab: under the services, the providers are a row to swipe, with
/// "View all" opening the whole list in the same place.

// ── A fake network: only the providers list and the services answer. ─────────

typedef _Reply = ({int status, String body});

class _FakeOverrides extends HttpOverrides {
  final _Reply Function(Uri uri) respond;
  _FakeOverrides(this.respond);
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient(respond);
}

class _FakeClient implements HttpClient {
  _FakeClient(this.respond);
  final _Reply Function(Uri uri) respond;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(respond(url));
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.reply);
  final _Reply reply;
  @override
  HttpHeaders get headers => _FakeHeaders(const {});
  @override
  void add(List<int> data) {}
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();
  @override
  Future<HttpClientResponse> close() async => _FakeResponse(reply);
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

Map<String, dynamic> _vendor(int i, {String? name, bool verified = false}) => {
  'id': 'v$i',
  'business_name': name ?? 'Vendor $i',
  'service_type': 'carpenter',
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

/// The providers list answers with a page of [list]; what it was asked is kept.
class _Backend {
  _Backend(this.list);
  final List<Map<String, dynamic>> list;
  final List<Map<String, String>> asked = [];
  bool fails = false;

  /// How many services there are; the first one is Carpenter.
  int services = 1;

  _Reply respond(Uri uri) {
    if (uri.path.endsWith('/service_categories')) {
      return (
        status: 200,
        body: jsonEncode([
          {'slug': 'carpenter', 'name': 'Carpenter', 'group_key': 'home_repair'},
          for (var i = 1; i < services; i++)
            {
              'slug': 's$i',
              'name': 'Service $i',
              'group_key': 'home_repair',
              'display_order': i,
            },
        ]),
      );
    }
    if (!uri.path.endsWith('/vendors_public')) return (status: 404, body: '{}');
    asked.add(uri.queryParameters);
    if (fails) return (status: 500, body: '{}');
    final offset = int.parse(uri.queryParameters['offset'] ?? '0');
    final limit = int.parse(uri.queryParameters['limit'] ?? '20');
    return (
      status: 200,
      body: jsonEncode(list.skip(offset).take(limit).toList()),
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
}) async {
  _current = backend;
  if (!_installed) {
    HttpOverrides.global = _FakeOverrides((uri) => _current.respond(uri));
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
        home: shell ? const MainShell() : const CustomerScreen(),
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

/// The page's own (up and down) list.
Finder _page() => find
    .descendant(
      of: find.byType(CustomerScreen),
      matching: find.byType(Scrollable),
    )
    .first;

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_page()).position;

Future<void> _tapFilter(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(ValueKey('home-filter-$id')));
  await _settle(tester);
}

const _viewAll = ValueKey('home-view-all');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDownAll(() => HttpOverrides.global = null);

  List<Map<String, dynamic>> many(int n) => [
    for (var i = 1; i <= n; i++) _vendor(i),
  ];

  testWidgets('Home shows the services, then the providers side by side, then '
      'how it works', (tester) async {
    await _pumpHome(tester, _Backend(many(3)), size: const Size(390, 2000));

    expect(find.text('Local providers'), findsOneWidget);
    expect(find.text('Popular local service providers'), findsOneWidget);
    expect(find.text('3 providers'), findsNothing);
    expect(find.text('View all'), findsOneWidget);

    final first = tester.getTopLeft(find.text('Vendor 1'));
    final second = tester.getTopLeft(find.text('Vendor 2'));
    expect(second.dy, first.dy, reason: 'one row');
    expect(second.dx, greaterThan(first.dx + 200));

    final y = [
      for (final t in [
        'Our services',
        'Local providers',
        'Vendor 1',
        'Getting started is easy',
      ])
        tester.getTopLeft(find.text(t)).dy,
    ];
    expect(y, [...y]..sort());
    for (final t in ['Discover', 'Compare', 'Connect']) {
      expect(find.text(t), findsOneWidget);
    }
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

  testWidgets('with no location known, the greeting stays; no place is made up',
      (tester) async {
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

  testWidgets('tapping a service brings its providers up the screen, even from '
      'the top of a long list of services', (tester) async {
    final backend = _Backend(many(3))..services = 40;
    await _pumpHome(tester, backend, shell: true);
    await tester.tap(find.text('Show all'));
    await _settle(tester);

    await tester.tap(find.text('Carpenter').first);
    await _settle(tester);

    expect(backend.asked.last['service_type'], contains('carpenter'));
    expect(_position(tester).pixels, greaterThan(500));
    expect(
      tester.getTopLeft(find.text('Local providers')).dy,
      inInclusiveRange(0, 844 / 2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the row swipes, and its cards are all the same height', (
    tester,
  ) async {
    final list = many(4);
    list[1] = _vendor(2, name: 'A Very Long Business Name That Needs Two Lines')
      ..['experience_years'] = 12
      ..['provides_home_service'] = true;
    await _pumpHome(tester, _Backend(list));

    final heights = {
      for (final id in ['v1', 'v2', 'v3', 'v4'])
        tester.getSize(find.byKey(ValueKey('home-card-$id'))).height.round(),
    };
    expect(heights, hasLength(1));

    final before = tester.getTopLeft(find.text('Vendor 3')).dx;
    await tester.drag(find.text('Vendor 1'), const Offset(-500, 0));
    await _settle(tester);
    expect(tester.getTopLeft(find.text('Vendor 3')).dx, lessThan(before - 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the row holds ten; "View all" opens the whole list here, and '
      '"View less" closes it', (tester) async {
    await _pumpHome(tester, _Backend(many(15)), size: const Size(390, 6000));
    expect(find.text('Vendor 10'), findsOneWidget);
    expect(find.text('Vendor 11'), findsNothing);

    await tester.tap(find.byKey(_viewAll));
    await _settle(tester);
    expect(find.text('Vendor 15'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Vendor 2')).dy,
      greaterThan(tester.getTopLeft(find.text('Vendor 1')).dy),
      reason: 'one under another',
    );
    // The services stay where they are, above; how it works gives way.
    expect(
      tester.getTopLeft(find.text('Our services')).dy,
      lessThan(tester.getTopLeft(find.text('Local providers')).dy),
    );
    expect(find.text('Getting started is easy'), findsNothing);

    await tester.tap(find.text('View less'));
    await _settle(tester);
    expect(find.text('Vendor 11'), findsNothing);
    expect(find.text('Getting started is easy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back closes the opened list before anything else', (
    tester,
  ) async {
    await _pumpHome(tester, _Backend(many(15)), shell: true);
    await tester.tap(find.byKey(_viewAll));
    await _settle(tester);
    _position(tester).jumpTo(700);
    await _settle(tester);

    expect(await tester.binding.handlePopRoute(), isTrue, reason: 'held');
    await _settle(tester);
    expect(_position(tester).pixels, 0);
    expect(find.text('View all'), findsOneWidget);
    expect(find.text('Vendor 1'), findsOneWidget);
  });

  testWidgets('only the opened list fetches further pages', (tester) async {
    final backend = _Backend(many(45));
    await _pumpHome(tester, backend);
    Iterable<String?> offsets() => backend.asked.map((q) => q['offset']);

    _position(tester).jumpTo(_position(tester).maxScrollExtent);
    await _settle(tester);
    expect(offsets(), isNot(contains('20')));

    _position(tester).jumpTo(0);
    await _settle(tester);
    await tester.tap(find.byKey(_viewAll));
    await _settle(tester);
    for (var i = 0; i < 3; i++) {
      _position(tester).jumpTo(_position(tester).maxScrollExtent);
      await _settle(tester);
    }
    expect(offsets(), containsAll(['20', '40']));
  });

  testWidgets("the quick choices use the list's own filter and order", (
    tester,
  ) async {
    final backend = _Backend(many(3));
    await _pumpHome(tester, backend);
    Map<String, String> last() => backend.asked.last;

    await _tapFilter(tester, 'verified');
    expect(last()['is_verified'], 'eq.true');
    expect(last()['order'], 'created_at.desc');
    // The chip says it; there is no second "Verified only" tag to clear.
    expect(find.text('Verified only'), findsNothing);

    await _tapFilter(tester, 'experienced');
    expect(last()['is_verified'], 'eq.true');
    expect(last()['order'], 'experience_years.desc.nullslast');

    await _tapFilter(tester, 'all');
    expect(last()['is_verified'], isNull);
    expect(last()['order'], 'created_at.desc');

    final requests = backend.asked.length;
    await _tapFilter(tester, 'all');
    expect(backend.asked.length, requests, reason: 'already picked');
  });

  testWidgets('when the list cannot be loaded there is a retry, and nothing '
      'to "View all"', (tester) async {
    final backend = _Backend(many(3))..fails = true;
    await _pumpHome(tester, backend, size: const Size(390, 2000));
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byKey(_viewAll), findsNothing);
    expect(find.text('Our services'), findsOneWidget);

    backend.fails = false;
    await tester.tap(find.text('Retry'));
    await _settle(tester);
    expect(find.text('Vendor 1'), findsOneWidget);
    expect(find.byKey(_viewAll), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing overflows: small and wide screens, large text, three '
      'languages, both themes', (tester) async {
    final list = [
      _vendor(
          1,
          name: 'Kashmir Electrical Works and Home Repairs',
          verified: true,
        )
        ..['experience_years'] = 12
        ..['min_price'] = 500
        ..['provides_home_service'] = true
        ..['accepts_online_payment'] = true,
      _vendor(2),
    ];
    // A long place name above the headline, too.
    SharedPreferences.setMockInitialValues({
      'cust_lat': 34.0712,
      'cust_lng': 74.8105,
      'cust_loc_at': DateTime.now().millisecondsSinceEpoch,
      'cust_place_spot': '34.07,74.81',
      'cust_place': 'Sanat Nagar Housing Colony Extension, Srinagar',
    });
    // Real letter widths: the test font is far wider than any phone's.
    await tester.runAsync(_loadRoboto);
    for (final (size, locale, theme, scale) in [
      (const Size(320, 640), const Locale('en'), AppTheme.light, 1.0),
      (const Size(320, 640), const Locale('hi'), AppTheme.dark, 1.6),
      (const Size(360, 780), const Locale('ur'), AppTheme.light, 1.3),
      (const Size(430, 932), const Locale('en'), AppTheme.dark, 2.0),
      (const Size(900, 1200), const Locale('ur'), AppTheme.dark, 1.0),
    ]) {
      await _pumpHome(
        tester,
        _Backend(list),
        size: size,
        locale: locale,
        theme: theme,
        textScale: scale,
      );
      final why = '${size.width} ${locale.languageCode} x$scale';
      expect(tester.takeException(), isNull, reason: why);
      // Down to the end of the page, so that everything is laid out.
      for (var i = 0; i < 12; i++) {
        _position(tester).jumpTo(
          (_position(tester).pixels + 300).clamp(
            0.0,
            _position(tester).maxScrollExtent,
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: why);
      }
    }
  });
}
