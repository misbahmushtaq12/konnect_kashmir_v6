import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import 'deen_art.dart';
import 'weather_service.dart';

/// The name of a kind of weather in the app's language.
String weatherKindName(AppLocalizations l, WeatherKind k) => switch (k) {
      WeatherKind.clear => l.weatherClear,
      WeatherKind.partlyCloudy => l.weatherPartlyCloudy,
      WeatherKind.cloudy => l.weatherCloudy,
      WeatherKind.drizzle => l.weatherDrizzle,
      WeatherKind.rain => l.weatherRain,
      WeatherKind.thunderstorm => l.weatherThunderstorm,
      WeatherKind.snow => l.weatherSnow,
      WeatherKind.fog => l.weatherFog,
      WeatherKind.haze => l.weatherHaze,
      WeatherKind.dust => l.weatherDust,
      WeatherKind.storm => l.weatherStorm,
    };

/// The weather on the Deen screen, in two cards side by side. On the left the
/// sky, the temperature, how it feels and the place; on the right the humidity
/// and wind, and the sun's rise and set (useful beside Fajr and Maghrib).
/// With large text or a very narrow screen the two cards stack.
class WeatherCardBody extends StatelessWidget {
  final WeatherNow weather;

  /// The name of the place the reading is for; no line when null.
  final String? place;

  /// A tap on either card (the coming days); the cards then say so.
  final VoidCallback? onTap;

  const WeatherCardBody(
      {super.key, required this.weather, this.place, this.onTap});

  /// The space between the two cards.
  static const double _gap = 10;

  /// 6:12 AM from minutes after midnight, the way the prayer times are written.
  static String clock(int minutes) {
    final h24 = (minutes ~/ 60) % 24;
    final h = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h:${(minutes % 60).toString().padLeft(2, '0')} ${h24 < 12 ? 'AM' : 'PM'}';
  }

  static String _deg(double t) => t.round().toString();

  /// "10°" for the middle of a sentence. In a right-to-left language the number and
  /// its degree sign are kept together, left to right, or the sign jumps to the
  /// wrong side of the number.
  static String _withDegree(BuildContext context, double t) {
    final s = '${_deg(t)}°';
    return Directionality.of(context) == TextDirection.rtl ? '\u2066$s\u2069' : s;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.deenWeather,
      child: LayoutBuilder(builder: (context, box) {
        if (largeText || box.maxWidth < 300) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _skyCard(context),
              const SizedBox(height: _gap),
              _airCard(context),
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 53, child: _skyCard(context)),
            const SizedBox(width: _gap),
            Expanded(flex: 47, child: _airCard(context)),
          ]),
        );
      }),
    );
  }

  Widget _skyCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final w = weather;
    final small = TextStyle(
        fontSize: AppText.caption,
        height: 1.25,
        color: cs.onSurface.withValues(alpha: 0.65));

    return AppCard(
      onTap: onTap,
      color: AppColors.seeThrough(cs),
      borderColor: AppColors.tealLine,
      padding: const EdgeInsets.fromLTRB(10, 12, 8, 12),
      child: Row(children: [
        DeenWeatherArt(kind: w.kind, night: w.isNight, width: 54),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('${_deg(w.tempC)}°C',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          fontSize: AppText.titleLg,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          color: cs.onSurface)),
                ),
                const SizedBox(height: 2),
                Text(weatherKindName(l, w.kind),
                    style: const TextStyle(
                        fontSize: AppText.secondary,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary)),
                if (w.feelsLikeC != null)
                  Text(l.weatherFeelsLike(_withDegree(context, w.feelsLikeC!)),
                      style: small),
                if (place != null) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.location_on_rounded,
                        size: 13, color: AppColors.primary),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(place!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small),
                    ),
                  ]),
                ],
                if (onTap != null) ...[
                  const SizedBox(height: 4),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(
                      child: Text(l.weatherNextDays,
                          style: const TextStyle(
                              fontSize: AppText.caption,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        size: 16, color: AppColors.primary),
                  ]),
                ],
              ]),
        ),
      ]),
    );
  }

  Widget _airCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final w = weather;
    final label = TextStyle(
        fontSize: AppText.caption,
        height: 1.2,
        color: cs.onSurface.withValues(alpha: 0.65));
    TextStyle value(double size) => TextStyle(
        fontSize: size,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: cs.onSurface);

    Widget stat(IconData icon, String name, String reading) => Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: label),
                  Text(reading,
                      textDirection: TextDirection.ltr,
                      style: value(AppText.body)),
                ]),
          ),
        ]);

    Widget sun(String name, int minutes) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: label),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(clock(minutes),
                  textDirection: TextDirection.ltr,
                  style: value(AppText.secondary)),
            ),
          ]),
        );

    return AppCard(
      onTap: onTap,
      color: AppColors.seeThrough(cs),
      borderColor: AppColors.tealLine,
      padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        stat(Icons.water_drop_outlined, l.weatherHumidity, '${w.humidity}%'),
        const SizedBox(height: 4),
        stat(Icons.air_rounded, l.weatherWind,
            l.weatherWindValue(w.windKmh.round().toString())),
        if (w.sunriseMin != null && w.sunsetMin != null) ...[
          Divider(
              height: 10,
              thickness: 1,
              color: cs.onSurface.withValues(alpha: 0.08)),
          Row(children: [
            sun(l.weatherSunrise, w.sunriseMin!),
            const SizedBox(width: 6),
            sun(l.weatherSunset, w.sunsetMin!),
          ]),
        ],
      ]),
    );
  }
}
