import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/services/api_service.dart';

/// The provider search: the backend's own ranked `search_vendors`, then the full
/// rows of the page by id, in the same order.

// ── A fake network that keeps what it was sent. ──────────────────────────────

typedef _Sent = ({
  String method,
  Uri url,
  Map<String, String> headers,
  String body,
});
typedef _Reply = ({int status, String body});

final List<_Sent> _sent = [];
_Reply Function(_Sent sent) _answer = (_) => (status: 404, body: '{}');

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
  final List<int> _body = [];
  @override
  HttpHeaders get headers => _headers;
  @override
  void add(List<int> data) => _body.addAll(data);
  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      stream.forEach(_body.addAll);
  @override
  Future<HttpClientResponse> close() async {
    final sent = (
      method: method,
      url: url,
      headers: Map<String, String>.of(_headers.values),
      body: utf8.decode(_body),
    );
    _sent.add(sent);
    return _Response(_answer(sent));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.reply) : _bytes = utf8.encode(reply.body);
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
  // (No charset named: Hindi and Urdu must still be read as UTF-8.)
  @override
  HttpHeaders get headers => _Headers({'content-type': 'application/json'});
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(_bytes).listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ── What the backend answers ─────────────────────────────────────────────────

/// A row of the search: short, no photo or prices, phone always null.
Map<String, dynamic> _row(String id, String name,
        {String? locality = 'Kokernag', String? description}) =>
    {
      'id': id,
      'business_name': name,
      'service_type': 'carpenter',
      'locality_id': 'loc-$id',
      'locality_name': locality,
      'phone': null,
      'description': description,
      'is_approved': true,
      'is_verified': id == 'a',
      'created_at': '2026-09-30T14:25:44+00:00',
      'user_id': 'u-$id',
      'search_rank': 1000.0,
    };

/// The full row of the lists.
Map<String, dynamic> _full(String id, String name) => {
      'id': id,
      'business_name': name,
      'service_type': 'carpenter',
      'locality_id': 'loc-$id',
      'localities': {'name': 'Kokernag'},
      'description': 'Fine woodwork.',
      'is_verified': id == 'a',
      'logo_url': 'https://example.test/$id.png',
      'created_at': '2026-09-30T14:25:44+00:00',
      'min_price': 100,
      'max_price': 900,
      'experience_years': 7,
      'provides_home_service': true,
      'accepts_online_payment': false,
      'gallery_urls': <String>[],
      'working_hours': null,
      'services_offered': null,
      'other_service_description': null,
      'phone': null,
      'address': 'Lane 4',
    };

String _search(List<Map<String, dynamic>> rows, {int? total}) => jsonEncode({
      'items': rows,
      'total_count': total ?? rows.length,
      'limit': 20,
      'offset': 0,
    });

bool _isSearch(_Sent s) => s.url.path.endsWith('/rest/v1/rpc/search_vendors');
bool _isRowsById(_Sent s) =>
    s.url.path.endsWith('/rest/v1/vendors_public') &&
    (s.url.queryParameters['id'] ?? '').startsWith('in.(');

/// The search answers [rows]; the rows by id answer [full] (in the database's
/// own order: the reverse).
void _backend(List<Map<String, dynamic>> rows,
    {List<Map<String, dynamic>>? full, int? total, int rowsStatus = 200}) {
  _answer = (s) {
    if (_isSearch(s)) return (status: 200, body: _search(rows, total: total));
    if (_isRowsById(s)) {
      if (rowsStatus != 200) return (status: rowsStatus, body: '{}');
      return (
        status: 200,
        body: jsonEncode((full ?? [for (final r in rows) _full(r['id'], r['business_name'])])
            .reversed
            .toList()),
      );
    }
    return (status: 404, body: '{}');
  };
}

Map<String, dynamic> _bodyOf(_Sent s) =>
    jsonDecode(s.body) as Map<String, dynamic>;

void main() {
  setUpAll(() => HttpOverrides.global = _Overrides());
  tearDownAll(() => HttpOverrides.global = null);
  setUp(() {
    _sent.clear();
    _answer = (_) => (status: 404, body: '{}');
  });

  group('the request', () {
    test('is the documented call, with only what it uses', () async {
      _backend([_row('a', 'Carpenter')]);
      await ApiService().getVendors(search: 'carpenter');

      final s = _sent.firstWhere(_isSearch);
      expect(s.method, 'POST');
      expect(s.headers['apikey'], isNotEmpty);
      expect(s.headers['content-type'], contains('application/json'));
      expect(s.headers.containsKey('authorization'), isFalse,
          reason: 'not signed in');
      expect(_bodyOf(s), {'p_query': 'carpenter', 'p_limit': 100, 'p_offset': 0});
    });

    test('carries the signed-in account, and the page', () async {
      _backend([]);
      await ApiService(token: 'tok')
          .getVendors(search: 'carpenter', limit: 20, offset: 40);
      final s = _sent.single;
      expect(s.headers['authorization'], 'Bearer tok');
      expect(_bodyOf(s)['p_limit'], 20);
      expect(_bodyOf(s)['p_offset'], 40);
    });

    test('has the service, the area and the verified choice when they are set',
        () async {
      _backend([]);
      final api = ApiService();
      await api.getVendors(
          search: 'tap', serviceSlug: 'plumber', districtId: 'd1', limit: 20);
      expect(_bodyOf(_sent.last), {
        'p_query': 'tap',
        'p_service_type': 'plumber',
        'p_district_id': 'd1',
        'p_limit': 20,
        'p_offset': 0,
      });

      // A locality is in its district already: only it is sent.
      await api.getVendors(
          search: 'tap',
          browseCategory: 'plumber',
          districtId: 'd1',
          localityId: 'l1',
          verifiedOnly: true,
          limit: 20);
      expect(_bodyOf(_sent.last), {
        'p_query': 'tap',
        'p_service_type': 'plumber',
        'p_locality_id': 'l1',
        'p_verified_only': true,
        'p_limit': 20,
        'p_offset': 0,
      });
    });

    test('sends what was typed as it is, trimmed: quotes, commas, brackets, '
        'percent signs', () async {
      _backend([]);
      const typed = 'say "hi", (a)_50% \\o/';
      await ApiService().getVendors(search: '  $typed  ');
      expect(_bodyOf(_sent.single)['p_query'], typed);
    });
  });

  group('the answer', () {
    test('keeps the backend\'s order, with the full rows of the cards',
        () async {
      // The backend ranks b, a, c; the database gives the rows as c, b, a.
      _backend([
        _row('b', 'Best Match'),
        _row('a', 'Second'),
        _row('c', 'Third'),
      ]);
      final shown = await ApiService().getVendors(search: 'match');

      expect([for (final v in shown) v['id']], ['b', 'a', 'c']);
      // The card has what every other list's cards have.
      expect(shown.first['logo_url'], 'https://example.test/b.png');
      expect(shown.first['min_price'], 100);
      expect(shown.first['address'], 'Lane 4');
      expect(shown.first['localities'], {'name': 'Kokernag'});
      expect(shown.first.containsKey('gallery_urls'), isTrue,
          reason: 'so its details open at once');

      // The rows were asked for by id, approved ones only, in one request.
      final rows = _sent.where(_isRowsById).single;
      expect(rows.method, 'GET');
      expect(rows.url.queryParameters['id'], 'in.(b,a,c)');
      expect(rows.url.queryParameters['is_approved'], 'eq.true');
      expect(rows.url.queryParameters['select'],
          allOf(contains('logo_url'), contains('gallery_urls')));
      expect(_sent, hasLength(2));
    });

    test('says how many businesses match in all, not how many came', () async {
      _backend([_row('a', 'Carpenter'), _row('b', 'Carpentry')], total: 678);
      int? total;
      final shown = await ApiService()
          .getVendors(search: 'carp', onTotal: (t) => total = t);
      expect(shown, hasLength(2));
      expect(total, 678);
    });

    test('no match: an empty list and a zero, and no second request',
        () async {
      _backend([]);
      int? total;
      final shown = await ApiService()
          .getVendors(search: 'zzzz', onTotal: (t) => total = t);
      expect(shown, isEmpty);
      expect(total, 0);
      expect(_sent, hasLength(1));
    });

    test('names in Hindi and Urdu come out right', () async {
      _backend(
        [_row('a', 'कश्मीर कारपेंटर'), _row('b', 'کشمیر کارپینٹر')],
        full: [
          _full('a', 'कश्मीर कारपेंटर'),
          _full('b', 'کشمیر کارپینٹر'),
        ],
      );
      final shown = await ApiService().getVendors(search: 'कश्मीर');
      expect([for (final v in shown) v['business_name']],
          ['कश्मीर कारपेंटर', 'کشمیر کارپینٹر']);

      // And the short rows, if the full ones could not be had.
      _backend(
        [_row('a', 'कश्मीर कारपेंटर', locality: 'کوکرناگ')],
        rowsStatus: 500,
      );
      final short = await ApiService().getVendors(search: 'कश्मीर');
      expect(short.single['business_name'], 'कश्मीर कारपेंटर');
      expect(short.single['localities'], {'name': 'کوکرناگ'});
    });

    test('when the full rows cannot be had, the short ones still make the list',
        () async {
      for (final status in [500, 404]) {
        _backend(
          [
            _row('a', 'First', description: 'About tables'),
            _row('b', 'Second', locality: null),
          ],
          rowsStatus: status,
        );
        final shown = await ApiService().getVendors(search: 'first');
        expect([for (final v in shown) v['business_name']], ['First', 'Second']);
        expect(shown.first['localities'], {'name': 'Kokernag'});
        expect(shown.first['description'], 'About tables');
        expect(shown.first['is_verified'], isTrue);
        expect(shown.last['localities'], isNull);
        expect(shown.every((v) => v['phone'] == null), isTrue,
            reason: 'a phone is never in a search');
      }

      // The network failing is the same.
      _answer = (s) {
        if (_isSearch(s)) return (status: 200, body: _search([_row('a', 'First')]));
        throw const SocketException('offline');
      };
      final shown = await ApiService().getVendors(search: 'first');
      expect(shown.single['business_name'], 'First');
    });

    test('a business that is gone since is still shown from its short row',
        () async {
      _backend(
        [_row('a', 'First'), _row('b', 'Second')],
        full: [_full('b', 'Second')],
      );
      final shown = await ApiService().getVendors(search: 'first');
      expect([for (final v in shown) v['id']], ['a', 'b']);
      expect(shown.first.containsKey('logo_url'), isFalse);
      expect(shown.last['logo_url'], 'https://example.test/b.png');
    });
  });

  group('when the search cannot be had', () {
    test('it is an error to show, not an empty list, when asked to throw',
        () async {
      for (final reply in <_Reply>[
        (status: 500, body: '{}'),
        (status: 404, body: '{"message":"no function"}'),
        (status: 200, body: '[]'),
        (status: 200, body: '{"items":"x"}'),
        (status: 200, body: 'not json'),
      ]) {
        _answer = (_) => reply;
        var asked = false;
        await expectLater(
          ApiService().getVendors(
              search: 'tap', throwOnError: true, onTotal: (_) => asked = true),
          throwsA(anything),
          reason: '${reply.status} ${reply.body}',
        );
        expect(asked, isFalse);
      }
      _answer = (_) => throw const SocketException('offline');
      await expectLater(
          ApiService().getVendors(search: 'tap', throwOnError: true),
          throwsA(anything));
    });

    test('otherwise it is an empty list', () async {
      _answer = (_) => (status: 500, body: '{}');
      expect(await ApiService().getVendors(search: 'tap'), isEmpty);
    });
  });

  group('everything else is as it was', () {
    test('no text: the plain list, newest first, with no search call',
        () async {
      _answer = (_) => (status: 200, body: '[]');
      await ApiService().getVendors(serviceSlug: 'plumber', limit: 20);
      expect(_sent.where(_isSearch), isEmpty);
      final q = _sent.single.url.queryParameters;
      expect(_sent.single.method, 'GET');
      expect(q['service_type'], 'eq.plumber');
      expect(q['order'], 'created_at.desc');
      expect(q.containsKey('business_name'), isFalse);
    });

    test('the saved list is narrowed by name, as before: the search cannot '
        'be limited to a list of ids', () async {
      _answer = (_) => (status: 200, body: '[]');
      await ApiService().getVendors(search: 'Pipe_50%', ids: ['a', 'b']);
      expect(_sent.where(_isSearch), isEmpty);
      final q = _sent.single.url.queryParameters;
      expect(q['business_name'], r'ilike.%Pipe\_50\%%');
      expect(q['id'], 'in.(a,b)');

      _sent.clear();
      expect(await ApiService().getVendors(search: 'Pipe', ids: []), isEmpty);
      expect(_sent, isEmpty);
    });
  });
}
