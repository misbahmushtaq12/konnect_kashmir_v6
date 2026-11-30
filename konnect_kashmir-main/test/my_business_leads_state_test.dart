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
import 'package:konnect_kashmir/screens/my_business/business_facts.dart';
import 'package:konnect_kashmir/screens/my_business/dashboard_parts.dart';
import 'package:konnect_kashmir/screens/my_business/lead_card.dart';
import 'package:konnect_kashmir/screens/my_business/leads_screen.dart';
import 'package:konnect_kashmir/screens/my_business_tab.dart';
import 'package:konnect_kashmir/screens/vendor_screen.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/app_widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// My Business as a dashboard. Everything on it comes from what the server
/// answers; these tests give the answers and check nothing else appears.

// ── A fake network: the app's own HTTP client talks to this, nothing goes out ─

class _FakeHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient();
}

class _FakeClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(method, url);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.method, this.uri);
  @override
  final String method;
  @override
  final Uri uri;
  final List<int> _sent = [];
  @override
  HttpHeaders get headers => _FakeHeaders();
  @override
  void add(List<int> data) => _sent.addAll(data);
  @override
  Future addStream(Stream<List<int>> stream) => stream.forEach(_sent.addAll);
  @override
  Future<HttpClientResponse> close() async {
    final (status, body) =
        await _server.answer(method, uri, utf8.decode(_sent));
    return _FakeResponse(status, body);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void forEach(void Function(String name, List<String> values) action) =>
      action('content-type', ['application/json; charset=utf-8']);
  @override
  String? value(String name) => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.statusCode, String body) : _bytes = utf8.encode(body);
  final List<int> _bytes;
  @override
  final int statusCode;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int> event)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(_bytes).listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  int get contentLength => -1;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  String get reasonPhrase => 'OK';
  @override
  HttpHeaders get headers => _FakeHeaders();
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ── What the server holds ───────────────────────────────────────────────────

String _ago(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

Map<String, dynamic> _business(
  String id,
  String name, {
  bool approved = true,
  String? description = 'Fine work.',
  String? address = 'Lane 4, Rajbagh',
  String type = 'bakery',
}) =>
    {
      'id': id,
      'business_name': name,
      'service_type': type,
      'is_approved': approved,
      'is_verified': false,
      'description': description,
      'address': address,
      'phone': '9000000001',
      'localities': {'name': 'Rajbagh'},
    };

Map<String, dynamic> _lead(
  String id,
  String name,
  String vendor, {
  Duration? age = const Duration(hours: 2),
  String? phone,
}) =>
    {
      'lead_user_id': id,
      'name': name,
      'vendor_id': vendor,
      if (age != null) 'created_at': _ago(age),
      'revealed': phone != null,
      if (phone != null) 'phone': phone,
    };

class _Server {
  List<Map<String, dynamic>> businesses = [];
  List<Map<String, dynamic>> leads = [];
  bool leadsFail = false;
  String? revealRefusal;

  /// While set, the leads are not answered yet.
  Completer<void>? leadsGate;
  final List<String> calls = [];
  final List<Map<String, dynamic>> reveals = [];

  int count(String what) => calls.where((c) => c == what).length;

  Future<(int, String)> answer(String method, Uri url, String sent) async {
    calls.add('$method ${url.path}');
    switch (url.path) {
      case '/rest/v1/vendors':
        return (200, jsonEncode(businesses));
      case '/functions/v1/get-lead-names':
        await leadsGate?.future;
        if (leadsFail) return (500, '{"error":"boom"}');
        // (A fresh copy each time, as a server gives.)
        return (200, jsonEncode({'success': true, 'leads': leads}));
      case '/functions/v1/reveal-lead-phone':
        reveals.add(jsonDecode(sent) as Map<String, dynamic>);
        if (revealRefusal != null) {
          return (400, jsonEncode({'error': revealRefusal}));
        }
        return (200, jsonEncode({'success': true, 'phone': '9123456780'}));
    }
    return (404, '{}');
  }
}

_Server _server = _Server();

/// The balance the app would have heard from the server.
class _Balance extends LiveSync {
  _Balance(this.value) : super(AuthProvider());
  int? value;
  @override
  int? get credits => value;
  @override
  Future<int?> refreshCredits({bool force = false}) async => value;
}

/// The tab as the bottom bar keeps it: always built, hidden while another shows.
class _Host extends StatelessWidget {
  const _Host(this.active);
  final ValueNotifier<bool> active;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: active,
        builder: (_, on, __) =>
            Offstage(offstage: !on, child: MyBusinessTab(isActive: on)),
      );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<ValueNotifier<bool>> _open(
  WidgetTester tester, {
  int? credits = 10,
  Size size = const Size(390, 2400),
  Locale locale = const Locale('en'),
  ThemeData? theme,
  double textScale = 1,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final auth = AuthProvider();
  await auth.setSession('token', 'user-1', phone: '9999999999', role: 'vendor');
  final active = ValueNotifier<bool>(true);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<LiveSync>.value(value: _Balance(credits)),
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
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: _Host(active)),
    ),
  ));
  await _settle(tester);
  return active;
}

/// Real letter widths: the test font is far wider than any phone's.
Future<void> _loadRoboto() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final name in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes = File('$dir/Roboto-$name.ttf').readAsBytes();
    loader.addFont(bytes.then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

/// The figure shown on a stat tile.
String _stat(WidgetTester tester, String id) {
  final texts = tester.widgetList<Text>(find.descendant(
      of: find.byKey(ValueKey('stat-$id')), matching: find.byType(Text)));
  return texts.first.data!;
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

/// The "Get Lead" button of the lead called [name].
Finder _getLeadFor(String name) => find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(LeadCard)),
      matching: find.byType(ElevatedButton),
    );

/// Alpha: five leads (one open), two of them older than a week. Beta: one.
void _twoBusinesses() {
  _server
    ..businesses = [
      _business('b1', 'Alpha Bakery'),
      _business('b2', 'Beta Tailors', type: 'tailor'),
    ]
    ..leads = [
      _lead('u1', 'Asif', 'b1', age: const Duration(days: 3)),
      _lead('u2', 'Bilal', 'b1',
          age: const Duration(hours: 1), phone: '9876543210'),
      _lead('u3', 'Chand', 'b1', age: const Duration(days: 20)),
      _lead('u4', 'Danish', 'b1', age: const Duration(hours: 5)),
      _lead('u5', 'Ehsan', 'b1', age: const Duration(days: 40)),
      _lead('u6', 'Farooq', 'b2'),
    ];
}

void main() {
  setUpAll(() async {
    await _loadRoboto();
    HttpOverrides.global = _FakeHttp();
  });
  tearDownAll(() => HttpOverrides.global = null);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _server = _Server();
  });

  group('the figures and the latest leads', () {
    testWidgets('are counted from what the server sent', (tester) async {
      _twoBusinesses();
      await _open(tester);

      expect(_stat(tester, 'all'), '5');
      expect(_stat(tester, 'recent'), '3', reason: '1 h, 5 h and 3 days old');
      expect(_stat(tester, 'not-opened'), '4', reason: 'Bilal is open already');

      expect(find.text('Latest leads'), findsOneWidget);
      // The three newest, newest first; the rest are behind "See all".
      final y = [
        for (final n in ['Bilal', 'Danish', 'Asif'])
          tester.getTopLeft(find.text(n)).dy,
      ];
      expect(y, [...y]..sort());
      expect(find.text('Chand'), findsNothing);
      expect(find.text('Farooq'), findsNothing, reason: "the other business's");
      expect(find.text('See all (5)'), findsOneWidget);
      expect(find.text('+91  9876543210'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leads with no date: no weekly figure, no made-up time',
        (tester) async {
      _server
        ..businesses = [_business('b1', 'Alpha Bakery')]
        ..leads = [
          _lead('u1', 'Asif', 'b1', age: null),
          _lead('u2', 'Bilal', 'b1'),
        ];
      await _open(tester);

      expect(_stat(tester, 'all'), '2');
      expect(find.byKey(const ValueKey('stat-recent')), findsNothing);
      expect(find.text('Latest leads'), findsNothing,
          reason: 'which are latest is not known');
      expect(find.textContaining('just now'), findsNothing);
      // The server's own order.
      expect(
        tester.getTopLeft(find.text('Asif')).dy,
        lessThan(tester.getTopLeft(find.text('Bilal')).dy),
      );
      final asif = find.ancestor(
          of: find.text('Asif'), matching: find.byType(LeadCard));
      expect(
        find.descendant(
            of: asif, matching: find.byIcon(Icons.access_time_rounded)),
        findsNothing,
      );
    });

    testWidgets('while the leads are on their way: shapes, not zeros',
        (tester) async {
      _twoBusinesses();
      _server.leadsGate = Completer<void>();
      await _open(tester);

      expect(find.byKey(const ValueKey('stat-all')), findsOneWidget);
      expect(
        find.descendant(
            of: find.byType(StatRow), matching: find.byType(Skeleton)),
        findsNWidgets(3),
      );
      expect(find.text('0'), findsNothing);
      expect(find.text('No leads yet'), findsNothing);

      _server.leadsGate!.complete();
      await _settle(tester);
      expect(_stat(tester, 'all'), '5');
    });

    testWidgets('the leads cannot be loaded: it says so, with no figures; '
        'Retry brings them', (tester) async {
      _twoBusinesses();
      _server.leadsFail = true;
      await _open(tester);

      expect(find.text('Could not load your leads.'), findsOneWidget);
      expect(find.byType(StatRow), findsNothing);
      expect(find.text('No leads yet'), findsNothing);
      expect(find.text('Alpha Bakery'), findsWidgets);

      _server.leadsFail = false;
      await _tapKey(tester, 'retry-leads');
      expect(_stat(tester, 'all'), '5');
      expect(find.text('Could not load your leads.'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a later refresh that fails keeps the leads already shown',
        (tester) async {
      _twoBusinesses();
      final active = await _open(tester);
      _server.leadsFail = true;
      active.value = false;
      await _settle(tester);
      active.value = true;
      await _settle(tester);
      expect(_stat(tester, 'all'), '5');
      expect(find.text('Danish'), findsOneWidget);
    });

    testWidgets('a business with no leads says so', (tester) async {
      _server.businesses = [_business('b1', 'Alpha Bakery')];
      await _open(tester);
      expect(_stat(tester, 'all'), '0');
      expect(find.text('No leads yet'), findsOneWidget);
      expect(find.byKey(const ValueKey('see-all-leads')), findsNothing);
    });

    testWidgets('a lead that names no business: shown under each, and the '
        'screen says so', (tester) async {
      _twoBusinesses();
      _server.leads = [
        {'lead_user_id': 'u9', 'name': 'Gulzar', 'created_at': _ago(Duration.zero)},
      ];
      await _open(tester);
      expect(find.text('Gulzar'), findsOneWidget);
      expect(find.textContaining('do not say which business'), findsOneWidget);
    });
  });

  group('several businesses', () {
    testWidgets('a button each, with the leads still to open; picking one '
        'shows its own', (tester) async {
      _twoBusinesses();
      await _open(tester);
      final b1 = find.byKey(const ValueKey('business-chip-b1'));
      final b2 = find.byKey(const ValueKey('business-chip-b2'));
      expect(find.descendant(of: b1, matching: find.text('4')), findsOneWidget);
      expect(find.descendant(of: b2, matching: find.text('1')), findsOneWidget);

      await tester.tap(b2);
      await _settle(tester);
      expect(_stat(tester, 'all'), '1');
      expect(find.text('Farooq'), findsOneWidget);
      expect(find.text('Danish'), findsNothing);
    });

    testWidgets('leaving the tab and coming back keeps the picked business and '
        'asks nothing while away', (tester) async {
      _twoBusinesses();
      final active = await _open(tester);
      await _tapKey(tester, 'business-chip-b2');

      final before = List.of(_server.calls);
      active.value = false;
      await _settle(tester);
      expect(_server.calls, before);

      active.value = true;
      await _settle(tester);
      final added = _server.calls.sublist(before.length);
      expect(added.where((c) => c == 'GET /rest/v1/vendors'), hasLength(1));
      expect(added.where((c) => c == 'POST /functions/v1/get-lead-names'),
          hasLength(1));
      expect(added.length, 2);
      expect(find.text('Farooq'), findsOneWidget);
    });

    testWidgets('a business that has just been added is the one shown',
        (tester) async {
      _twoBusinesses();
      final active = await _open(tester);
      await _tapKey(tester, 'business-chip-b2');
      _server.businesses.insert(0, _business('b3', 'Gamma Dairy'));
      active.value = false;
      await _settle(tester);
      active.value = true;
      await _settle(tester);
      expect(
        find.descendant(
            of: find.byType(BusinessHero), matching: find.textContaining('Gamma')),
        findsOneWidget,
      );
    });

    testWidgets('one business: no row of buttons', (tester) async {
      _server.businesses = [_business('b1', 'Alpha Bakery')];
      await _open(tester);
      expect(find.byType(BusinessSwitcher), findsNothing);
    });
  });

  group('opening a contact', () {
    testWidgets('asks once, for that lead and business, shows the number and '
        'updates the figures', (tester) async {
      _twoBusinesses();
      await _open(tester);

      await tester.tap(_getLeadFor('Danish'));
      await tester.tap(_getLeadFor('Danish'), warnIfMissed: false);
      await _settle(tester);
      expect(_server.reveals, hasLength(1));
      expect(_server.reveals.single['lead_user_id'], 'u4');
      expect(_server.reveals.single['vendorId'], 'b1');
      expect(find.textContaining('9123456780'), findsWidgets);

      expect(find.byType(BottomSheet), findsOneWidget, reason: 'one sheet');
      // Close the sheet.
      await tester.tap(find.byIcon(Icons.close));
      await _settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('+91  9123456780'), findsOneWidget);
      expect(_stat(tester, 'not-opened'), '3');
      expect(_getLeadFor('Danish'), findsNothing);
    });

    testWidgets("refused: the server's reason is shown and nothing changes",
        (tester) async {
      _twoBusinesses();
      _server.revealRefusal = 'Not enough credits';
      await _open(tester);
      await tester.tap(_getLeadFor('Danish'));
      await _settle(tester);
      expect(find.text('Not enough credits'), findsOneWidget);
      expect(_stat(tester, 'not-opened'), '4');
      expect(_getLeadFor('Danish'), findsOneWidget);
    });

    testWidgets('a number opened before stays after leaving the tab, with no '
        'second request', (tester) async {
      _twoBusinesses();
      final active = await _open(tester);
      active.value = false;
      await _settle(tester);
      active.value = true;
      await _settle(tester);
      expect(find.text('+91  9876543210'), findsOneWidget);
      expect(_server.reveals, isEmpty);
    });
  });

  group('the full list', () {
    testWidgets('"See all" has every lead of this business, with filters',
        (tester) async {
      _twoBusinesses();
      await _open(tester);
      await _tapKey(tester, 'see-all-leads');

      expect(find.byType(LeadsScreen), findsOneWidget);
      for (final n in ['Asif', 'Bilal', 'Chand', 'Danish', 'Ehsan']) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.text('Farooq'), findsNothing);
      expect(find.text('All (5)'), findsOneWidget);
      expect(find.text('Not opened (4)'), findsOneWidget);
      expect(find.text('Opened (1)'), findsOneWidget);

      await _tapKey(tester, 'leads-filter-opened');
      expect(find.text('Bilal'), findsOneWidget);
      expect(find.text('Danish'), findsNothing);
      // An opened lead: its number, with Call and WhatsApp.
      expect(find.text('+91  9876543210'), findsOneWidget);
      expect(find.byTooltip('Call'), findsOneWidget);
      expect(find.byTooltip('Chat on WhatsApp'), findsOneWidget);
      expect(find.text('Get Lead'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the look: one bar of three equal filters, and "Get Lead" '
        'beside each name', (tester) async {
      await tester.runAsync(_loadRoboto);
      _twoBusinesses();
      // (430 wide: the test tool's button letters are about half as wide again
      // as a phone's.)
      await _open(tester, size: const Size(430, 1400));
      await _tapKey(tester, 'see-all-leads');

      final parts = [
        for (final f in ['all', 'notOpened', 'opened'])
          tester.getRect(find.byKey(ValueKey('leads-filter-$f'))),
      ];
      expect({for (final r in parts) r.top.round()}, hasLength(1));
      expect({for (final r in parts) r.width.round()}, hasLength(1));
      expect(parts.last.right, lessThanOrEqualTo(430 - 16));

      // The button is on the right of the name, in the same slim row.
      final name = tester.getRect(find.text('Danish'));
      final button = tester.getRect(_getLeadFor('Danish'));
      expect(button.left, greaterThan(name.right));
      expect((button.center.dy - name.center.dy).abs(), lessThan(24));
      final card = tester.getRect(find.ancestor(
          of: find.text('Danish'), matching: find.byType(LeadCard)));
      expect(card.height, lessThan(90));
      expect(find.text('Revealing a contact costs 1 credit.'), findsOneWidget);

      // A long name is shown whole on an ordinary 360 px phone. (The test
      // tool draws button text far wider than a phone does, so here the button
      // may move under the name; either way nothing is cut or overflows.)
      _server.leads.add(_lead('u7', 'Bhat Mahammad Hussain', 'b1'));
      await _open(tester, size: const Size(360, 1600));
      await _tapKey(tester, 'see-all-leads');
      final long = find.text('Bhat Mahammad Hussain');
      expect(
          tester.renderObject<RenderParagraph>(long).didExceedMaxLines, isFalse);
      expect(
        tester.getRect(_getLeadFor('Bhat Mahammad Hussain')).overlaps(
            tester.getRect(long)),
        isFalse,
      );

      // Only the button spends a credit: tapping the card itself does nothing.
      await tester.tap(find.text('Danish'));
      await _settle(tester);
      expect(_server.reveals, isEmpty);

      // The list ends with the leads: no promotional card, and no arrows.
      expect(find.textContaining('Turn more leads'), findsNothing);
      expect(find.textContaining('Grow your business'), findsNothing);
      for (final arrow in [
        Icons.chevron_right,
        Icons.chevron_right_rounded,
      ]) {
        expect(find.byIcon(arrow), findsNothing);
      }
      // The top bar: Back and the title only.
      final bar = tester.widget<AppBar>(find.byType(AppBar));
      expect(bar.actions, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the "Not opened" figure opens that list; opening a contact '
        'there updates it and the dashboard', (tester) async {
      _twoBusinesses();
      await _open(tester);
      await _tapKey(tester, 'stat-not-opened');
      expect(find.text('Bilal'), findsNothing);
      expect(find.text('Get Lead'), findsNWidgets(4));

      await tester.tap(_getLeadFor('Danish'));
      await _settle(tester);
      // The number is shown over the list.
      expect(find.textContaining('9123456780'), findsWidgets);
      await tester.tap(find.byIcon(Icons.close));
      await _settle(tester);
      expect(find.text('Not opened (3)'), findsOneWidget);
      expect(find.text('Opened (2)'), findsOneWidget);
      expect(find.text('Danish'), findsNothing, reason: 'no longer unopened');

      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      expect(_stat(tester, 'not-opened'), '3');
      expect(_server.reveals, hasLength(1));
    });
  });

  group('credits', () {
    testWidgets('fewer credits than leads waiting: a warning with the real '
        'numbers', (tester) async {
      _twoBusinesses();
      await _open(tester, credits: 2);
      expect(
        find.text('You have 2 credits. Leads not opened yet: 5.'),
        findsOneWidget,
        reason: 'four of Alpha and one of Beta',
      );
      expect(find.text('Watch ad'), findsOneWidget);
    });

    testWidgets('no credits: the message from before; enough: none',
        (tester) async {
      _twoBusinesses();
      await _open(tester, credits: 0);
      expect(find.text('No credits left. Watch an ad to reveal leads.'),
          findsOneWidget);
      await _open(tester, credits: 5);
      expect(find.text('Watch ad'), findsNothing);
    });

    testWidgets('a balance not yet known warns of nothing', (tester) async {
      _twoBusinesses();
      await _open(tester, credits: null);
      expect(find.text('Watch ad'), findsNothing);
    });
  });

  group('the top card', () {
    final top = find.byType(BusinessHero);
    final edit = find.byKey(const ValueKey('action-edit'));

    final share = find.byKey(const ValueKey('action-share'));

    testWidgets('has Share and Edit on it; the buttons card and "Complete your '
        'page" are gone', (tester) async {
      // (Nothing filled in: the case that used to ask the owner to complete it.)
      _server.businesses = [
        _business('b1', 'Alpha Bakery', description: null, address: null),
      ];
      await _open(tester);

      expect(find.descendant(of: top, matching: edit), findsOneWidget);
      expect(find.descendant(of: edit, matching: find.text('Edit')),
          findsOneWidget);
      expect(find.descendant(of: top, matching: share), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      // Share, then Edit, side by side.
      expect(tester.getTopLeft(share).dy, tester.getTopLeft(edit).dy);
      expect(tester.getTopRight(share).dx,
          lessThan(tester.getTopLeft(edit).dx));
      for (final gone in [
        'Photos',
        'Preview',
        'Complete your page',
        'Add photos',
        'Add a description',
        'Add your address',
      ]) {
        expect(find.text(gone), findsNothing);
      }
      // Nothing is asked about photos for a screen that shows none.
      expect(_server.calls.where((c) => c.contains('business_photos')), isEmpty);
      // The leads follow the three figures.
      expect(
        tester.getTopLeft(find.text('No leads yet')).dy -
            tester.getBottomLeft(find.byType(StatRow)).dy,
        lessThan(120),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a waiting business says it is not live; it can be edited but '
        'not shared yet', (tester) async {
      _server.businesses = [
        _business('b1', 'Alpha Bakery', approved: false),
      ];
      await _open(tester);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.textContaining('Not live yet'), findsOneWidget);
      expect(find.descendant(of: top, matching: edit), findsOneWidget);
      expect(share, findsNothing);
    });

    testWidgets("Share sends the shown business's own details to the phone's "
        'share sheet', (tester) async {
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      final sent = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
          (call) async {
        sent.add(call);
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      _twoBusinesses();
      await _open(tester);
      await _tapKey(tester, 'business-chip-b2');
      await _tapKey(tester, 'action-share');

      expect(sent, hasLength(1));
      final text = (sent.single.arguments as Map)['text'] as String;
      expect(text, contains('Beta Tailors'));
      expect(text, contains('Rajbagh'));
      expect(text, contains('Lane 4, Rajbagh'));
      expect(text, contains('9000000001'));
      expect(text, contains('b2'), reason: 'its own link');
      expect(text, isNot(contains('Alpha')));
      expect(_server.reveals, isEmpty, reason: 'sharing costs nothing');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Edit opens the form for the business being shown',
        (tester) async {
      _twoBusinesses();
      await _open(tester, size: const Size(390, 844));
      expect(find.text('Active'), findsOneWidget);
      await _tapKey(tester, 'business-chip-b2');
      await _tapKey(tester, 'action-edit');
      final form =
          tester.widget<ListBusinessScreen>(find.byType(ListBusinessScreen));
      expect(form.existingVendor!['id'], 'b2');
      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      expect(find.text('Farooq'), findsOneWidget, reason: 'still on b2');
    });
  });

  testWidgets('no business yet: the same invitation as before', (tester) async {
    await _open(tester);
    expect(find.byType(BusinessHero), findsNothing);
    expect(find.byIcon(Icons.add_business_rounded), findsOneWidget);
  });

  testWidgets('nothing overflows: small and wide screens, large text, three '
      'languages, both themes', (tester) async {
    _twoBusinesses();
    _server.businesses = [
      _business('b1', 'Kashmir Electrical Works and Home Repair Services',
          approved: false, description: null, address: null),
      _business('b2', 'Beta Tailors'),
    ];
    for (final (size, locale, theme, scale) in [
      (const Size(320, 640), 'en', AppTheme.light, 1.0),
      (const Size(320, 640), 'hi', AppTheme.dark, 1.6),
      (const Size(360, 780), 'ur', AppTheme.light, 1.3),
      (const Size(390, 844), 'en', AppTheme.dark, 2.0),
      (const Size(900, 1200), 'hi', AppTheme.light, 1.0),
    ]) {
      await _open(tester,
          size: size,
          locale: Locale(locale),
          theme: theme,
          textScale: scale,
          credits: 2);
      final why = '${size.width} $locale x$scale';
      expect(tester.takeException(), isNull, reason: why);
      ScrollPosition position() => tester
          .state<ScrollableState>(find
              .descendant(
                  of: find.byType(MyBusinessTab),
                  matching: find.byType(Scrollable))
              .first)
          .position;
      for (var i = 0; i < 12; i++) {
        position().jumpTo((position().pixels + 300)
            .clamp(0.0, position().maxScrollExtent));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: why);
      }
      // The live business, whose card has both Share and Edit.
      position().jumpTo(0);
      await _settle(tester);
      await _tapKey(tester, 'business-chip-b2');
      expect(find.byKey(const ValueKey('action-share')), findsOneWidget,
          reason: why);
      expect(tester.takeException(), isNull, reason: why);
      // And the full list.
      await _tapKey(tester, 'stat-all');
      expect(find.byType(LeadsScreen), findsOneWidget, reason: why);
      expect(tester.takeException(), isNull, reason: why);
    }
  });

  group('the counting itself', () {
    test('seven days, dates, and order', () {
      final now = DateTime.utc(2026, 11, 29, 12);
      final leads = [
        {'created_at': '2026-11-22T13:00:00Z'},
        {'created_at': '2026-11-22T11:00:00Z'},
        {'created_at': '2026-11-29T11:00:00Z'},
      ];
      final c = LeadCounts.of(leads, isOpened: (_) => false, now: now);
      expect((c.total, c.recent, c.notOpened), (3, 2, 3));
      expect(newestFirst(leads).leads.first, leads[2]);
      expect(newestFirst(leads).dated, isTrue);

      final some = [...leads, <String, dynamic>{}];
      expect(LeadCounts.of(some, isOpened: (_) => true, now: now).recent,
          isNull);
      expect(newestFirst(some).dated, isFalse);
      expect(newestFirst(some).leads, some);
    });

  });
}
