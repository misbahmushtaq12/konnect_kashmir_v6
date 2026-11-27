import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_overlays.dart';
import '../../widgets/app_widgets.dart';
import 'deen_art.dart';
import 'weather_card.dart';
import 'weather_service.dart';

/// Opens the weather of the coming days, from the reading the card shows (no new
/// request is made).
Future<void> showWeatherForecast(
  BuildContext context, {
  required WeatherNow weather,
  String? place,
}) =>
    showAppSheet<void>(
      context: context,
      builder: (_) => WeatherForecastSheet(weather: weather, place: place),
    );

/// A list of the coming days: the day, the sky, any rain or snow, and the highest
/// and lowest temperature.
class WeatherForecastSheet extends StatelessWidget {
  final WeatherNow weather;
  final String? place;
  const WeatherForecastSheet({super.key, required this.weather, this.place});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final muted = cs.onSurface.withValues(alpha: 0.65);
    final days = WeatherService.comingDays(weather);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.weatherNextDays,
              style: const TextStyle(
                  fontSize: AppText.heading, fontWeight: FontWeight.w800)),
          if (place != null) ...[
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.location_on_rounded,
                  size: 14, color: AppColors.primary),
              const SizedBox(width: 3),
              Flexible(
                child: Text(place!,
                    style:
                        TextStyle(fontSize: AppText.secondary, color: muted)),
              ),
            ]),
          ],
          const SizedBox(height: 14),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(l.weatherNoForecast,
                  style: TextStyle(fontSize: AppText.body, color: muted)),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0)
                    Divider(
                        height: 1,
                        indent: 66,
                        color: cs.onSurface.withValues(alpha: 0.07)),
                  _DayRow(days[i]),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final WeatherDay day;
  const _DayRow(this.day);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    final muted = cs.onSurface.withValues(alpha: 0.65);
    // (Counted on the calendar, not in hours, so a clock change cannot skew it.)
    final today = WeatherService.todayThere();
    final isTomorrow =
        day.date == DateTime(today.year, today.month, today.day + 1);
    final high = '${day.maxC.round()}°';
    final low = '${day.minC.round()}°';
    final rainy = day.precipitationMm >= 0.1;

    return MergeSemantics(
      child: Padding(
        key: ValueKey('deen-day-${day.date.month}-${day.date.day}'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          ExcludeSemantics(child: DeenWeatherArt(kind: day.kind, width: 42)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      isTomorrow
                          ? l.weatherTomorrow
                          : DateFormat.EEEE(locale).format(day.date),
                      style: TextStyle(
                          fontSize: AppText.body,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface)),
                  Text(
                      '${DateFormat.MMMd(locale).format(day.date)} · '
                      '${weatherKindName(l, day.kind)}',
                      style:
                          TextStyle(fontSize: AppText.caption, color: muted)),
                  if (rainy)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.water_drop_outlined,
                          size: 13, color: AppColors.info),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                            l.weatherRainAmount(
                                day.precipitationMm.toStringAsFixed(1)),
                            style: TextStyle(
                                fontSize: AppText.caption, color: muted)),
                      ),
                    ]),
                ]),
          ),
          const SizedBox(width: 10),
          // The highest above the lowest.
          Semantics(
            label: l.weatherHighLow(high, low),
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(high,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: AppText.heading,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: cs.onSurface)),
              Text(low,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: AppText.secondary, color: muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
