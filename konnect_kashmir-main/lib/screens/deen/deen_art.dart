import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'weather_service.dart' show WeatherKind;

/// The illustrations of the Deen screen, drawn in code: no image to load, sharp
/// at every size. Their colours are mixed from the app's own ([AppColors]), for
/// the light and the dark theme.

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

// -- The watermarks -----------------------------------------------------------

/// How much the app's Chinar leaf is faded on the Deen screens, where it lies
/// behind see-through cards and passages to read: 0 is as on the other screens,
/// 1 would hide it.
const double deenLeafFade = 0.3;

/// Behind a Deen screen: fades the Chinar leaf of the app's background a little,
/// for this screen only.
///
/// It washes the page's own colour over the background. Where the page is plain
/// that changes nothing, so only the leaf gets softer; the screen is drawn on
/// top, untouched. Wrap the whole screen (not one column of it), so that no edge
/// can show.
class DeenBackdrop extends StatelessWidget {
  final Widget child;
  const DeenBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.baseBg(Theme.of(context))
            .withValues(alpha: deenLeafFade),
        child: child,
      );
}

// -- The mosque beside the greeting ------------------------------------------

/// How strongly the mosque is drawn, as a whole.
const double _mosqueStrength = 0.75;

/// A soft green mosque that fades into the page: a watermark, never strong
/// enough to get in the way of the greeting beside it. It fills the box it is
/// given, standing on its bottom edge. In a right-to-left language it is
/// mirrored, so that it still fades towards the greeting.
class DeenMosqueArt extends StatelessWidget {
  const DeenMosqueArt({super.key});

  @override
  Widget build(BuildContext context) {
    final art = CustomPaint(
      painter: _MosquePainter(dark: _isDark(context)),
      size: Size.infinite,
    );
    return Directionality.of(context) == TextDirection.rtl
        ? Transform.flip(flipX: true, child: art)
        : art;
  }
}

class _MosquePainter extends CustomPainter {
  final bool dark;
  _MosquePainter({required this.dark});

  /// The drawing is made on a sheet of this size, then scaled to the box.
  static const double _w = 240, _h = 160;

  /// An onion dome standing on [base], [half] to each side of [cx].
  static Path _dome(double cx, double base, double half, double height) => Path()
    ..moveTo(cx - half * 0.88, base)
    ..cubicTo(cx - half * 1.22, base - height * 0.42, cx - half * 0.62,
        base - height * 0.68, cx - half * 0.22, base - height * 0.82)
    ..quadraticBezierTo(cx - half * 0.04, base - height * 0.90, cx, base - height)
    ..quadraticBezierTo(cx + half * 0.04, base - height * 0.90,
        cx + half * 0.22, base - height * 0.82)
    ..cubicTo(cx + half * 0.62, base - height * 0.68, cx + half * 1.22,
        base - height * 0.42, cx + half * 0.88, base)
    ..close();

  /// A pointed arch (a door or a window) from [bottom] up to [top].
  static Path _arch(double cx, double bottom, double width, double top) {
    final half = width / 2;
    final spring = top + width * 0.72;
    return Path()
      ..moveTo(cx - half, bottom)
      ..lineTo(cx - half, spring)
      ..quadraticBezierTo(cx - half, top + width * 0.22, cx, top)
      ..quadraticBezierTo(cx + half, top + width * 0.22, cx + half, spring)
      ..lineTo(cx + half, bottom)
      ..close();
  }

  /// The thin rod on a dome, with a small crescent.
  static void _finial(Canvas canvas, double cx, double y, double size, Paint paint) {
    canvas.drawRect(Rect.fromLTRB(cx - 0.7, y - size, cx + 0.7, y + 1), paint);
    canvas.drawCircle(Offset(cx, y - size * 0.45), size * 0.17, paint);
    final c = Offset(cx, y - size - size * 0.3);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: size * 0.36)),
      Path()
        ..addOval(Rect.fromCircle(
            center: c.translate(size * 0.17, -size * 0.1), radius: size * 0.3)),
    );
    canvas.drawPath(moon, paint);
  }

  /// A minaret: the lower shaft, a balcony, a slimmer top, a dome.
  static void _minaret(Canvas canvas, double cx,
      {required double balcony,
      required double top,
      required double width,
      required Paint body,
      required Paint trim}) {
    canvas.drawRect(
        Rect.fromLTRB(cx - width / 2, balcony, cx + width / 2, _h), body);
    // The balcony and the corbel under it.
    canvas.drawRect(
        Rect.fromLTRB(cx - width * 0.82, balcony - 3, cx + width * 0.82, balcony),
        trim);
    canvas.drawPath(
      Path()
        ..moveTo(cx - width * 0.75, balcony)
        ..lineTo(cx + width * 0.75, balcony)
        ..lineTo(cx + width / 2, balcony + 4)
        ..lineTo(cx - width / 2, balcony + 4)
        ..close(),
      trim,
    );
    canvas.drawRect(
        Rect.fromLTRB(cx - width * 0.34, top, cx + width * 0.34, balcony - 3),
        body);
    canvas.drawRect(
        Rect.fromLTRB(cx - width * 0.55, top - 2, cx + width * 0.55, top), trim);
    canvas.drawPath(_dome(cx, top - 2, width * 0.5, width * 1.15), body);
    _finial(canvas, cx, top - 2 - width * 1.15, 6, trim);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / _w, size.height / _h);
    canvas.save();
    // Bottom right corner of the box.
    canvas.translate(size.width - _w * scale, size.height - _h * scale);
    canvas.scale(scale);

    const sheet = Rect.fromLTWH(0, 0, _w, _h);
    // The whole drawing is laid on the page this faintly (a layer's alpha).
    canvas.saveLayer(sheet,
        Paint()..color = Colors.black.withValues(alpha: _mosqueStrength));

    Paint fill(Color c) => Paint()..color = c;
    final page = dark ? AppColors.darkBg : AppColors.lightBg;
    final green =
        AppColors.accentFor(dark ? Brightness.dark : Brightness.light);
    Paint tone(double strength) =>
        fill(Color.alphaBlend(green.withValues(alpha: strength), page));
    final halo = tone(dark ? 0.08 : 0.07);
    final far = tone(dark ? 0.16 : 0.20);
    final near = tone(dark ? 0.34 : 0.48);
    final trim = tone(dark ? 0.50 : 0.64);
    final light = tone(dark ? 0.03 : 0.08);

    // The pale sun behind everything.
    canvas.drawCircle(const Offset(150, 96), 74, halo);

    // Far away: paler domes and minarets.
    _minaret(canvas, 62, balcony: 104, top: 88, width: 7, body: far, trim: far);
    canvas.drawPath(_dome(88, 136, 22, 31), far);
    canvas.drawRect(const Rect.fromLTRB(64, 135, 112, _h), far);
    _minaret(canvas, 176, balcony: 82, top: 64, width: 7, body: far, trim: far);
    canvas.drawPath(_dome(225, 118, 17, 24), far);
    canvas.drawRect(const Rect.fromLTRB(206, 117, _w, _h), far);

    // Nearby: the two minarets of the mosque.
    _minaret(canvas, 106, balcony: 98, top: 81, width: 9, body: near, trim: trim);
    _minaret(canvas, 208, balcony: 72, top: 48, width: 12, body: near, trim: trim);

    // The main dome on its drum.
    canvas.drawPath(_dome(150, 108, 29, 40), near);
    _finial(canvas, 150, 69, 11, trim);
    canvas.drawRect(const Rect.fromLTRB(125, 108, 175, 121), near);
    canvas.drawRect(const Rect.fromLTRB(122, 107, 178, 110), trim);
    for (final x in [133.0, 141.5, 150.0, 158.5, 167.0]) {
      canvas.drawPath(_arch(x, 119, 4.4, 112), light);
    }

    // The prayer hall, its side domes and its parapet.
    canvas.drawRect(const Rect.fromLTRB(112, 126, 190, _h), near);
    for (final x in [123.0, 177.0]) {
      canvas.drawPath(_dome(x, 126, 12, 18), near);
      _finial(canvas, x, 108.5, 5, trim);
    }
    canvas.drawRect(const Rect.fromLTRB(112, 125, 190, 129), trim);
    for (var x = 114.0; x < 189; x += 6) {
      canvas.drawCircle(Offset(x + 1.5, 125), 1.9, trim);
    }

    // The low wings.
    canvas.drawRect(const Rect.fromLTRB(96, 140, 113, _h), near);
    canvas.drawRect(const Rect.fromLTRB(189, 141, _w, _h), near);
    canvas.drawPath(_dome(227, 141, 10, 14), near);
    canvas.drawRect(const Rect.fromLTRB(96, 139, 113, 142), trim);
    canvas.drawRect(const Rect.fromLTRB(189, 140, _w, 143), trim);

    // The doors and windows.
    canvas.drawPath(_arch(151, _h, 20, 135), light);
    canvas.drawPath(_arch(151, _h, 12, 142), trim);
    for (final x in [126.0, 176.0]) {
      canvas.drawPath(_arch(x, _h, 11, 140), light);
    }
    for (final x in [104.0, 197.0, 209.0, 221.0, 233.0]) {
      canvas.drawPath(_arch(x, _h, 6, 148), light);
    }
    canvas.drawPath(_arch(208, 100, 4, 90), light);
    canvas.drawPath(_arch(106, 118, 3.4, 110), light);

    // Fade in from the greeting's side, and into a light mist at the foot.
    canvas.drawRect(
      sheet,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          colors: [Color(0x00000000), Color(0x80000000), Color(0xFF000000)],
          stops: [0.04, 0.30, 0.50],
        ).createShader(sheet),
    );
    canvas.drawRect(
      sheet,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF000000), Color(0xFF000000), Color(0x4D000000)],
          stops: [0, 0.82, 1],
        ).createShader(sheet),
    );

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MosquePainter old) => old.dark != dark;
}

// -- The Quran on its stand ---------------------------------------------------

/// An open Quran on a folding wooden stand (rehal).
class DeenQuranArt extends StatelessWidget {
  final double width;
  const DeenQuranArt({super.key, this.width = 84});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width, width * 0.72),
        painter: const _QuranPainter(),
      );
}

class _QuranPainter extends CustomPainter {
  const _QuranPainter();

  static Path _poly(List<Offset> points) => Path()..addPolygon(points, true);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 72);
    Paint fill(Color c) => Paint()..color = c;
    Color shade(Color c, double dark) => Color.lerp(c, Colors.black, dark)!;
    Color tint(Color c, double white) => Color.lerp(c, Colors.white, white)!;
    final wood = shade(AppColors.accent, 0.18);
    final woodDark = shade(AppColors.accent, 0.42);
    final woodLight = tint(AppColors.accent, 0.32);
    final gold = shade(AppColors.warning, 0.14);

    // The shadow under the stand.
    canvas.drawOval(const Rect.fromLTRB(14, 62, 86, 71),
        fill(Colors.black.withValues(alpha: 0.22)));

    // The two crossed boards of the stand.
    final back = _poly(const [
      Offset(76, 33), Offset(88, 36), Offset(37, 68), //
      Offset(30, 62), Offset(22, 67), Offset(20, 64),
    ]);
    canvas.drawPath(back, fill(woodDark));
    final front = _poly(const [
      Offset(12, 36), Offset(24, 33), Offset(80, 64), //
      Offset(78, 67), Offset(70, 62), Offset(63, 68),
    ]);
    canvas.drawPath(front, fill(wood));
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round
      ..color = woodLight;
    canvas.drawLine(const Offset(20, 38), const Offset(70, 61), grain);
    canvas.drawLine(const Offset(80, 38), const Offset(56, 53), grain);
    canvas.drawCircle(const Offset(50, 52), 2.6, fill(woodLight));
    canvas.drawCircle(const Offset(50, 52), 1.2, fill(woodDark));

    // The cover, a little wider than the pages.
    final cover = Path()
      ..moveTo(50, 23)
      ..quadraticBezierTo(31, 9, 4, 19)
      ..lineTo(14, 45)
      ..quadraticBezierTo(35, 37, 50, 48)
      ..quadraticBezierTo(65, 37, 86, 45)
      ..lineTo(96, 19)
      ..quadraticBezierTo(69, 9, 50, 23)
      ..close();
    canvas.drawPath(cover, fill(shade(AppColors.warning, 0.42)));

    // The two pages.
    Path page(double side) {
      double x(double d) => 50 + side * d;
      return Path()
        ..moveTo(x(0), 21)
        ..quadraticBezierTo(x(18), 7, x(42), 16)
        ..lineTo(x(34), 40)
        ..quadraticBezierTo(x(15), 33, x(0), 44)
        ..close();
    }

    canvas.drawPath(page(-1), fill(tint(AppColors.warning, 0.80)));
    canvas.drawPath(page(1), fill(tint(AppColors.warning, 0.88)));

    // A gold frame and lines of writing on each page.
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = gold;
    final writing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = AppColors.lightText.withValues(alpha: 0.5);
    for (final side in [-1.0, 1.0]) {
      double x(double d) => 50 + side * d;
      canvas.drawPath(
        Path()
          ..moveTo(x(3), 22.5)
          ..quadraticBezierTo(x(19), 11, x(38), 18.2)
          ..lineTo(x(32), 36.8)
          ..quadraticBezierTo(x(16), 31, x(3), 40),
        frame,
      );
      for (var i = 0; i < 5; i++) {
        final y = i * 3.2;
        canvas.drawPath(
          Path()
            ..moveTo(x(6), 24.5 + y)
            ..quadraticBezierTo(
                x(19), 15.5 + y, x(34.5 - i * 1.1), 20.5 + y),
          writing,
        );
      }
    }

    // The fold between the pages.
    canvas.drawLine(const Offset(50, 21), const Offset(50, 44),
        Paint()
          ..strokeWidth = 1.2
          ..color = gold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_QuranPainter old) => false;
}

// -- The weather ---------------------------------------------------------------

/// A small picture of the sky: the sun or the moon, a cloud, and what falls from
/// it. It follows [kind] and [night].
class DeenWeatherArt extends StatelessWidget {
  final WeatherKind kind;
  final bool night;
  final double width;
  const DeenWeatherArt(
      {super.key, required this.kind, this.night = false, this.width = 56});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width, width * 0.86),
        painter: _WeatherPainter(kind: kind, night: night, dark: _isDark(context)),
      );
}

class _WeatherPainter extends CustomPainter {
  final WeatherKind kind;
  final bool night;
  final bool dark;
  _WeatherPainter({required this.kind, required this.night, required this.dark});

  Paint _line(Color c, [double width = 3]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width
    ..color = c;

  void _sun(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(c, r, Paint()..color = AppColors.warning);
    final ray = _line(AppColors.warning, 2.4);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r + 3.2), c + d * (r + 6.4), ray);
    }
  }

  void _moon(Canvas canvas, Offset c, double r) {
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
        Path()
          ..addOval(Rect.fromCircle(
              center: c.translate(r * 0.55, -r * 0.4), radius: r * 0.88)),
      ),
      Paint()
        ..color = Color.lerp(AppColors.warning,
            dark ? Colors.white : Colors.black, dark ? 0.55 : 0.15)!,
    );
  }

  /// A cloud about 44 wide and 27 tall, its top left corner at [at].
  void _cloud(Canvas canvas, Offset at, {double scale = 1, bool heavy = false}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    var shape = Path()
      ..addRRect(RRect.fromLTRBR(0, 12, 44, 27, const Radius.circular(7.5)));
    for (final (c, r) in const [(Offset(13, 14), 9.0), (Offset(26, 11), 11.5)]) {
      shape = Path.combine(PathOperation.union, shape,
          Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    }
    Color teal(double strength) => Color.lerp(
        dark ? AppColors.darkText : Colors.white, AppColors.primary, strength)!;
    final colors = heavy
        ? [teal(0.34), teal(0.62)]
        : [teal(dark ? 0.10 : 0.14), teal(0.40)];
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(const Rect.fromLTWH(0, 0, 44, 27)),
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Drawn on a 64 x 55 sheet.
    canvas.scale(size.width / 64, size.height / 55);
    void sky(Offset c, double r) =>
        night ? _moon(canvas, c, r) : _sun(canvas, c, r);
    const rainBlue = AppColors.info;

    switch (kind) {
      case WeatherKind.clear:
        sky(const Offset(32, 27), night ? 19 : 13);
      case WeatherKind.partlyCloudy:
        sky(const Offset(43, 18), night ? 13 : 10);
        _cloud(canvas, const Offset(5, 21), scale: 1.08);
      case WeatherKind.cloudy:
        _cloud(canvas, const Offset(24, 8), scale: 0.82, heavy: true);
        _cloud(canvas, const Offset(5, 20), scale: 1.08);
      case WeatherKind.drizzle || WeatherKind.rain:
        _cloud(canvas, const Offset(8, 7), scale: 1.12, heavy: true);
        final short = kind == WeatherKind.drizzle;
        final drop = _line(rainBlue, short ? 2.4 : 3);
        for (final x in [20.0, 33.0, 46.0]) {
          canvas.drawLine(
              Offset(x, 42), Offset(x - 3, short ? 46 : 51), drop);
        }
      case WeatherKind.thunderstorm:
        _cloud(canvas, const Offset(8, 5), scale: 1.12, heavy: true);
        canvas.drawPath(
          Path()
            ..moveTo(33, 32)
            ..lineTo(24, 45)
            ..lineTo(31, 45)
            ..lineTo(27, 55)
            ..lineTo(41, 40)
            ..lineTo(34, 40)
            ..lineTo(39, 32)
            ..close(),
          Paint()..color = AppColors.warning,
        );
        for (final x in [18.0, 49.0]) {
          canvas.drawLine(Offset(x, 42), Offset(x - 3, 49), _line(rainBlue));
        }
      case WeatherKind.snow:
        _cloud(canvas, const Offset(8, 6), scale: 1.12, heavy: true);
        final flake = _line(AppColors.info, 1.6);
        for (final c in const [Offset(19, 45), Offset(32, 49), Offset(45, 45)]) {
          for (var i = 0; i < 3; i++) {
            final a = i * math.pi / 3;
            final d = Offset(math.cos(a), math.sin(a)) * 4;
            canvas.drawLine(c - d, c + d, flake);
          }
        }
      case WeatherKind.fog || WeatherKind.haze || WeatherKind.dust:
        if (kind == WeatherKind.fog) {
          _cloud(canvas, const Offset(10, 4));
        } else {
          sky(const Offset(32, 17), 11);
        }
        final mist = _line(
            kind == WeatherKind.dust
                ? Color.lerp(AppColors.accent, Colors.white, 0.35)!
                : AppColors.primaryLight,
            3.2);
        canvas.drawLine(const Offset(11, 36), const Offset(49, 36), mist);
        canvas.drawLine(const Offset(17, 43), const Offset(55, 43), mist);
        canvas.drawLine(const Offset(13, 50), const Offset(43, 50), mist);
      case WeatherKind.storm:
        final wind =
            _line(dark ? AppColors.primaryLight : AppColors.primaryDark, 3.4);
        for (final (y, end) in const [(18.0, 44.0), (30.0, 51.0), (42.0, 35.0)]) {
          canvas.drawPath(
            Path()
              ..moveTo(8, y)
              ..lineTo(end, y)
              ..arcToPoint(Offset(end - 4, y - 8),
                  radius: const Radius.circular(4.4),
                  clockwise: false,
                  largeArc: true),
            wind,
          );
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WeatherPainter old) =>
      old.kind != kind || old.night != night || old.dark != dark;
}
