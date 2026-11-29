import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/screens/business_details/business_details_host.dart';
import 'package:konnect_kashmir/screens/business_details/business_details_screen.dart';
import 'package:konnect_kashmir/services/business_photos/business_photo_service.dart';
import 'package:konnect_kashmir/static/contact_screen.dart';
import 'package:konnect_kashmir/static/grevience_screen.dart';
import 'package:konnect_kashmir/static/privacy_screen.dart';
import 'package:konnect_kashmir/static/refund_screen.dart';
import 'package:konnect_kashmir/static/terms_screen.dart';
import 'package:konnect_kashmir/theme/app_theme.dart';
import 'package:konnect_kashmir/widgets/app_header.dart';

/// The tops of the screens: a main tab's title sits in its top line; every
/// screen opened on top of another has the same bar (Back and its title); a
/// business's page has a round back button with a chevron, not an arrow.

Widget _app(Widget home, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.light,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A button that opens [route], to push it as the app would.
Widget _opener(Route<void> Function() route) => Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(route()),
            child: const Text('open'),
          ),
        ),
      ),
    );

/// Knows of no business: the page then says it is not available. Its top bar
/// and the way back are the same as for a loaded one.
class _NothingThere implements BusinessDetailsSource {
  @override
  Future<Map<String, dynamic>?> details(String id) async => null;
  @override
  Future<List<String>> categorySlugs(String id) async => const [];
  @override
  List<String>? cachedCategorySlugs(String id) => null;
  @override
  Future<List<Map<String, dynamic>>> reviews(String id) async => const [];
  @override
  Future<List<BusinessPhoto>> photos(String id, {bool refresh = false}) async =>
      const [];
}

class _NoHost implements BusinessDetailsHost {
  @override
  final BusinessDetailsSource source = _NothingThere();
  @override
  final Listenable changes = ValueNotifier<int>(0);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Real letter widths: the test font is far wider than any phone's.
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

void main() {
  for (final (name, screen, title) in <(String, Widget, String)>[
    ('Terms', const TermsScreen(), 'Terms of Service'),
    ('Privacy', const PrivacyScreen(), 'Privacy Policy'),
    ('Refund', const RefundPolicy(), 'Refund & Cancellation'),
    ('Grievance', const GrievanceScreen(), 'Grievance Redressal'),
    ('Contact', const ContactScreen(), 'Contact us'),
  ]) {
    testWidgets('$name: Back and the title in the app bar, the title once',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(_loadRoboto);
      await tester.pumpWidget(
        _app(_opener(() => MaterialPageRoute<void>(builder: (_) => screen))),
      );
      await tester.tap(find.text('open'));
      await _settle(tester);

      final bar = find.byType(AppBar);
      expect(bar, findsOneWidget);
      expect(find.descendant(of: bar, matching: find.text(title)),
          findsOneWidget);
      expect(find.text(title), findsOneWidget);
      expect(find.descendant(of: bar, matching: find.byType(Image)),
          findsNothing, reason: 'the logo belongs to the main tabs');
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      expect(find.text('open'), findsOneWidget);
    });
  }

  testWidgets("a main tab's title is in the top line, between the logo and the "
      'buttons, whole at any width and text size', (tester) async {
    await tester.runAsync(_loadRoboto);
    for (final (width, scale, title, credits) in [
      (320.0, 1.0, 'My Business', 3),
      (320.0, 1.6, 'My Business', 150),
      (360.0, 1.0, 'My Business', 3),
      (390.0, 1.3, 'Profile', 1500),
    ]) {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: MediaQueryData(
              size: Size(width, 700),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  MainTabHeader(
                    title: title,
                    credits: credits,
                    action: const SizedBox(key: Key('add'), width: 40),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      final why = '$width x$scale';
      expect(tester.takeException(), isNull, reason: why);

      final header = find.byType(MainTabHeader);
      final logo = tester.getRect(
          find.descendant(of: header, matching: find.byType(AppLogo)));
      final name = tester.getRect(find.text(title));
      final add = tester.getRect(find.byKey(const Key('add')));
      final chip = tester.getRect(find.byType(CreditChip));
      expect(name.left, greaterThanOrEqualTo(logo.right), reason: why);
      expect(name.right, lessThanOrEqualTo(add.left + 0.5), reason: why);
      expect(name.center.dy, closeTo(chip.center.dy, 2), reason: why);
      expect(chip.right, closeTo(width - 16, 0.5), reason: why);
      // All of it is drawn (not cut short with dots).
      final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
      expect(paragraph.didExceedMaxLines, isFalse, reason: why);
    }
  });

  group('leaving a business page', () {
    Future<void> open(WidgetTester tester, TargetPlatform platform) async {
      await tester.pumpWidget(
        _app(
          _opener(() => businessDetailsRoute(host: _NoHost(), vendorId: 'v1')),
          theme: AppTheme.light.copyWith(platform: platform),
        ),
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(BusinessDetailsScreen), findsOneWidget);
      // A back button, drawn as a chevron: none of the platforms' arrows.
      expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
      expect(find.byType(BackButtonIcon), findsNothing);
      for (final arrow in [
        Icons.arrow_back,
        Icons.arrow_back_rounded,
        Icons.arrow_back_ios,
        Icons.arrow_back_ios_new_rounded,
      ]) {
        expect(find.byIcon(arrow), findsNothing);
      }
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('${platform.name}: the chevron button goes back',
          (tester) async {
        await open(tester, platform);
        await tester.tap(find.byTooltip('Back'));
        await _settle(tester);
        expect(find.byType(BusinessDetailsScreen), findsNothing);
        expect(find.text('open'), findsOneWidget);
      });
    }

    Future<void> swipeFromEdge(WidgetTester tester) async {
      await tester.dragFrom(const Offset(5, 300), const Offset(500, 0));
      await _settle(tester);
    }

    testWidgets('iPhone: a swipe from the edge goes back', (tester) async {
      await open(tester, TargetPlatform.iOS);
      await swipeFromEdge(tester);
      expect(find.byType(BusinessDetailsScreen), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets("Android: the phone's Back goes back", (tester) async {
      await open(tester, TargetPlatform.android);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await _settle(tester);
      expect(find.byType(BusinessDetailsScreen), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });
}
