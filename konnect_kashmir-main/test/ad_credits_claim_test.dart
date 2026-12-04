/// The two-step ad claim (`claim-ad-credits`) without a screen: what is sent,
/// how each of the server's refusals is read, and one viewing from start to end.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/services/ad_watch.dart';
import 'package:konnect_kashmir/services/api_service.dart';

import 'support/fake_ad_server.dart';

late FakeAdServer server;
String? token = 'token';

ApiService _api() => ApiService(token: token, userId: 'user-1');

AdWatchSession _viewing([String adId = 'a']) {
  final s = AdWatchSession(adId: adId, api: _api);
  addTearDown(s.dispose);
  return s;
}

/// Plays for [seconds], with the server's clock moving the same.
void _play(AdWatchSession s, num seconds) {
  for (var i = 0; i < (seconds * 4).round(); i++) {
    server.pass(const Duration(milliseconds: 250));
    s.addPlayback(const Duration(milliseconds: 250));
  }
}

void main() {
  tearDownAll(() => HttpOverrides.global = null);
  setUp(() {
    token = 'token';
    server = FakeAdServer()
      ..add(FakeAd('a'))
      ..add(FakeAd('big', reward: 3))
      ..install();
  });

  group('the requests', () {
    test('step 1 and step 2 are the documented calls', () async {
      final api = _api();
      final start = await api.startAdWatch('a');
      expect(start['success'], isTrue);
      expect(start['watchSeconds'], 30);
      server.pass(const Duration(seconds: 30));
      final done = await api.claimAdCredits(
        'a',
        start['watchTicket'] as String,
      );
      expect(done['success'], isTrue);
      expect(done['newBalance'], 12);

      expect(server.starts, [
        {'adId': 'a', 'action': 'start'},
      ]);
      expect(server.claims, [
        {'adId': 'a', 'watchTicket': start['watchTicket']},
      ]);
      for (final call in server.calls) {
        expect(call.method, 'POST');
        expect(call.headers['authorization'], 'Bearer token');
        expect(call.headers['apikey'], isNotEmpty);
        expect(call.headers['content-type'], startsWith('application/json'));
      }
    });

    test('nobody signed in: told to log in, nothing is sent', () async {
      token = null;
      final r = await _api().startAdWatch('a');
      expect(adClaimProblem(r), AdClaimProblem.signIn);
      expect(server.calls, isEmpty);
    });

    test('a token turned away with 401 counts as an expired session', () async {
      server.functionStatus = 401;
      final r = await _api().startAdWatch('a');
      expect(adClaimProblem(r), AdClaimProblem.signIn);
    });

    test('a server fault or no internet is worth another try', () async {
      server.functionStatus = 500;
      var r = await _api().startAdWatch('a');
      expect(r['success'], isFalse);
      expect(adClaimProblem(r), AdClaimProblem.other);

      server
        ..functionStatus = null
        ..offline = true;
      r = await _api().claimAdCredits('a', 't');
      expect(r['success'], isFalse);
      expect(r['error'], startsWith('Network error'));
      expect(adClaimProblem(r), AdClaimProblem.other);
    });
  });

  test('every refusal in the document is recognised', () {
    final table = {
      'Please log in to claim credits': AdClaimProblem.signIn,
      'Session expired. Please log in again.': AdClaimProblem.signIn,
      'Session expired': AdClaimProblem.signIn,
      'Ad not found': AdClaimProblem.adGone,
      'This ad is no longer active': AdClaimProblem.adGone,
      'Please watch the ad again to claim credits': AdClaimProblem.watchAgain,
      'Please finish watching the ad first': AdClaimProblem.tooEarly,
      'Credits already claimed for this ad': AdClaimProblem.alreadyClaimed,
      "You've already watched this ad 3 times": AdClaimProblem.limitReached,
      'You’ve already watched this ad 1 times': AdClaimProblem.limitReached,
      "Admin accounts can't claim credits": AdClaimProblem.refused,
      'Your account has been blocked.': AdClaimProblem.refused,
      'Something went wrong': AdClaimProblem.other,
    };
    table.forEach((text, problem) {
      expect(
        adClaimProblem({'success': false, 'error': text}),
        problem,
        reason: text,
      );
    });
    expect(
      adClaimProblem({'success': false, 'alreadyClaimed': true}),
      AdClaimProblem.alreadyClaimed,
    );
  });

  group('one viewing', () {
    test('ticket, full watch time, claim: the credits arrive', () async {
      final s = _viewing();
      expect(s.phase, AdWatchPhase.waiting);
      await s.playbackStarted();
      expect(s.phase, AdWatchPhase.watching);
      expect(s.remainingSeconds, 30);

      _play(s, 29.75);
      expect(s.phase, AdWatchPhase.watching);
      expect(s.remainingSeconds, 1);
      _play(s, 0.25);
      expect(s.phase, AdWatchPhase.ready);
      expect(s.progress, 1);

      await s.claim();
      expect(s.phase, AdWatchPhase.finished);
      final r = s.result!;
      expect(r.status, AdWatchStatus.claimed);
      expect(r.creditsEarned, 1);
      expect(r.newBalance, 12);
      expect(r.viewCount, 1);
      expect(r.watchedAfter(0, 1), 1);
    });

    test('an ad worth 3 credits is watched for 60 seconds', () async {
      final s = _viewing('big');
      await s.playbackStarted();
      expect(s.remainingSeconds, 60);
      _play(s, 59);
      expect(s.phase, AdWatchPhase.watching);
      await s.claim(); // not ready: nothing is sent
      expect(server.claims, isEmpty);
      _play(s, 1);
      expect(s.phase, AdWatchPhase.ready);
    });

    test('nothing is counted before the ticket arrives', () async {
      final s = _viewing();
      s.addPlayback(const Duration(seconds: 40));
      expect(s.progress, 0);
      final asking = s.playbackStarted();
      s.addPlayback(const Duration(seconds: 40)); // still on its way
      await asking;
      expect(s.phase, AdWatchPhase.watching);
      expect(s.remainingSeconds, 30);
    });

    test('one ticket per viewing, a new one for the next', () async {
      server.add(FakeAd('a', maxViews: 3));
      final first = _viewing();
      await Future.wait([first.playbackStarted(), first.playbackStarted()]);
      await first.playbackStarted(); // playing on, after a pause
      expect(server.starts, hasLength(1));
      _play(first, 30);
      await first.claim();
      await first.claim(); // a finished viewing sends nothing more
      expect(server.claims, hasLength(1));

      final second = _viewing();
      await second.playbackStarted();
      _play(second, 30);
      await second.claim();
      expect(server.starts, hasLength(2));
      expect(server.claims.map((c) => c['watchTicket']), [
        'ticket-1',
        'ticket-2',
      ]);
      expect(second.result!.viewCount, 2);
      expect(server.balance, 13);
    });

    test('claimed too early: the server\'s words, a little more watching, '
        'the same ticket', () async {
      final s = _viewing();
      await s.playbackStarted();
      // The app counted 30 s, but for the server less has passed.
      s.addPlayback(const Duration(seconds: 30));
      server.pass(const Duration(seconds: 25));
      await s.claim();
      expect(s.error, 'Please finish watching the ad first');
      expect(s.phase, AdWatchPhase.watching);
      expect(s.remainingSeconds, 5);
      expect(server.balance, 11);

      _play(s, 5);
      expect(s.phase, AdWatchPhase.ready);
      await s.claim();
      expect(s.result!.status, AdWatchStatus.claimed);
      expect(server.starts, hasLength(1));
      expect(server.claims.map((c) => c['watchTicket']), [
        'ticket-1',
        'ticket-1',
      ]);
    });

    test('an expired ticket: back to step 1 with a new one', () async {
      final s = _viewing();
      await s.playbackStarted();
      _play(s, 30);
      server.pass(const Duration(hours: 1));
      await s.claim();
      expect(s.error, 'Please watch the ad again to claim credits');
      expect(s.phase, AdWatchPhase.waiting);
      expect(s.hasTicket, isFalse);
      expect(s.progress, 0);

      await s.playbackStarted();
      _play(s, 30);
      await s.claim();
      expect(s.result!.status, AdWatchStatus.claimed);
      expect(server.claims.map((c) => c['watchTicket']), [
        'ticket-1',
        'ticket-2',
      ]);
    });

    test('claimed already: the ad is to be marked watched', () async {
      final s = _viewing();
      await s.playbackStarted();
      _play(s, 30);
      server.views['a'] = 1; // claimed on another device meanwhile
      await s.claim();
      final r = s.result!;
      expect(r.status, AdWatchStatus.alreadyClaimed);
      expect(r.message, 'Credits already claimed for this ad');
      expect(r.watchedAfter(0, 1), 1);
    });

    test('limit reached: told at step 1, marked watched', () async {
      server.views['a'] = 1;
      final s = _viewing();
      await s.playbackStarted();
      final r = s.result!;
      expect(r.status, AdWatchStatus.limitReached);
      expect(r.message, "You've already watched this ad 1 times");
      expect((r.viewCount, r.maxViews), (1, 1));
      expect(r.watchedAfter(0, 1), 1);
      expect(server.claims, isEmpty);
    });

    for (final c in <(String, void Function(), AdWatchStatus, String)>[
      (
        'an unknown ad',
        () => server.ads.remove('a'),
        AdWatchStatus.adGone,
        'Ad not found',
      ),
      (
        'an ad switched off',
        () => server.ads['a']!.active = false,
        AdWatchStatus.adGone,
        'This ad is no longer active',
      ),
      (
        'an expired session',
        () => server.validToken = 'newer',
        AdWatchStatus.signIn,
        'Session expired. Please log in again.',
      ),
      (
        'an admin account',
        () => server.admin = true,
        AdWatchStatus.refused,
        "Admin accounts can't claim credits",
      ),
    ]) {
      final (name, arrange, status, words) = c;
      test('$name ends the viewing at step 1', () async {
        arrange();
        final s = _viewing();
        await s.playbackStarted();
        expect(s.phase, AdWatchPhase.finished);
        expect(s.result!.status, status);
        expect(s.result!.message, words);
        expect(s.result!.watchedAfter(0, 1), 0);
      });

      test('$name ends the viewing at step 2', () async {
        final s = _viewing();
        await s.playbackStarted();
        _play(s, 30);
        arrange();
        await s.claim();
        expect(s.result!.status, status);
        expect(s.result!.message, words);
        expect(server.balance, 11);
      });
    }

    test('the claim goes out with the token of that moment', () async {
      final s = _viewing();
      await s.playbackStarted();
      _play(s, 30);
      token = 'refreshed';
      server.validToken = 'refreshed';
      await s.claim();
      expect(server.calls.last.headers['authorization'], 'Bearer refreshed');
    });

    test('no internet at step 1: another try asks again', () async {
      server.offline = true;
      final s = _viewing();
      await s.playbackStarted();
      expect(s.phase, AdWatchPhase.startFailed);
      expect(s.error, startsWith('Network error'));
      await s.playbackStarted(); // not by itself
      expect(s.phase, AdWatchPhase.startFailed);

      server.offline = false;
      s.tryAgain();
      expect(s.error, isNull);
      await s.playbackStarted();
      expect(s.phase, AdWatchPhase.watching);
    });

    test('no internet at step 2: the same ticket can be sent again', () async {
      final s = _viewing();
      await s.playbackStarted();
      _play(s, 30);
      server.offline = true;
      await s.claim();
      expect(s.phase, AdWatchPhase.ready);
      expect(s.error, startsWith('Network error'));

      server.offline = false;
      await s.claim();
      expect(s.result!.status, AdWatchStatus.claimed);
      expect(server.starts, hasLength(1));
    });

    test(
      'an answer that arrives after the viewing was closed is dropped',
      () async {
        final s = AdWatchSession(adId: 'a', api: _api);
        final asking = s.playbackStarted();
        s.dispose();
        await asking; // would throw if the disposed session were told
      },
    );
  });
}
