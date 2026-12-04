/// A stand-in for the backend behind the video ads: `claim-ad-credits` with the
/// rules of the app's video ad API document, plus the few tables the ad screens
/// read. Nothing leaves the machine.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

class FakeAd {
  FakeAd(
    this.id, {
    this.reward = 1,
    this.maxViews = 1,
    this.active = true,
    String? title,
  }) : title = title ?? 'Ad $id';

  final String id;
  final String title;
  final int reward;
  final int maxViews;
  bool active;

  int get watchSeconds => reward >= 3 ? 60 : 30;

  Map<String, dynamic> get row => {
    'id': id,
    'title': title,
    'url': 'https://youtu.be/XFjYIXqWX-4',
    'credits_reward': reward,
    'max_views_per_user': maxViews,
    'is_active': active,
  };
}

class _Ticket {
  _Ticket(this.adId, this.token, this.issuedAt);
  final String adId;
  final String token;
  final DateTime issuedAt;
  bool used = false;
}

typedef Sent = ({
  String method,
  Uri url,
  Map<String, String> headers,
  String body,
});

class FakeAdServer {
  FakeAdServer({DateTime Function()? now}) {
    if (now != null) this.now = now;
  }

  /// The server's clock. By default it moves only with [pass].
  late DateTime Function() now = () => _clock;
  DateTime _clock = DateTime(2026, 1, 1, 12);
  void pass(Duration d) => _clock = _clock.add(d);

  final Map<String, FakeAd> ads = {};
  final Map<String, int> views = {};
  int balance = 11;

  /// The one access token the server takes.
  String validToken = 'token';
  bool admin = false;
  bool offline = false;

  /// A claim is answered only once this completes (to look at the app meanwhile).
  Completer<void>? holdClaim;

  /// Answers given instead of the rules, oldest first.
  final List<Map<String, dynamic>> forcedStart = [];
  final List<Map<String, dynamic>> forcedClaim = [];

  /// When set, the function itself answers with this HTTP status.
  int? functionStatus;

  /// Whatever else a screen asks for: the JSON to answer with, or null for none.
  Object? Function(Sent s)? other;

  final List<Sent> sent = [];
  final Map<String, _Ticket> _tickets = {};
  int _issued = 0;

  void add(FakeAd ad) => ads[ad.id] = ad;

  List<Map<String, dynamic>> _bodies(bool Function(Map<String, dynamic>) of) =>
      [
        for (final s in sent)
          if (s.url.path.endsWith('/functions/v1/claim-ad-credits'))
            if (of(jsonDecode(s.body) as Map<String, dynamic>))
              jsonDecode(s.body) as Map<String, dynamic>,
      ];

  /// The bodies of the step 1 and step 2 requests.
  List<Map<String, dynamic>> get starts =>
      _bodies((b) => b['action'] == 'start');
  List<Map<String, dynamic>> get claims =>
      _bodies((b) => b['action'] != 'start');
  List<Sent> get calls => [
    for (final s in sent)
      if (s.url.path.endsWith('/functions/v1/claim-ad-credits')) s,
  ];

  Map<String, dynamic> _no(String error, [Map<String, dynamic>? more]) => {
    'success': false,
    'error': error,
    ...?more,
  };

  /// What the function answers (always HTTP 200).
  Map<String, dynamic> _claimAdCredits(Sent s) {
    final body = jsonDecode(s.body) as Map<String, dynamic>;
    final starting = body['action'] == 'start';
    final forced = starting ? forcedStart : forcedClaim;
    if (forced.isNotEmpty) return forced.removeAt(0);

    final auth = s.headers['authorization'] ?? '';
    if (!auth.startsWith('Bearer ')) {
      return _no('Please log in to claim credits');
    }
    final token = auth.substring('Bearer '.length);
    if (token != validToken) {
      return _no('Session expired. Please log in again.');
    }
    if (admin) return _no("Admin accounts can't claim credits");
    final ad = ads[body['adId']];
    if (ad == null) return _no('Ad not found');
    if (!ad.active) return _no('This ad is no longer active');
    final seen = views[ad.id] ?? 0;

    if (starting) {
      if (seen >= ad.maxViews) {
        return _no("You've already watched this ad $seen times", {
          'viewCount': seen,
          'maxViews': ad.maxViews,
        });
      }
      final ticket = 'ticket-${++_issued}';
      _tickets[ticket] = _Ticket(ad.id, token, now());
      return {
        'success': true,
        'watchTicket': ticket,
        'watchSeconds': ad.watchSeconds,
      };
    }

    final ticket = _tickets[body['watchTicket']];
    if (ticket == null ||
        ticket.adId != ad.id ||
        ticket.token != token ||
        now().difference(ticket.issuedAt) > const Duration(hours: 1)) {
      return _no('Please watch the ad again to claim credits');
    }
    if (ticket.used) {
      return _no('Credits already claimed for this ad', {
        'alreadyClaimed': true,
      });
    }
    // More than 2 seconds before the full watch time is refused.
    if (now().difference(ticket.issuedAt) <
        Duration(seconds: ad.watchSeconds - 2)) {
      return _no('Please finish watching the ad first');
    }
    if (seen >= ad.maxViews) {
      return _no('Credits already claimed for this ad', {
        'alreadyClaimed': true,
      });
    }
    ticket.used = true;
    views[ad.id] = seen + 1;
    balance += ad.reward;
    return {
      'success': true,
      'creditsEarned': ad.reward,
      'newBalance': balance,
      'viewCount': seen + 1,
      'maxViews': ad.maxViews,
      'remainingViews': ad.maxViews - seen - 1,
      'message': 'Credits claimed successfully',
    };
  }

  Future<({int status, String body})> _answer(Sent s) async {
    sent.add(s);
    final path = s.url.path;
    ({int status, String body}) ok(Object? json) =>
        (status: 200, body: jsonEncode(json));

    if (path.endsWith('/functions/v1/claim-ad-credits')) {
      final status = functionStatus;
      if (status != null) return (status: status, body: '{}');
      if (holdClaim != null && !s.body.contains('"start"')) {
        await holdClaim!.future;
      }
      return ok(_claimAdCredits(s));
    }
    if (path.endsWith('/rest/v1/ads')) {
      return ok([
        for (final a in ads.values)
          if (a.active) a.row,
      ]);
    }
    if (path.endsWith('/rest/v1/ad_views')) {
      return ok([
        for (final v in views.entries)
          for (var i = 0; i < v.value; i++) {'ad_id': v.key},
      ]);
    }
    if (path.endsWith('/rest/v1/rpc/get_user_credits')) return ok(balance);
    final more = other?.call(s);
    if (more != null) return ok(more);
    return (status: 404, body: '{}');
  }

  /// Every request of the process goes to the server set here.
  static FakeAdServer? current;
  static bool _installed = false;

  /// The app's shared HTTP client is made once per process, with the first fake
  /// it meets, so the fake is installed once and answers from [current].
  void install() {
    current = this;
    if (_installed) return;
    HttpOverrides.global = _Overrides();
    _installed = true;
  }
}

class _Overrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (FakeAdServer.current!.offline) {
      throw const SocketException('no internet');
    }
    return _Request(method, url);
  }

  /// Network pictures (the player's thumbnail) ask this way.
  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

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
    final reply = await FakeAdServer.current!._answer((
      method: method,
      url: url,
      headers: Map<String, String>.of(_headers.values),
      body: utf8.decode(_body),
    ));
    return _Response(reply.status, utf8.encode(reply.body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.statusCode, this._bytes);
  @override
  final int statusCode;
  final List<int> _bytes;
  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';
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
      _Headers({'content-type': 'application/json; charset=utf-8'});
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
