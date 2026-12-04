/// The ad on screen and the places that give ad credits, against a fake server:
/// when the ticket is asked for, what stops the clock, the claim, and what each
/// screen does with the answer.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/providers/locale_provider.dart';
import 'package:konnect_kashmir/providers/theme_provider.dart';
import 'package:konnect_kashmir/screens/ad_credits_screen.dart';
import 'package:konnect_kashmir/screens/ad_watch_dialog.dart';
import 'package:konnect_kashmir/services/ad_watch.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import 'support/fake_ad_server.dart';
import 'support/fake_web_view.dart';

late FakeAdServer server;
late AuthProvider auth;
late FakeBalance live;

/// The shared balance without the live connection to the backend.
class FakeBalance extends LiveSync {
  FakeBalance() : super(AuthProvider());
  int refreshed = 0;

  @override
  Future<int?> refreshCredits({bool force = false}) async {
    refreshed++;
    await null; // the real one answers after the network, never during a build
    setCredits(server.balance);
    return server.balance;
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _app(WidgetTester tester, Widget home) async {
  server.now = () => tester.binding.clock.now();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // (Coming back to the front also asks whether the account is blocked.)
  auth = AuthProvider()
    ..blockLookup = (_, __) async => (blocked: false, reason: null);
  await auth.setSession('token', 'user-1', phone: '9999999999', role: 'user');
  live = FakeBalance();
  final lang = await tester.runAsync(LocaleProvider.load);
  final themes = await tester.runAsync(ThemeProvider.load);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LocaleProvider>.value(value: lang!),
        ChangeNotifierProvider<ThemeProvider>.value(value: themes!),
        ChangeNotifierProvider<LiveSync>.value(value: live),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routes: {'/login': (_) => const Scaffold(body: Text('SIGN IN SCREEN'))},
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

/// What the last [showAdWatch] came back with.
AdWatchResult? result;
bool returned = false;

/// One button that opens the ad, as any screen does.
Future<void> _host(WidgetTester tester, [String adId = 'a']) async {
  await _app(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            returned = false;
            result = await showAdWatch(context, server.ads[adId]!.row);
            returned = true;
          },
          child: const Text('open the ad'),
        ),
      ),
    ),
  );
}

Future<void> _openAd(WidgetTester tester) async {
  await tester.tap(find.text('open the ad'));
  await _settle(tester);
}

YoutubePlayerController _player(WidgetTester tester) =>
    tester.widget<YoutubePlayer>(find.byType(YoutubePlayer)).controller;

Future<void> _state(WidgetTester tester, PlayerState state) async {
  final c = _player(tester);
  c.updateValue(
    c.value.copyWith(
      playerState: state,
      isPlaying: state == PlayerState.playing,
    ),
  );
  await tester.pump();
}

/// The video starts and the ticket arrives.
Future<void> _start(WidgetTester tester) async {
  await _state(tester, PlayerState.playing);
  await tester.pump();
  await tester.pump();
}

/// [seconds] go by, in the steps the app counts in.
Future<void> _pass(WidgetTester tester, num seconds) async {
  for (var i = 0; i < (seconds * 4).round(); i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _watchToTheEnd(WidgetTester tester, [int seconds = 30]) async {
  await _start(tester);
  await _pass(tester, seconds + 0.5);
  await _settle(tester);
}

Future<void> _claim(WidgetTester tester) async {
  await tester.tap(find.text('Claim credits'));
  await _settle(tester);
}

double _progress(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .value!;

/// The seconds the app has counted so far, of 30.
Matcher _seconds(num n) => closeTo(n / 30, 0.6 / 30);

void main() {
  setUpAll(installFakeWebView);
  tearDownAll(() => HttpOverrides.global = null);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeAdServer()
      ..add(FakeAd('a'))
      ..install();
    result = null;
    returned = false;
  });

  group('the ticket and the clock', () {
    testWidgets('the ticket is asked for when playback starts, not before', (
      tester,
    ) async {
      await _host(tester);
      await _openAd(tester);
      await _pass(tester, 40);
      expect(server.calls, isEmpty);
      expect(find.text('Starting the video…'), findsOneWidget);
      expect(find.text('Claim credits'), findsNothing);
      expect(_progress(tester), 0);

      await _start(tester);
      expect(server.starts, [
        {'adId': 'a', 'action': 'start'},
      ]);
      expect(find.text('Watch for 30s'), findsOneWidget);
    });

    testWidgets('the clock stops while paused, buffering or ended', (
      tester,
    ) async {
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _pass(tester, 10);
      expect(_progress(tester), _seconds(10));

      for (final state in [
        PlayerState.paused,
        PlayerState.buffering,
        PlayerState.ended,
      ]) {
        final before = _progress(tester);
        await _state(tester, state);
        await _pass(tester, 40);
        expect(_progress(tester), before, reason: '$state');
        await _state(tester, PlayerState.playing);
      }

      await _pass(tester, 5);
      expect(_progress(tester), _seconds(15));
      expect(find.text('Claim credits'), findsNothing);
      expect(server.starts, hasLength(1), reason: 'still the same viewing');
    });

    testWidgets('the clock stops while the app is in the background', (
      tester,
    ) async {
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _pass(tester, 10);

      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await _pass(tester, 60);
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
      expect(_progress(tester), _seconds(10));

      await _pass(tester, 5);
      expect(_progress(tester), _seconds(15));
    });

    testWidgets('very short bursts of playback are not counted as whole ones', (
      tester,
    ) async {
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      for (var i = 0; i < 100; i++) {
        await _state(tester, PlayerState.playing);
        await tester.pump(const Duration(milliseconds: 100));
        await _state(tester, PlayerState.paused);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(_progress(tester), 0);
    });

    testWidgets('a video shorter than the watch time plays again', (
      tester,
    ) async {
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      final c = _player(tester);
      final onEnded = tester
          .widget<YoutubePlayer>(find.byType(YoutubePlayer))
          .onEnded!;

      c.updateValue(c.value.copyWith(position: const Duration(seconds: 20)));
      onEnded(const YoutubeMetaData());
      expect(c.value.position, Duration.zero, reason: 'sent back to the start');

      await _pass(tester, 31);
      c.updateValue(c.value.copyWith(position: const Duration(seconds: 20)));
      onEnded(const YoutubeMetaData());
      expect(
        c.value.position,
        const Duration(seconds: 20),
        reason: 'enough was watched: it stays ended',
      );
    });
  });

  group('the claim', () {
    testWidgets('after the full watch time the credits arrive', (tester) async {
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _pass(tester, 29);
      expect(
        find.text('Claim credits'),
        findsNothing,
        reason: 'it cannot be claimed early',
      );
      expect(server.claims, isEmpty);

      await _pass(tester, 1.5);
      await _settle(tester);
      expect(find.text('Done!'), findsOneWidget);
      await _claim(tester);

      expect(server.claims, [
        {'adId': 'a', 'watchTicket': 'ticket-1'},
      ]);
      expect(find.byType(AdWatchDialog), findsNothing);
      expect(result!.status, AdWatchStatus.claimed);
      expect(result!.creditsEarned, 1);
      expect(live.credits, 12, reason: 'the newBalance of the reply');
      expect(server.views['a'], 1);
    });

    testWidgets('an ad worth 3 credits needs 60 seconds', (tester) async {
      server.add(FakeAd('big', reward: 3));
      await _host(tester, 'big');
      await _openAd(tester);
      await _start(tester);
      expect(find.text('Watch for 60s'), findsOneWidget);
      await _pass(tester, 59);
      expect(find.text('Claim credits'), findsNothing);
      await _pass(tester, 1.5);
      await _settle(tester);
      await _claim(tester);
      expect(live.credits, 14);
    });

    testWidgets('each viewing uses a new ticket', (tester) async {
      server.add(FakeAd('a', maxViews: 2));
      await _host(tester);
      for (var viewing = 0; viewing < 2; viewing++) {
        await _openAd(tester);
        await _watchToTheEnd(tester);
        await _claim(tester);
      }
      expect(server.starts, hasLength(2));
      expect(server.claims.map((c) => c['watchTicket']), [
        'ticket-1',
        'ticket-2',
      ]);
      expect(live.credits, 13);
    });

    testWidgets('closing before the end claims nothing', (tester) async {
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _pass(tester, 20);
      await tester.tap(find.byIcon(Icons.close));
      await _settle(tester);
      expect(returned, isTrue);
      expect(result, isNull);
      expect(server.claims, isEmpty);
      expect(live.credits, isNull);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('claimed too early: the words are shown and the ad goes on', (
      tester,
    ) async {
      await _host(tester);
      // The server has seen less time than the app counted.
      var behind = Duration.zero;
      server.now = () => tester.binding.clock.now().subtract(behind);
      await _openAd(tester);
      await _watchToTheEnd(tester);
      behind = const Duration(seconds: 6);
      await _claim(tester);

      expect(find.text('Please finish watching the ad first'), findsOneWidget);
      expect(find.byType(AdWatchDialog), findsOneWidget);
      expect(find.text('Claim credits'), findsNothing);
      expect(server.balance, 11);

      behind = Duration.zero;
      await _pass(tester, 5.5);
      await _settle(tester);
      await _claim(tester);
      expect(result!.status, AdWatchStatus.claimed);
      expect(server.starts, hasLength(1), reason: 'the same ticket');
    });

    testWidgets('a ticket that is no good: the ad starts over with a new one', (
      tester,
    ) async {
      server.forcedClaim.add({
        'success': false,
        'error': 'Please watch the ad again to claim credits',
      });
      await _host(tester);
      await _openAd(tester);
      await _watchToTheEnd(tester);
      final c = _player(tester);
      c.updateValue(c.value.copyWith(position: const Duration(seconds: 31)));
      await _state(tester, PlayerState.ended);
      await _claim(tester);

      expect(
        find.text('Please watch the ad again to claim credits'),
        findsOneWidget,
      );
      expect(c.value.position, Duration.zero, reason: 'the video starts over');
      expect(_progress(tester), 0);
      expect(server.starts, hasLength(1), reason: 'not playing yet');

      await _watchToTheEnd(tester);
      expect(server.starts, hasLength(2));
      await _claim(tester);
      expect(server.claims.last['watchTicket'], 'ticket-2');
      expect(result!.status, AdWatchStatus.claimed);
    });

    testWidgets('while the claim is on its way the ad cannot be closed', (
      tester,
    ) async {
      server.holdClaim = Completer<void>();
      await _host(tester);
      await _openAd(tester);
      await _watchToTheEnd(tester);
      await tester.tap(find.text('Claim credits'));
      await _settle(tester);
      expect(find.text('Claiming…'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close), warnIfMissed: false);
      await tester.binding.handlePopRoute(); // the phone's Back button
      await _settle(tester);
      expect(find.byType(AdWatchDialog), findsOneWidget);

      server.holdClaim!.complete();
      await _settle(tester);
      expect(find.byType(AdWatchDialog), findsNothing);
      expect(live.credits, 12);
    });

    testWidgets('no internet at the start: "Try again" asks again', (
      tester,
    ) async {
      server.offline = true;
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _settle(tester);
      expect(find.textContaining('Network error'), findsOneWidget);
      expect(find.text('Not started'), findsOneWidget);

      server.offline = false;
      await tester.tap(find.text('Try again'));
      await _settle(tester);
      expect(server.starts, hasLength(1));
      expect(find.textContaining('Network error'), findsNothing);
      await _pass(tester, 31);
      await _settle(tester);
      await _claim(tester);
      expect(result!.status, AdWatchStatus.claimed);
    });
  });

  group('refusals that end the viewing show the server\'s words', () {
    testWidgets('session expired: on to sign in', (tester) async {
      server.validToken = 'another';
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _settle(tester);
      expect(result!.status, AdWatchStatus.signIn);
      expect(find.text('SIGN IN SCREEN'), findsOneWidget);
      expect(
        find.text('Session expired. Please log in again.'),
        findsOneWidget,
      );
    });

    testWidgets('please log in, at the claim: on to sign in', (tester) async {
      server.forcedClaim.add({
        'success': false,
        'error': 'Please log in to claim credits',
      });
      await _host(tester);
      await _openAd(tester);
      await _watchToTheEnd(tester);
      await _claim(tester);
      expect(find.text('SIGN IN SCREEN'), findsOneWidget);
      expect(find.text('Please log in to claim credits'), findsOneWidget);
      expect(live.credits, isNull);
    });

    testWidgets('watching again after the limit', (tester) async {
      server.views['a'] = 1;
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _settle(tester);
      expect(result!.status, AdWatchStatus.limitReached);
      expect(find.byType(AdWatchDialog), findsNothing);
      expect(
        find.text("You've already watched this ad 1 times"),
        findsOneWidget,
      );
      expect(find.text('SIGN IN SCREEN'), findsNothing);
    });

    testWidgets('claimed already: the balance is fetched again', (
      tester,
    ) async {
      await _host(tester);
      await _openAd(tester);
      await _watchToTheEnd(tester);
      server.views['a'] = 1;
      await _claim(tester);
      expect(result!.status, AdWatchStatus.alreadyClaimed);
      expect(find.text('Credits already claimed for this ad'), findsOneWidget);
      expect(live.refreshed, 1);
    });

    testWidgets('an admin account cannot claim', (tester) async {
      server.admin = true;
      await _host(tester);
      await _openAd(tester);
      await _start(tester);
      await _settle(tester);
      expect(result!.status, AdWatchStatus.refused);
      expect(find.text("Admin accounts can't claim credits"), findsOneWidget);
      expect(server.claims, isEmpty);
    });
  });

  group('the Add Credit screen', () {
    Future<void> watch(WidgetTester tester, int ad) async {
      await tester.tap(find.text('Watch').at(ad));
      await _settle(tester);
    }

    testWidgets('a claim updates the balance and ticks the ad off', (
      tester,
    ) async {
      await _app(tester, const AdCreditsScreen());
      expect(find.text('11 credits'), findsOneWidget);
      await watch(tester, 0);
      await _watchToTheEnd(tester);
      await _claim(tester);

      expect(find.text('12 credits'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);
      expect(find.text('Watch'), findsNothing);
      expect(find.text('+1 credit added!'), findsOneWidget);
    });

    testWidgets('an ad that is gone leaves the list', (tester) async {
      server.add(FakeAd('b'));
      await _app(tester, const AdCreditsScreen());
      expect(find.text('Ad a'), findsOneWidget);
      server.ads['a']!.active = false;
      await watch(tester, 0);
      await _start(tester);
      await _settle(tester);

      expect(find.text('Ad a'), findsNothing);
      expect(find.text('Ad b'), findsOneWidget);
      expect(find.text('This ad is no longer active'), findsOneWidget);
    });

    testWidgets('an ad already claimed is ticked off, the balance unchanged', (
      tester,
    ) async {
      await _app(tester, const AdCreditsScreen());
      server.views['a'] = 1; // watched on another phone since the list loaded
      await watch(tester, 0);
      await _start(tester);
      await _settle(tester);
      expect(find.text('Watch'), findsNothing);
      expect(find.text('11 credits'), findsOneWidget);
      expect(find.textContaining('already watched'), findsOneWidget);
    });

    testWidgets('a refused claim adds nothing', (tester) async {
      await _app(tester, const AdCreditsScreen());
      await watch(tester, 0);
      await _watchToTheEnd(tester);
      server.admin = true;
      await _claim(tester);
      expect(find.text('11 credits'), findsOneWidget);
      expect(find.text('Watch'), findsOneWidget);
      expect(find.text("Admin accounts can't claim credits"), findsOneWidget);
    });
  });
}
