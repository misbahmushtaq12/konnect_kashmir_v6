import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import 'home_banner.dart';

/// How a banner's picture is fetched. The phone keeps it under the picture's own
/// name, not its address, which changes every time. Tests replace [factory].
class HomeBannerImages {
  HomeBannerImages._();

  static ImageProvider Function(HomeBanner banner) factory = (banner) =>
      CachedNetworkImageProvider(banner.imageUrl.toString(),
          cacheKey: 'home-banner:${banner.imagePath}');
}

/// A banner whose picture has loaded, and so can be shown.
class ReadyBanner {
  const ReadyBanner(this.banner, this.image, this.aspectRatio);

  final HomeBanner banner;
  final ImageProvider image;

  /// The picture's width divided by its height.
  final double aspectRatio;
}

/// The banners to show on Home now: asked for from the server, with their
/// pictures loaded first. A banner whose picture cannot be loaded is not listed,
/// so there is never an empty or broken slide, and with none listed Home keeps no
/// room for them. Nothing is saved between runs of the app.
class HomeBannersController extends ChangeNotifier {
  HomeBannersController(this._fetch, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  /// How long the signed picture addresses work.
  static const Duration addressLife = Duration(hours: 6);

  static const Duration _answerWait = Duration(seconds: 8);
  static const Duration _pictureWait = Duration(seconds: 20);

  /// Asks the server. Null when there was no good answer.
  final Future<List<HomeBanner>?> Function() _fetch;
  final DateTime Function() _now;

  List<ReadyBanner> _banners = const [];
  DateTime? _answeredAt;
  Future<void>? _loading;
  bool _disposed = false;

  List<ReadyBanner> get banners => _banners;

  /// Asks again. One request at a time: asking while one is under way waits for
  /// that one.
  Future<void> refresh() =>
      _loading ??= _refresh().whenComplete(() => _loading = null);

  /// (A future of its own, so that giving up on it can answer null whatever the
  /// one it waits for was declared as.)
  Future<List<HomeBanner>?> _ask() async => await _fetch();

  Future<void> _refresh() async {
    final askedAt = _now();
    final answer = await _ask().timeout(_answerWait, onTimeout: () => null);
    if (_disposed) return;
    if (answer == null) {
      // No answer: what is shown stays only while its addresses still work.
      final since = _answeredAt;
      if (since != null && _now().difference(since) >= addressLife) {
        _show(const []);
      }
      return;
    }
    _answeredAt = askedAt;

    // A picture already on screen is not waited for again; it gets the new
    // address, and any new words and link.
    final shown = {for (final b in _banners) b.banner.imagePath: b};
    final ready = <ReadyBanner?>[
      for (final banner in answer)
        if (shown[banner.imagePath] case final old?)
          ReadyBanner(
              banner, HomeBannerImages.factory(banner), old.aspectRatio)
        else
          null,
    ];
    List<ReadyBanner> loaded() => ready.whereType<ReadyBanner>().toList();
    // With nothing on screen yet, each is shown as soon as it has loaded; else
    // they change over together, so that the page does not jump twice.
    final first = _banners.isEmpty;
    await Future.wait([
      for (var i = 0; i < answer.length; i++)
        if (ready[i] == null)
          _load(answer[i]).then((banner) {
            ready[i] = banner;
            if (first && banner != null) _show(loaded());
          }),
    ]);
    _show(loaded());
  }

  /// [banner] with its picture, or null when the picture cannot be loaded.
  Future<ReadyBanner?> _load(HomeBanner banner) {
    final image = HomeBannerImages.factory(banner);
    final done = Completer<ReadyBanner?>();
    final stream = image.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    final giveUp = Timer(_pictureWait, () {
      stream.removeListener(listener);
      if (!done.isCompleted) done.complete(null);
    });
    void finish(ReadyBanner? ready) {
      giveUp.cancel();
      stream.removeListener(listener);
      if (!done.isCompleted) done.complete(ready);
    }

    listener = ImageStreamListener(
      (info, _) {
        final ratio = info.image.width / info.image.height;
        info.dispose();
        finish(ReadyBanner(banner, image, ratio));
      },
      onError: (_, __) => finish(null),
    );
    stream.addListener(listener);
    return done.future;
  }

  /// A picture that stopped loading while on screen: its banner goes.
  void drop(ReadyBanner failed) => _show([
        for (final b in _banners)
          if (b.banner.id != failed.banner.id) b,
      ]);

  void _show(List<ReadyBanner> next) {
    if (_disposed || (next.isEmpty && _banners.isEmpty)) return;
    _banners = List.unmodifiable(next);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
