/// The other places that give ad credits: Home (the watch sheet and "Watch ad to
/// unlock"), the dashboard and the vendor dashboard.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/providers/auth_provider.dart';
import 'package:konnect_kashmir/providers/locale_provider.dart';
import 'package:konnect_kashmir/providers/theme_provider.dart';
import 'package:konnect_kashmir/screens/ad_watch_dialog.dart';
import 'package:konnect_kashmir/screens/customer_screen.dart';
import 'package:konnect_kashmir/screens/dashboard_screen.dart';
import 'package:konnect_kashmir/screens/provider_category.dart';
import 'package:konnect_kashmir/screens/vendor_dashboard.dart';
import 'package:konnect_kashmir/services/live_sync.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import 'support/fake_ad_server.dart';
import 'support/fake_web_view.dart';

late FakeAdServer server;
late FakeBalance live;

class FakeBalance extends LiveSync {
  FakeBalance() : super(AuthProvider());

  @override
  Future<int?> refreshCredits({bool force = false}) async {
    await null;
    setCredits(server.balance);
    return server.balance;
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Real letter widths: the test font is far wider than any phone's.
Future<void> _loadRoboto() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes = File('$dir/Roboto-$f.ttf').readAsBytes();
    loader.addFont(bytes.then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

Future<void> _app(WidgetTester tester, Widget home) async {
  await tester.runAsync(_loadRoboto);
  server.now = () => tester.binding.clock.now();
  // Tall, so that each screen's ads are on it without scrolling.
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final auth = AuthProvider()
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
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

/// With the ad open: play it to the end and claim.
Future<void> _watchAndClaim(WidgetTester tester) async {
  expect(find.byType(AdWatchDialog), findsOneWidget);
  final c = tester.widget<YoutubePlayer>(find.byType(YoutubePlayer)).controller;
  c.updateValue(
    c.value.copyWith(playerState: PlayerState.playing, isPlaying: true),
  );
  for (var i = 0; i < 126; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await _settle(tester);
  await tester.tap(find.text('Claim credits'));
  await _settle(tester);
}

/// The screens differ in what else they load; unknown requests get a 404.
Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await _settle(tester);
  await tester.tap(f);
  await _settle(tester);
}

void _expectOneTwoStepClaim() {
  expect(server.starts, hasLength(1));
  expect(server.claims, [
    {'adId': 'a', 'watchTicket': 'ticket-1'},
  ]);
  expect(server.views['a'], 1);
}

void main() {
  setUpAll(installFakeWebView);
  tearDownAll(() => HttpOverrides.global = null);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeAdServer()
      ..add(FakeAd('a', title: 'Spring offer'))
      ..install();
  });

  group('Home', () {
    testWidgets('the watch sheet claims in two steps and shows the balance', (
      tester,
    ) async {
      await _app(tester, const CustomerScreen());
      // The credits chip opens the sheet of ads.
      await _tap(tester, find.text('11').first);
      expect(find.text('Spring offer'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ElevatedButton, 'Watch'));
      await _watchAndClaim(tester);

      _expectOneTwoStepClaim();
      expect(live.credits, 12);
      expect(
        find.text('+1 credit earned! You now have 12 credits.'),
        findsOneWidget,
      );
      expect(find.text('12'), findsWidgets);
    });

    testWidgets('"Watch ad to unlock" claims, then unlocks the contact', (
      tester,
    ) async {
      server
        ..balance = 0
        ..other = (s) {
          final path = s.url.path;
          if (path.endsWith('/vendors_public') &&
              s.url.queryParameters.containsKey('offset')) {
            return [
              {
                'id': 'v1',
                'business_name': 'Wani Woodworks',
                'service_type': 'carpenter',
                'localities': {'name': 'Noorbagh'},
                'phone': '9876543210',
                'created_at': '2026-01-01T00:00:00Z',
              },
            ];
          }
          if (path.endsWith('/functions/v1/unlock-vendor-contact')) {
            server.balance -= 1;
            return {
              'success': true,
              'phone': '9876543210',
              'newBalance': server.balance,
            };
          }
          return null;
        };
      await _app(
        tester,
        const CustomerScreen(
          category: ProviderCategory(slug: 'carpenter', name: 'Carpenter'),
        ),
      );

      await _tap(tester, find.text('Watch ad to unlock'));
      await _watchAndClaim(tester);

      _expectOneTwoStepClaim();
      final unlocks = server.sent.where(
        (s) => s.url.path.endsWith('/functions/v1/unlock-vendor-contact'),
      );
      expect(unlocks, hasLength(1));
      expect(server.balance, 0);
      expect(live.credits, 0);
    });

    testWidgets('a refused claim does not unlock anything', (tester) async {
      server
        ..balance = 0
        ..forcedClaim.add({
          'success': false,
          'error': "Admin accounts can't claim credits",
        })
        ..other = (s) =>
            s.url.path.endsWith('/vendors_public') &&
                s.url.queryParameters.containsKey('offset')
            ? [
                {
                  'id': 'v1',
                  'business_name': 'Wani Woodworks',
                  'service_type': 'carpenter',
                  'phone': '9876543210',
                  'created_at': '2026-01-01T00:00:00Z',
                },
              ]
            : null;
      await _app(
        tester,
        const CustomerScreen(
          category: ProviderCategory(slug: 'carpenter', name: 'Carpenter'),
        ),
      );
      await _tap(tester, find.text('Watch ad to unlock'));
      await _watchAndClaim(tester);

      expect(find.text("Admin accounts can't claim credits"), findsOneWidget);
      expect(
        server.sent.where(
          (s) => s.url.path.endsWith('/functions/v1/unlock-vendor-contact'),
        ),
        isEmpty,
      );
      expect(find.text('Watch ad to unlock'), findsOneWidget);
    });
  });

  for (final (name, screen) in <(String, Widget Function())>[
    ('the dashboard', () => const DashboardScreen()),
    ('the vendor dashboard', () => const VendorDashboardScreen()),
  ]) {
    group(name, () {
      testWidgets('claims in two steps and shows the new balance', (
        tester,
      ) async {
        await _app(tester, screen());
        await _tap(tester, find.text('+1'));
        await _watchAndClaim(tester);

        _expectOneTwoStepClaim();
        expect(live.credits, 12);
        expect(find.textContaining('Balance: 12'), findsOneWidget);
        expect(
          find.text('Spring offer'),
          findsNothing,
          reason: 'watched as often as allowed',
        );
      });

      testWidgets('a refused claim adds no credits', (tester) async {
        server.forcedClaim.add({
          'success': false,
          'error': "Admin accounts can't claim credits",
        });
        await _app(tester, screen());
        await _tap(tester, find.text('+1'));
        await _watchAndClaim(tester);

        expect(find.text("Admin accounts can't claim credits"), findsOneWidget);
        expect(find.textContaining('earned'), findsNothing);
        expect(find.text('12'), findsNothing);
        expect(find.text('Spring offer'), findsOneWidget);
      });
    });
  }
}
