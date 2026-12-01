import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konnect_kashmir/l10n/category_names.dart';
import 'package:konnect_kashmir/l10n/l10n.dart';
import 'package:konnect_kashmir/services/category_catalog.dart';
import 'package:konnect_kashmir/services/category_groups.dart';
import 'package:konnect_kashmir/widgets/category_grid_layout.dart';
import 'package:konnect_kashmir/widgets/category_thumbnail.dart';

import 'support/fake_photo_images.dart';

/// The sample answer of `get_service_category_catalog` that came with the
/// backend change (30 Nov 2026).
Map<String, dynamic> _sample() => jsonDecode(
    File('test/fixtures/service_category_catalog_sample.json')
        .readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _category(String slug, {bool pinned = false}) => {
      'slug': slug,
      'name_en': 'Name of $slug',
      'is_pinned': pinned,
      'image_url': 'https://example.test/$slug.webp',
    };

Map<String, dynamic> _group(String id, List<Map<String, dynamic>> categories,
        {String kind = 'regular', bool? active}) =>
    {
      'id': id,
      'name_en': 'Group $id',
      'kind': kind,
      if (active != null) 'is_active': active,
      'categories': categories,
    };

void main() {
  group('the catalog', () {
    test('the sample answer: its groups in its order, every category once, each '
        'with an English name, a group and a photo', () {
      final catalog = CategoryCatalog.parse(_sample())!;
      expect([for (final g in catalog.groups) g.id], [
        'home_repair',
        'health_education',
        'food_grocery',
        'fashion_shopping',
        'business_professional',
        'events_travel',
        'other',
      ]);
      expect(catalog.categories.length, 92);
      expect({for (final c in catalog.categories) c['slug']}.length, 92);
      for (final c in catalog.categories) {
        expect(c['name'], c['name_en'], reason: '${c['slug']}');
        expect(c['group_key'], isNotNull, reason: '${c['slug']}');
        expect(c['image_url'], startsWith('https://'), reason: '${c['slug']}');
      }
      expect(catalog.raw, _sample(), reason: 'kept on the phone as it came');
    });

    test('collapsed, only the first few are shown, group by group; Featured is '
        'never cut and does not count', () {
      final catalog = CategoryCatalog.parse({
        'groups': [
          _group('featured', [
            _category('c', pinned: true),
            _category('d', pinned: true),
          ], kind: 'featured'),
          _group('one', [_category('a'), _category('b')]),
          _group('two', [
            _category('c', pinned: true),
            _category('d', pinned: true),
          ]),
          _group('three', [_category('e')]),
        ],
      })!;
      List<String> shown(int? limit) => [
            for (final g in catalog.shown(limit: limit))
              '${g.id}:${[for (final c in g.categories) c['slug']].join()}',
          ];

      expect(shown(3), ['featured:cd', 'one:ab', 'two:c']);
      expect(shown(2), ['featured:cd', 'one:ab']);
      expect(shown(null), ['featured:cd', 'one:ab', 'two:cd', 'three:e']);
      // A pinned category is in two groups and listed once.
      expect([for (final c in catalog.categories) c['slug']],
          ['a', 'b', 'c', 'd', 'e']);
      expect(catalog.groups.first.isFeatured, isTrue);
    });

    test('what is switched off, empty or without a name is left out', () {
      final catalog = CategoryCatalog.parse({
        'groups': [
          _group('off', [_category('x')], active: false),
          _group('empty', []),
          _group('nameless', [_category('y')])..remove('name_en'),
          _group('on', [
            _category('a'),
            {..._category('b'), 'is_active': false},
            {..._category('c'), 'slug': ' '},
            _category('d')..remove('name_en'),
            {
              'slug': 'e',
              'name': 'Older shape',
              'group_id': 'on',
              'icon': 'Zap',
            },
          ]),
        ],
      })!;
      expect([for (final g in catalog.groups) g.id], ['on']);
      expect([for (final c in catalog.categories) c['slug']], ['a', 'e']);
      final older = catalog.categories.last;
      expect(older['name'], 'Older shape');
      expect(older['group_key'], 'on');
      expect(older['icon_name'], 'Zap');
      expect(older['image_url'], isNull);
    });

    test('anything that is not a catalog with services in it is refused', () {
      for (final bad in <Object?>[
        null,
        'error',
        <Object>[],
        <String, Object>{},
        {'groups': 'none'},
        {'groups': <Object>[]},
        {
          'groups': [_group('empty', [])]
        },
        {'message': 'Could not find the function'},
      ]) {
        expect(CategoryCatalog.parse(bad), isNull, reason: '$bad');
      }
    });
  });

  group('names in Hindi and Urdu', () {
    Future<void> inLanguage(
        WidgetTester tester, String code, void Function(BuildContext) check) {
      return tester.pumpWidget(MaterialApp(
        locale: Locale(code),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(builder: (context) {
          check(context);
          return const SizedBox();
        }),
      ));
    }

    testWidgets('a real translation from the backend is used; an English one in '
        'its place is not', (tester) async {
      await inLanguage(tester, 'hi', (context) {
        final own = categoryName(context, 'electrician', 'Electrician');
        expect(own, isNot('Electrician'), reason: 'the app has a Hindi name');

        String named(String slug, String? hindi) => categoryName(
            context, slug, 'Electrician',
            data: {'name_en': 'Electrician', 'name_hi': hindi});

        expect(named('electrician', 'बिजली वाला'), 'बिजली वाला');
        expect(named('electrician', 'Electrician'), own);
        expect(named('electrician', '  '), own);
        expect(named('electrician', null), own);
        expect(named('brand-new', 'Electrician'), 'Electrician');
        expect(named('brand-new', 'नया'), 'नया');
      });
    });

    testWidgets('English is always the data\'s own name', (tester) async {
      await inLanguage(tester, 'en', (context) {
        expect(
            categoryName(context, 'electrician', 'Electrician',
                data: {'name_en': 'Electrician', 'name_hi': 'बिजली'}),
            'Electrician');
        expect(
            catalogGroupName(
                context,
                const CatalogGroup(
                    id: 'home_repair',
                    isFeatured: false,
                    nameEn: 'Home and Repairs',
                    categories: [])),
            'Home and Repairs');
      });
    });

    testWidgets('groups: the backend\'s translation, else the app\'s own, else '
        'the English name', (tester) async {
      await inLanguage(tester, 'ur', (context) {
        String named(String id, String english, String? urdu,
                {bool featured = false}) =>
            catalogGroupName(
                context,
                CatalogGroup(
                    id: id,
                    isFeatured: featured,
                    nameEn: english,
                    nameUr: urdu,
                    categories: const []));

        final home = categoryGroupName(context, CategoryGroup.homeRepair);
        final featured = categoryGroupName(context, CategoryGroup.featured);
        expect(home, isNot('Home & Repair'));
        expect(featured, isNot('Featured'));

        expect(named('home_repair', 'Home & Repair', 'نیا نام'), 'نیا نام');
        expect(named('home_repair', 'Home & Repair', 'Home & Repair'), home);
        expect(
            named('featured', 'Featured', 'Featured', featured: true), featured);
        expect(named('pet_care', 'Pet Care', 'Pet Care'), 'Pet Care',
            reason: 'a new group is never called "Other"');
        expect(named('pet_care', 'Pet Care', null), 'Pet Care');
      });
    });
  });

  group('a service\'s photo', () {
    const mine = 'https://example.test/plumber.webp';
    const other = CategoryThumbnail.fallbackUrl;

    Future<_Photos> show(
      WidgetTester tester,
      String? url, {
      Set<String> broken = const {},
      Set<String> slow = const {},
      Size box = const Size(86, 52),
    }) async {
      void forget() => PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      // Nothing left on screen or kept from before.
      await tester.pumpWidget(const SizedBox.shrink());
      forget();
      addTearDown(forget);
      final image = await tester.runAsync(() => decodeImageFromList(kTestPng));
      final photos = _Photos(image!, broken, slow);
      final before = CategoryImages.factory;
      CategoryImages.factory = (url) => _Photo(photos, url);
      addTearDown(() => CategoryImages.factory = before);
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox.fromSize(
              size: box, child: CategoryThumbnail(imageUrl: url)),
        ),
      ));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return photos;
    }

    /// The soft fill that stands where there is no picture.
    Finder blank() => find.descendant(
        of: find.byType(CategoryThumbnail),
        matching: find.byType(ColoredBox));

    /// The pictures on screen.
    int drawn(WidgetTester tester) => tester
        .widgetList<RawImage>(find.descendant(
            of: find.byType(CategoryThumbnail),
            matching: find.byType(RawImage)))
        .where((i) => i.image != null)
        .length;

    testWidgets('its own photo fills its box to every edge, cropped and never '
        'stretched or rounded', (tester) async {
      for (final box in const [Size(86, 52), Size(180, 52), Size(60, 60)]) {
        final photos = await show(tester, mine, box: box);
        expect(photos.asked, [mine]);
        expect(drawn(tester), 1);
        expect(blank(), findsNothing);
        final picture = find.byType(RawImage);
        expect(tester.getRect(picture),
            tester.getRect(find.byType(SizedBox).first),
            reason: '$box');
        expect(tester.getSize(picture), box);
        expect(tester.widget<RawImage>(picture).fit, BoxFit.cover);
        expect(tester.widget<RawImage>(picture).alignment,
            CategoryThumbnail.focusOf(mine));
      }
      expect(
          find.descendant(
              of: find.byType(CategoryThumbnail),
              matching: find.byType(ClipOval)),
          findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('where a trimmed photo is held: near the top unless it is listed, by '
        'file name', () {
      Alignment at(String url) => CategoryThumbnail.focusOf(url);
      const folder = 'https://konnectkashmir.com/category-thumbnails';
      expect(at('$folder/carpenter.webp'), const Alignment(0, -0.8));
      expect(at('$folder/milk_dairy.webp'), const Alignment(0, 0.5));
      expect(at('$folder/milk_dairy.webp?v=2'), const Alignment(0, 0.5));
      // A replaced photo (a new name) starts from the default again.
      expect(at('$folder/milk_dairy-2.webp'), const Alignment(0, -0.8));
      expect(at(''), const Alignment(0, -0.8));
    });

    test('a head or hat at the very top of a photo is not trimmed into', () {
      // How much of a photo's height is trimmed off its top, in percent.
      double trimmedAtTop(String slug) =>
          (1 - CategoryGridLayout.photoHeightPerWidth) *
          (CategoryThumbnail.focusOf('$slug.webp').y + 1) /
          2 *
          100;
      // The head, hat or helmet touches the top edge of these.
      for (final slug in [
        'physiotherapist',
        'plumber',
        'electrician',
        'car_detailing',
        'catering',
        'gardener',
        'designer',
        'woodworks_joinery',
        'web_mobile',
        'makeup_artist',
      ]) {
        expect(trimmedAtTop(slug), 0, reason: slug);
      }
      // A little below it: only that little may go.
      expect(trimmedAtTop('pet_care'), lessThanOrEqualTo(1.25));
      expect(trimmedAtTop('paper_machie'), lessThanOrEqualTo(1.25));
      expect(trimmedAtTop('professional_instructor'), lessThanOrEqualTo(3.25));
    });

    test('every photo listed for its own position is one the catalog has', () {
      final files = {
        for (final c in CategoryCatalog.parse(_sample())!.categories)
          Uri.parse('${c['image_url']}').pathSegments.last,
      };
      for (final entry in CategoryThumbnail.focusByFile.entries) {
        expect(files, contains(entry.key));
        expect(entry.value, inInclusiveRange(-1, 1), reason: entry.key);
      }
    });

    testWidgets('with no address, the "Other" photo', (tester) async {
      for (final none in <String?>[null, '', '   ']) {
        final photos = await show(tester, none);
        expect(photos.asked, [other], reason: '"$none"');
        expect(drawn(tester), 1);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('one that will not load gives way to the "Other" photo',
        (tester) async {
      final photos = await show(tester, mine, broken: {mine});
      expect(photos.asked, [mine, other]);
      expect(drawn(tester), 1);
      expect(find.byType(ErrorWidget), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with neither to be had (offline), a plain fill and no broken '
        'picture', (tester) async {
      final photos = await show(tester, mine, broken: {mine, other});
      expect(photos.asked, [mine, other]);
      expect(drawn(tester), 0);
      expect(blank(), findsOneWidget);
      expect(find.byType(Icon), findsNothing);
      expect(find.byType(ErrorWidget), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the "Other" photo itself is asked for only once when it fails',
        (tester) async {
      final photos = await show(tester, null, broken: {other});
      expect(photos.asked, [other]);
      expect(blank(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a slow network, the plain fill until the photo comes',
        (tester) async {
      final photos = await show(tester, mine, slow: {mine});
      expect(blank(), findsOneWidget);
      expect(drawn(tester), 0);

      photos.arrive(mine);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(blank(), findsNothing);
      expect(drawn(tester), 1);
      expect(photos.asked, [mine]);
    });
  });
}

class _Photos {
  _Photos(this.image, this.broken, this.slow);
  final ui.Image image;
  final Set<String> broken;
  final Set<String> slow;
  final List<String> asked = [];
  final Map<String, Completer<void>> _gates = {};

  Completer<void> _gate(String url) =>
      _gates.putIfAbsent(url, () => Completer<void>());

  void arrive(String url) => _gate(url).complete();
}

class _Photo extends ImageProvider<_Photo> {
  const _Photo(this.photos, this.url);
  final _Photos photos;
  final String url;

  @override
  Future<_Photo> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_Photo>(this);

  @override
  ImageStreamCompleter loadImage(_Photo key, ImageDecoderCallback decode) {
    photos.asked.add(url);
    if (photos.broken.contains(url)) {
      return OneFrameImageStreamCompleter(
          Future<ImageInfo>.error(Exception('the photo cannot be had')));
    }
    ImageInfo info() => ImageInfo(image: photos.image.clone());
    return OneFrameImageStreamCompleter(photos.slow.contains(url)
        ? photos._gate(url).future.then((_) => info())
        : SynchronousFuture<ImageInfo>(info()));
  }

  @override
  bool operator ==(Object other) => other is _Photo && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
