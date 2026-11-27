import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/l10n.dart';
import '../../services/customer_location.dart';
import '../../services/prayer_alarm/prayer_alarm_service.dart';
import '../../theme/app_theme.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/live_sync.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/app_header.dart';
import '../../widgets/app_overlays.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/floating_nav_bar.dart';
import '../../widgets/notification_bell.dart';
import '../../services/deen_events.dart';
import 'audio_screen.dart';
import 'deen_art.dart';
import 'duas_screen.dart';
import 'prayer_alarm_sheet.dart';
import 'prayer_service.dart';
import 'quran_screens.dart';
import 'quran_service.dart';
import 'weather_card.dart';
import 'weather_forecast_sheet.dart';
import 'weather_service.dart';

/// Deen: prayer times, Qibla, Quran, audio and duas.
class DeenTab extends StatefulWidget {
  /// False while another bottom-nav tab is showing (the compass is switched off
  /// then to save battery).
  final bool isActive;

  const DeenTab({super.key, this.isActive = true});

  @override
  State<DeenTab> createState() => _DeenTabState();
}

class _DeenTabState extends State<DeenTab> {
  Position? _pos;
  String? _place;
  PrayerDay? _day;
  PrayerSettings _settings = const PrayerSettings();
  bool _alarmsOn = false; // the prayer-time beep switch, for the bell icon
  bool _alarmWarning = false; // on, but it will not ring: a mark on the bell
  bool _alarmNeedsPermission = false; // ...and a permission is why (the tooltip)
  int _timesReq = 0; // ignores answers to older settings
  double? _qibla;
  LocationProblem? _problem;
  String? _error;
  bool _loading = true;
  WeatherNow? _weather; // the weather card; null until there is a reading
  String? _weatherCell; // the area that reading is for
  int _weatherReq = 0; // ignores answers to older requests

  StreamSubscription<CompassEvent>? _compassSub;
  // Updated many times a second; only the compass listens, not the whole page.
  final ValueNotifier<double?> _heading = ValueNotifier<double?>(null);
  bool _compassMissing = false;

  Timer? _clock;
  DateTime _now = DateTime.now();

  ({int surah, int ayah})? _last;
  Surah? _lastSurah;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && widget.isActive) setState(() => _now = DateTime.now());
    });
    _loadLastRead();
    _bootstrap();
    PrayerAlarmService.instance.prefs().then((p) {
      if (mounted) setState(() => _alarmsOn = p.enabled);
    });
    // The alarm service looks at the permissions at launch and every time the app
    // comes back, so a permission taken back shows on the bell by itself.
    final alarmStatus = PrayerAlarmService.instance.status.value;
    _alarmWarning = alarmStatus.hasWarning;
    _alarmNeedsPermission = alarmStatus.needsPermission;
    PrayerAlarmService.instance.status.addListener(_alarmStatusChanged);
    context.read<LiveSync>().refreshCredits();
    if (widget.isActive) {
      DeenEvents.instance.deen('page_view');
      _startCompass();
    }
  }

  @override
  void didUpdateWidget(DeenTab old) {
    super.didUpdateWidget(old);
    if (widget.isActive && !old.isActive) {
      DeenEvents.instance.deen('page_view');
      _now = DateTime.now();
      _startCompass();
      _loadLastRead();
    } else if (!widget.isActive && old.isActive) {
      _stopCompass();
    }
  }

  void _alarmStatusChanged() {
    final st = PrayerAlarmService.instance.status.value;
    if (!mounted) return;
    if (st.hasWarning != _alarmWarning ||
        st.needsPermission != _alarmNeedsPermission ||
        st.enabled != _alarmsOn) {
      setState(() {
        _alarmWarning = st.hasWarning;
        _alarmNeedsPermission = st.needsPermission;
        _alarmsOn = st.enabled;
      });
    }
  }

  @override
  void dispose() {
    PrayerAlarmService.instance.status.removeListener(_alarmStatusChanged);
    _clock?.cancel();
    _stopCompass();
    _heading.dispose();
    super.dispose();
  }

  // ── Location, prayer times, Qibla ──────────────────────────────────────────

  Future<void> _bootstrap({bool ask = true}) async {
    setState(() {
      _loading = _day == null;
      _problem = null;
      _error = null;
    });
    try {
      _settings = await PrayerSettings.load();

      // Start from the last known place: today's saved times appear at once, and
      // the fresh location below only replaces them if it is a different place.
      PrayerDay? shown;
      final known = await CustomerLocation.lastKnown();
      if (known != null && mounted) {
        final p = Position(
          latitude: known.lat,
          longitude: known.lng,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
        shown = await PrayerService.cached(known.lat, known.lng, _settings);
        if (!mounted) return;
        setState(() {
          _pos = p;
          _qibla = qiblaBearing(known.lat, known.lng);
          if (shown != null) {
            _day = shown;
            _loading = false;
          }
        });
        _loadWeather(known.lat, known.lng);
        PrayerService.placeName(known.lat, known.lng).then((n) {
          if (mounted && n != null) setState(() => _place = n);
        });
      }

      final pos = await PrayerService.position(ask: ask);
      if (!mounted) return;
      CustomerLocation.remember(pos.latitude, pos.longitude);
      setState(() {
        _pos = pos;
        _qibla = qiblaBearing(pos.latitude, pos.longitude);
      });

      // Neither do the weather, nor the place name, hold up the prayer times.
      _loadWeather(pos.latitude, pos.longitude);
      PrayerService.placeName(pos.latitude, pos.longitude).then((n) {
        if (mounted && n != null) setState(() => _place = n);
      });

      // Today's saved times for this place: nothing more to fetch.
      final cached = shown ??
          await PrayerService.cached(pos.latitude, pos.longitude, _settings);
      if (cached != null && mounted) {
        setState(() {
          _day = cached;
          _loading = false;
        });
        return;
      }
      final fresh = await PrayerService.fetch(pos.latitude, pos.longitude, _settings);
      if (!mounted) return;
      setState(() {
        _day = fresh;
        _loading = false;
      });
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = e.problem;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // If we already show saved times, keep them and stay quiet.
        if (_day == null) _error = e.toString();
        _loading = false;
      });
    }
  }

  /// The weather card: the saved reading at once, then a new one if it is due.
  /// A failed request leaves the card as it is.
  Future<void> _loadWeather(double lat, double lng) async {
    final req = ++_weatherReq;
    final cell = WeatherService.cell(lat, lng);
    final saved = await WeatherService.cached(lat, lng);
    if (!mounted || req != _weatherReq) return;
    if (cell != _weatherCell) {
      // Another place: the old place's reading does not apply.
      setState(() {
        _weatherCell = cell;
        _weather = saved;
      });
    } else if (saved != null && _weather == null) {
      setState(() => _weather = saved);
    }
    final fresh = await WeatherService.fetch(lat, lng);
    if (!mounted || req != _weatherReq) return;
    if (fresh != null) setState(() => _weather = fresh);
  }

  // ── Compass ────────────────────────────────────────────────────────────────

  void _startCompass() {
    if (_compassSub != null) return;
    final stream = FlutterCompass.events;
    if (stream == null) {
      setState(() => _compassMissing = true);
      return;
    }
    DeenEvents.instance.deen('compass_started');
    _compassSub = stream.listen((e) {
      final h = e.heading;
      if (h == null || !mounted) return;
      final heading = (h + 360) % 360;
      final prev = _heading.value;
      if (prev == null) {
        _heading.value = heading;
      } else {
        // Smooth out sensor jitter (turn the short way round the circle).
        var d = heading - prev;
        if (d > 180) d -= 360;
        if (d < -180) d += 360;
        _heading.value = (prev + d * 0.3 + 360) % 360;
      }
    }, onError: (_) {
      if (mounted) setState(() => _compassMissing = true);
    });
  }

  void _stopCompass() {
    _compassSub?.cancel();
    _compassSub = null;
  }

  // ── Continue reading ───────────────────────────────────────────────────────

  Future<void> _loadLastRead() async {
    final last = await QuranService.lastRead();
    Surah? surah;
    if (last != null) {
      try {
        final all = await QuranService.surahs();
        surah = all.firstWhere((s) => s.number == last.surah);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _last = last;
      _lastSurah = surah;
    });
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _loadLastRead();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  DateTime _at(String hm, {int addDays = 0}) {
    final p = hm.split(':');
    final n = _now;
    return DateTime(n.year, n.month, n.day + addDays, int.tryParse(p[0]) ?? 0,
        int.tryParse(p[1]) ?? 0);
  }

  String _12h(String hm) {
    final t = _at(hm);
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  /// Index (0..4) of the next prayer and when it starts.
  ({int index, DateTime at}) _next(PrayerDay d) {
    final times = d.times;
    for (var i = 0; i < times.length; i++) {
      final t = _at(times[i]);
      if (t.isAfter(_now)) return (index: i, at: t);
    }
    return (index: 0, at: _at(times[0], addDays: 1)); // tomorrow's Fajr
  }

  String _until(DateTime at) {
    final m = at.difference(_now).inMinutes;
    final h = m ~/ 60;
    final mm = m % 60;
    return h > 0 ? '${h}h ${mm}m' : '${mm}m';
  }

  // -- UI ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // The same page margin as Home, so the logo sits in the same spot on both.
    final hPad = size.width > 600 ? size.width * 0.12 : 16.0;
    final showWeather = _weather != null && _problem == null;

    return SafeArea(
      // (No bottom inset here: the list pads its own end, so it can scroll
      // clear of the floating bottom bar it runs behind.)
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => _bootstrap(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              padding: EdgeInsets.fromLTRB(
                  hPad, 12, hPad, FloatingNavBar.bottomClearance(context)),
              children: [
                _header(),
                _greeting(hPad),
                if (_qibla != null) ...[
                  _qiblaBanner(),
                  const SizedBox(height: _gap),
                ],
                _prayerCard(),
                const SizedBox(height: _gap),
                if (showWeather) ...[
                  WeatherCardBody(
                    weather: _weather!,
                    place: _placeName(),
                    onTap: () => showWeatherForecast(context,
                        weather: _weather!, place: _placeName()),
                  ),
                  const SizedBox(height: _gap),
                ],
                _quranBanner(),
                const SizedBox(height: _gap),
                _tiles(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The space between one card and the next.
  static const double _gap = 10;

  /// The town of the saved or current place; the coordinates until the name is
  /// known, and null before there is a place at all.
  String? _placeName() {
    final place = _place;
    if (place != null) return place.split(',').first.trim();
    final pos = _pos;
    if (pos == null) return null;
    return '${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)}';
  }

  /// The Konnect Kashmir logo (light on the dark theme), as Home shows it.
  Widget _logo() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logo = Image.asset('assets/images/konnectkashmir.png',
        cacheHeight: 384, height: 56);
    if (!isDark) return logo;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]),
      child: logo,
    );
  }

  /// The app's top line, as on Home: the logo, then the notification bell (it
  /// draws nothing for a signed-out user) and the credits.
  Widget _header() {
    final credits = context.watch<LiveSync>().credits;
    return AppHeader(
      leading: _logo(),
      actions: [
        const NotificationBell(),
        if (credits != null) CreditChip(credits),
      ],
    );
  }

  /// The greeting and the user's name, with a mosque fading in beside them. The
  /// text is styled like the headline on Home.
  Widget _greeting(double hPad) {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final first =
        (context.watch<AuthProvider>().user?.name ?? '').trim().split(' ').first;
    final width = MediaQuery.sizeOf(context).width;

    return Stack(clipBehavior: Clip.none, children: [
      // It reaches the edge of the screen, past the page margin.
      PositionedDirectional(
        end: -hPad,
        top: 0,
        bottom: 0,
        width: math.min(width * (width < 340 ? 0.54 : 0.60), 250),
        child: const ExcludeSemantics(
            child: IgnorePointer(child: DeenMosqueArt())),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 108),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (first.isEmpty)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width * 0.62),
                    child: Text(l.deenGreeting,
                        style: TextStyle(
                            fontSize: AppText.titleLg,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            letterSpacing: -0.5,
                            color: cs.onSurface)),
                  )
                else ...[
                  Text(l.deenGreetingLine,
                      style: TextStyle(
                          fontSize: AppText.title,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                          letterSpacing: -0.5,
                          color: cs.onSurface)),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width * 0.64),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(first,
                          maxLines: 1,
                          style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.8,
                              color: AppColors.primary)),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width * 0.60),
                  child: Text(l.deenBlessing,
                      style: TextStyle(
                          fontSize: AppText.secondary,
                          height: 1.35,
                          color: cs.onSurface.withValues(alpha: 0.7))),
                ),
              ]),
        ),
      ),
    ]);
  }

  // -- Prayer settings --------------------------------------------------------

  /// Saves the new choice and recalculates the times on screen right away.
  Future<void> _applySettings(PrayerSettings next) async {
    final prev = _settings;
    setState(() => _settings = next);
    if (next.madhhab != prev.madhhab) {
      DeenEvents.instance.deen('madhhab_change', {'madhhab': next.madhhab.name});
    }
    if (next.method != prev.method) {
      // The method's name, like the website sends it.
      final label = kPrayerMethods
          .where((m) => m.$1 == next.method)
          .map((m) => m.$2)
          .firstOrNull;
      DeenEvents.instance
          .deen('method_change', {'method': label ?? '${next.method}'});
    }
    // Saved first: the alarms are planned again from what is saved.
    await next.save();
    PrayerAlarmService.instance.onPrayerSettingsChanged();
    final pos = _pos;
    if (pos == null) return;
    final req = ++_timesReq;
    final cached = await PrayerService.cached(pos.latitude, pos.longitude, next);
    if (cached != null && mounted && req == _timesReq) {
      setState(() => _day = cached);
    }
    try {
      final fresh = await PrayerService.fetch(pos.latitude, pos.longitude, next);
      if (mounted && req == _timesReq) setState(() => _day = fresh);
    } catch (_) {
      // Keep showing the previous times if this request fails.
    }
  }

  Future<void> _openPrayerAlarms() async {
    final on = await showPrayerAlarmSheet(context);
    if (mounted) setState(() => _alarmsOn = on);
  }

  void _openPrayerSettings() {
    showAppSheet<void>(
      context: context,
      builder: (ctx) => _PrayerSettingsSheet(
        initial: _settings,
        onChanged: _applySettings,
      ),
    );
  }


  static const List<IconData> _prayerIcons = [
    LucideIcons.sunrise, // Fajr
    Icons.light_mode_rounded, // Dhuhr
    Icons.wb_sunny_rounded, // Asr
    LucideIcons.sunset, // Maghrib
    Icons.dark_mode_rounded, // Isha
  ];

  Widget _prayerCard() {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.65);
    final divider = cs.onSurface.withValues(alpha: 0.08);
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toString();

    if (_loading) {
      return AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          const Skeleton(height: 18, width: 180, radius: 6),
          const SizedBox(height: 12),
          Row(children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              const Expanded(
                  child: Skeleton(height: 74, radius: AppRadius.sm)),
            ],
          ]),
          const SizedBox(height: 12),
          const Skeleton(height: 14, width: 160, radius: 6),
          if (_pos == null) ...[
            const SizedBox(height: 8),
            Text(l.deenLocating,
                style: TextStyle(fontSize: AppText.caption, color: muted)),
          ],
        ]),
      );
    }

    if (_problem != null) return _locationProblemCard();
    if (_error != null && _day == null) {
      return ErrorRetry.fromError(_error, onRetry: _bootstrap);
    }
    final day = _day;
    if (day == null) return const SizedBox.shrink();

    final next = _next(day);
    final names = [
      l.prayerFajr,
      l.prayerDhuhr,
      l.prayerAsr,
      l.prayerMaghrib,
      l.prayerIsha
    ];
    final date = DateFormat.MMMEd(locale).format(_now);
    // The place is on the weather card; without that card it is shown here.
    final place = _weather == null ? _placeName() : null;
    final small =
        TextStyle(fontSize: AppText.caption, height: 1.3, color: muted);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Title on one side, today's date on the other.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(children: [
            const Icon(Icons.mosque_rounded,
                size: 22, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(l.deenPrayerTimes,
                    style: TextStyle(
                        fontSize: AppText.heading,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface)),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(date,
                    style: TextStyle(
                        fontSize: AppText.secondary,
                        fontWeight: FontWeight.w600,
                        color: muted)),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.calendar_month_outlined,
                size: 18, color: AppColors.primary),
          ]),
        ),
        const SizedBox(height: 10),
        // The five prayers in equal columns, the next one highlighted.
        LayoutBuilder(builder: (context, box) {
          final times = [for (final t in day.times) _12h(t)];
          // A column: a fifth of the row, less the lines and its own padding.
          final size =
              _prayerTextSize([...names, ...times], (box.maxWidth - 4) / 5 - 4);
          return IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0)
                  // No line beside the highlight.
                  Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 14),
                    color: i == next.index || i - 1 == next.index
                        ? Colors.transparent
                        : divider,
                  ),
                Expanded(
                  child: _prayerColumn(i,
                      name: names[i],
                      time: times[i],
                      fontSize: size,
                      next: i == next.index),
                ),
              ],
            ]),
          );
        }),
        const SizedBox(height: 8),
        Divider(height: 1, thickness: 1, indent: 6, endIndent: 6, color: divider),
        // The countdown and the Hijri date, with the alarm and settings buttons.
        Row(children: [
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.schedule_rounded,
                          size: 15, color: AppColors.primary),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                            l.deenNextPrayer(
                                names[next.index], _until(next.at)),
                            style: const TextStyle(
                                fontSize: AppText.secondary,
                                height: 1.3,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary)),
                      ),
                    ]),
                    // (It arrives in English: left to right in any language.)
                    if (day.hijri.isNotEmpty)
                      Text(day.hijri,
                          textDirection: TextDirection.ltr, style: small),
                    if (place != null)
                      Row(children: [
                        const Icon(Icons.location_on_rounded,
                            size: 13, color: AppColors.primary),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: small),
                        ),
                      ]),
                  ]),
            ),
          ),
          // The prayer-time beep: master switch and one switch per prayer.
          IconButton(
            onPressed: _openPrayerAlarms,
            tooltip: !_alarmWarning
                ? l.prayerAlarms
                : (_alarmNeedsPermission
                      ? l.prayerAlarmWarningTooltip
                      : l.prayerAlarmNotSetTooltip),
            visualDensity: VisualDensity.compact,
            // A small amber mark when the beep is on but will not ring (a permission
            // is missing, or the alarms could not be set).
            icon: Badge(
              isLabelVisible: _alarmWarning,
              smallSize: 10,
              backgroundColor: AppColors.warning,
              child: Icon(
                  _alarmsOn
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  size: 22,
                  color: AppColors.primary),
            ),
          ),
          // The prayer settings (madhhab and calculation method).
          InkWell(
            onTap: _openPrayerSettings,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.tune_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 4),
                Text(l.filterLabel,
                    style: const TextStyle(
                        fontSize: AppText.secondary,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  /// One text size for all five names and times: the usual one, or smaller when
  /// the widest of them (a long name, large text) would not fit a column.
  double _prayerTextSize(List<String> texts, double column) {
    const usual = AppText.secondary;
    final style = DefaultTextStyle.of(context).style.merge(
        const TextStyle(fontSize: usual, fontWeight: FontWeight.w700));
    var widest = 0.0;
    for (final text in texts) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest > column ? usual * column / widest : usual;
  }

  /// One prayer of the five: its icon, name and time.
  Widget _prayerColumn(int i,
      {required String name,
      required String time,
      required double fontSize,
      required bool next}) {
    final cs = Theme.of(context).colorScheme;
    final highlight = AppColors.primary.withValues(
        alpha: Theme.of(context).brightness == Brightness.dark ? 0.20 : 0.12);

    Widget fitted(String text, TextStyle style, {TextDirection? direction}) =>
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text,
              maxLines: 1, textDirection: direction, style: style),
        );

    return MergeSemantics(
      child: Semantics(
        selected: next,
        child: AnimatedContainer(
          key: ValueKey('deen-prayer-$i'),
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
          decoration: BoxDecoration(
            color: next ? highlight : highlight.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(_prayerIcons[i], size: 23, color: AppColors.primary),
            const SizedBox(height: 7),
            fitted(
                name,
                TextStyle(
                    fontSize: fontSize,
                    height: 1.25,
                    fontWeight: next ? FontWeight.w800 : FontWeight.w600,
                    color: cs.onSurface)),
            const SizedBox(height: 2),
            fitted(
                time,
                TextStyle(
                    fontSize: fontSize,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: next ? AppColors.primary : cs.onSurface),
                direction: TextDirection.ltr),
          ]),
        ),
      ),
    );
  }

  Widget _locationProblemCard() {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final (msg, label, action) = switch (_problem!) {
      LocationProblem.servicesOff => (
          l.deenLocationOff,
          l.deenOpenSettings,
          () => Geolocator.openLocationSettings()
        ),
      LocationProblem.denied => (
          l.deenLocationDenied,
          l.deenAllowLocation,
          () => _bootstrap()
        ),
      LocationProblem.deniedForever => (
          l.deenLocationBlocked,
          l.deenOpenSettings,
          () => Geolocator.openAppSettings()
        ),
    };
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Icon(Icons.location_off_outlined,
            size: 40, color: cs.onSurface.withValues(alpha: 0.45)),
        const SizedBox(height: 12),
        Text(msg, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        ElevatedButton(
          onPressed: action,
          style: AppButtons.compact(AppButtons.primary),
          child: Text(label),
        ),
      ]),
    );
  }

  /// The gradient of the app's feature cards (the credit balance uses it too).
  static const LinearGradient _brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primary, AppColors.primaryDark],
  );

  /// The Qibla card: a small live compass and the Qibla angle. Tapping it opens
  /// the full compass in a sheet.
  Widget _qiblaBanner() {
    final l = context.l10n;
    final qibla = _qibla;
    if (qibla == null) return const SizedBox.shrink();
    final angle = qibla.toStringAsFixed(1);
    const white = Colors.white;
    final soft = white.withValues(alpha: 0.9);
    final narrow = MediaQuery.sizeOf(context).width < 340;
    final dial = narrow ? 64.0 : 78.0;
    final gap = narrow ? 10.0 : 16.0;

    return Semantics(
      button: true,
      label: l.deenQiblaFromNorth(angle),
      child: _PressCard(
        key: const ValueKey('deen-qibla'),
        onTap: _openCompass,
        gradient: _brandGradient,
        padding: EdgeInsets.symmetric(horizontal: gap, vertical: 10),
        // Only this part rebuilds as the compass turns.
        child: ValueListenableBuilder<double?>(
          valueListenable: _heading,
          builder: (context, heading, _) {
            final aligned =
                heading != null && qiblaTurn(qibla, heading).abs() < 5;
            return Row(children: [
              SizedBox(
                width: dial,
                height: dial,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _MiniCompassPainter(
                      heading: heading ?? 0,
                      qibla: qibla,
                      aligned: aligned,
                    ),
                  ),
                ),
              ),
              SizedBox(width: gap),
              Container(width: 1, height: 58, color: white.withValues(alpha: 0.22)),
              SizedBox(width: gap),
              Expanded(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.deenQiblaDirection,
                          style: TextStyle(
                              fontSize: AppText.secondary,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                              color: soft)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text('$angle°',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                                color: white)),
                      ),
                      Text(l.deenFromNorth,
                          style: TextStyle(
                              fontSize: AppText.caption,
                              height: 1.25,
                              color: soft)),
                      // What to do, or the news that you are facing it. (Without
                      // a compass there is nothing to turn.)
                      if (!_compassMissing) ...[
                        const SizedBox(height: 3),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(
                              aligned
                                  ? Icons.check_circle_rounded
                                  : Icons.explore_outlined,
                              size: 14,
                              color: aligned ? _alignedColor : white),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                                aligned
                                    ? l.deenQiblaAligned
                                    : l.deenQiblaTurnTo,
                                style: TextStyle(
                                    fontSize: AppText.caption,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                    color: aligned ? _alignedColor : white)),
                          ),
                        ]),
                      ],
                    ]),
              ),
              const SizedBox(width: 8),
              _roundButton(Icons.chevron_right_rounded),
            ]);
          },
        ),
      ),
    );
  }

  /// The see-through round arrow on the two gradient cards.
  Widget _roundButton(IconData icon) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.2)),
        child: Icon(icon, size: 22, color: Colors.white),
      );

  /// The full compass: the big dial with the "aligned" mark and the hint.
  void _openCompass() {
    showAppSheet<void>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: _qiblaDetail(),
      ),
    );
  }

  Widget _qiblaDetail() {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final qibla = _qibla;
    if (qibla == null) return const SizedBox.shrink();

    return Column(children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(l.deenQibla,
            style: const TextStyle(
                fontSize: AppText.heading, fontWeight: FontWeight.w800)),
      ),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(l.deenQiblaAngle(qibla.toStringAsFixed(1)),
            style: TextStyle(
                fontSize: AppText.secondary,
                color: cs.onSurface.withValues(alpha: 0.7))),
      ),
      const SizedBox(height: 14),
      // Only this part rebuilds as the compass turns.
      ValueListenableBuilder<double?>(
        valueListenable: _heading,
        builder: (context, heading, _) {
          final turn = heading == null ? 0.0 : qiblaTurn(qibla, heading);
          final aligned = heading != null && turn.abs() < 5;
          return Column(children: [
            SizedBox(
              width: 210,
              height: 210,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CompassPainter(
                    heading: heading ?? 0,
                    qibla: qibla,
                    aligned: aligned,
                    ink: cs.onSurface,
                    accent: AppColors.primary,
                    good: AppColors.success,
                    north: AppColors.danger,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_compassMissing)
              Text(l.deenCompassMissing,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: AppText.secondary,
                      color: cs.onSurface.withValues(alpha: 0.65)))
            else ...[
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: aligned
                    ? AppChip(l.deenQiblaAligned,
                        key: const ValueKey('ok'),
                        icon: Icons.check_circle_rounded,
                        tone: ChipTone.success)
                    : AppChip(l.deenQiblaTurnTo,
                        key: const ValueKey('turn'),
                        icon: Icons.explore_outlined,
                        tone: ChipTone.primary),
              ),
              const SizedBox(height: 8),
              Text(l.deenQiblaHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: AppText.caption,
                      color: cs.onSurface.withValues(alpha: 0.6))),
            ],
          ]);
        },
      ),
    ]);
  }

  /// Quran, Audio and Duas in one slim row.
  Widget _tiles() {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: _PressCard(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, color: AppColors.primary, size: 20),
                const SizedBox(width: 7),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: AppText.secondary,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface)),
                  ),
                ),
              ]),
            ),
          ),
        );

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tile(Icons.menu_book_rounded, l.deenQuran,
            () => _push(const SurahListScreen())),
        const SizedBox(width: 8),
        tile(Icons.headphones_rounded, l.deenAudio,
            () => _push(AudioScreen(title: l.deenAudio))),
        const SizedBox(width: 8),
        tile(Icons.volunteer_activism_rounded, l.deenDuas,
            () => _push(const DuasScreen())),
      ]),
    );
  }

  /// The Quran banner. Before anything has been read it invites you to the surah
  /// list; afterwards it takes you back to the verse you stopped at.
  Widget _quranBanner() {
    final l = context.l10n;
    final last = _last;
    final surah = _lastSurah;
    final resume = last != null && surah != null;

    final VoidCallback open = resume
        ? () => _push(SurahReaderScreen(surah: surah, startAyah: last.ayah))
        : () => _push(const SurahListScreen());

    const white = Colors.white;
    final narrow = MediaQuery.sizeOf(context).width < 340;
    final gap = narrow ? 8.0 : 14.0;

    return _PressCard(
      key: const ValueKey('deen-quran-banner'),
      onTap: open,
      gradient: _brandGradient,
      padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 14, 10),
      child: Row(children: [
        ExcludeSemantics(child: DeenQuranArt(width: narrow ? 64 : 86)),
        SizedBox(width: gap),
        Container(width: 1, height: 44, color: white.withValues(alpha: 0.22)),
        SizedBox(width: gap),
        Expanded(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(resume ? l.deenContinueReading : l.deenReadQuran,
                    style: const TextStyle(
                        fontSize: AppText.heading,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: white)),
                const SizedBox(height: 3),
                Text(
                    resume
                        ? l.deenLastRead(surah.english, last.ayah.toString())
                        : l.deenCloserToAllah,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppText.secondary,
                        height: 1.3,
                        color: white.withValues(alpha: 0.9))),
              ]),
        ),
        const SizedBox(width: 8),
        _roundButton(Icons.arrow_forward_rounded),
      ]),
    );
  }
}

/// "You are facing the Qibla", and the compass then, on the teal card.
const Color _alignedColor = Color(0xFF8CF2C0);

/// A card that gives a small press animation when tapped.
class _PressCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  const _PressCard({
    super.key,
    required this.child,
    required this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.gradient,
  });

  @override
  State<_PressCard> createState() => _PressCardState();
}

class _PressCardState extends State<_PressCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppRadius.lg);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          padding: widget.padding,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: radius,
            // As AppCard looks: the surface colour and a fine line, no shadow.
            color: widget.gradient == null ? cs.surface : null,
            gradient: widget.gradient,
            border: widget.gradient == null
                ? Border.all(color: cs.onSurface.withValues(alpha: 0.08))
                : null,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// The small compass of the Qibla card: a thin ring with N on it and an arrow
/// that points to the Qibla. [heading] is where the top of the phone points, in
/// degrees clockwise from north (0 without a compass), so N stays on the real
/// north and the arrow sits at [qibla] - [heading]. Both turn light green when
/// you face the Qibla.
class _MiniCompassPainter extends CustomPainter {
  final double heading;
  final double qibla;
  final bool aligned;
  _MiniCompassPainter(
      {required this.heading, required this.qibla, required this.aligned});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 2;
    final accent = aligned ? _alignedColor : Colors.white;

    canvas.drawCircle(
        c, r, Paint()..color = Colors.white.withValues(alpha: 0.05));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = aligned ? 2.6 : 1.4
        ..color = accent.withValues(alpha: aligned ? 1 : 0.55),
    );

    // N, upright, on the side where north is.
    final north = -heading * math.pi / 180;
    final at = c + Offset(math.sin(north), -math.cos(north)) * (r - 10);
    final n = TextPainter(
      text: const TextSpan(
          text: 'N',
          style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    n.paint(canvas, at - Offset(n.width / 2, n.height / 2));

    // The arrow.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate((qibla - heading) * math.pi / 180);
    final a = r - 17; // it stays inside the circle that N moves on
    canvas.drawPath(
      Path()
        ..moveTo(0, -a)
        ..lineTo(a * 0.66, a * 0.74)
        ..lineTo(0, a * 0.36)
        ..lineTo(-a * 0.66, a * 0.74)
        ..close(),
      Paint()..color = accent,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MiniCompassPainter old) =>
      old.heading != heading || old.qibla != qibla || old.aligned != aligned;
}

/// The Qibla compass: the dial (N/E/S/W) turns with the phone's heading, and
/// the Qibla marker and needle sit at (qibla - heading) from the top.
class _CompassPainter extends CustomPainter {
  final double heading;
  final double qibla;
  final bool aligned;
  final Color ink;
  final Color accent;
  final Color good;
  final Color north;

  _CompassPainter({
    required this.heading,
    required this.qibla,
    required this.aligned,
    required this.ink,
    required this.accent,
    required this.good,
    required this.north,
  });

  static double _rad(double deg) => deg * math.pi / 180;

  void _label(Canvas c, String text, Offset at, Color color) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(
              color: color, fontSize: 14, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 3;
    final arrowColor = aligned ? good : accent;

    // Face and ring.
    canvas.drawCircle(center, r, Paint()..color = ink.withValues(alpha: 0.04));
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = aligned ? 3 : 2
          ..color = aligned ? good : ink.withValues(alpha: 0.2));

    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Dial: ticks and cardinal letters turn against the heading, so N points
    // to the real north.
    canvas.save();
    canvas.rotate(-_rad(heading));
    final tick = Paint()
      ..strokeWidth = 1.4
      ..color = ink.withValues(alpha: 0.3);
    for (var i = 0; i < 72; i++) {
      final long = i % 6 == 0;
      canvas.save();
      canvas.rotate(_rad(i * 5.0));
      canvas.drawLine(
          Offset(0, -r + 4), Offset(0, -r + (long ? 14 : 8)), tick);
      canvas.restore();
    }
    const cardinals = ['N', 'E', 'S', 'W'];
    for (var i = 0; i < 4; i++) {
      final a = _rad(i * 90.0);
      canvas.save();
      canvas.rotate(a);
      canvas.translate(0, -(r - 30));
      canvas.rotate(-a + _rad(heading)); // keep the letter upright
      _label(canvas, cardinals[i], Offset.zero, i == 0 ? north : ink.withValues(alpha: 0.75));
      canvas.restore();
    }
    canvas.restore();

    // Qibla: marker on the rim and the needle pointing to it.
    canvas.save();
    canvas.rotate(_rad(qibla - heading));

    final needle = Path()
      ..moveTo(0, -(r - 50))
      ..lineTo(9, 0)
      ..lineTo(0, 10)
      ..lineTo(-9, 0)
      ..close();
    canvas.drawPath(needle, Paint()..color = arrowColor);

    // Kaaba marker.
    canvas.translate(0, -(r - 17));
    final box = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-9, -9, 18, 18), const Radius.circular(3));
    canvas.drawRRect(box, Paint()..color = const Color(0xFF1B1B1B));
    canvas.drawRect(const Rect.fromLTWH(-9, -4, 18, 3),
        Paint()..color = const Color(0xFFC9A227));
    canvas.restore();

    // Hub.
    canvas.drawCircle(Offset.zero, 5, Paint()..color = ink.withValues(alpha: 0.8));
    canvas.drawCircle(Offset.zero, 2.5, Paint()..color = arrowColor);
    canvas.restore();

    // Fixed mark at the top: where the phone is pointing.
    final mark = Path()
      ..moveTo(center.dx - 7, 0)
      ..lineTo(center.dx + 7, 0)
      ..lineTo(center.dx, 10)
      ..close();
    canvas.drawPath(mark, Paint()..color = ink.withValues(alpha: 0.6));
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.heading != heading ||
      old.qibla != qibla ||
      old.aligned != aligned ||
      old.ink != ink;
}
/// applied at once, behind the sheet.
class _PrayerSettingsSheet extends StatefulWidget {
  final PrayerSettings initial;
  final ValueChanged<PrayerSettings> onChanged;
  const _PrayerSettingsSheet({required this.initial, required this.onChanged});

  @override
  State<_PrayerSettingsSheet> createState() => _PrayerSettingsSheetState();
}

class _PrayerSettingsSheetState extends State<_PrayerSettingsSheet> {
  late PrayerSettings _s = widget.initial;

  void _set(PrayerSettings next) {
    setState(() => _s = next);
    widget.onChanged(next);
  }

  String _madhhabName(Madhhab m) {
    final l = context.l10n;
    return switch (m) {
      Madhhab.hanafi => l.madhhabHanafi,
      Madhhab.shafi => l.madhhabShafi,
      Madhhab.maliki => l.madhhabMaliki,
      Madhhab.hanbali => l.madhhabHanbali,
      Madhhab.jafari => l.madhhabJafari,
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    final jafari = _s.madhhab == Madhhab.jafari;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, 0, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.prayerSettings,
              style: const TextStyle(
                  fontSize: AppText.title, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          Text(l.madhhabAsr,
              style: const TextStyle(
                  fontSize: AppText.body, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in Madhhab.values)
              InkWell(
                onTap: () => _set(_s.copyWith(madhhab: m)),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: m == _s.madhhab
                        ? AppColors.primary.withValues(alpha: 0.16)
                        : cs.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                        color: m == _s.madhhab
                            ? AppColors.primary
                            : Colors.transparent),
                  ),
                  child: Text(_madhhabName(m),
                      style: TextStyle(
                          fontSize: AppText.secondary,
                          fontWeight: FontWeight.w600,
                          color: m == _s.madhhab ? AppColors.primary : null)),
                ),
              ),
          ]),
          const SizedBox(height: 20),
          Text(l.calcMethod,
              style: const TextStyle(
                  fontSize: AppText.body, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            key: ValueKey(_s.effectiveMethod),
            initialValue: _s.effectiveMethod,
            isExpanded: true,
            items: [
              for (final e in kPrayerMethods)
                DropdownMenuItem(
                    value: e.$1,
                    child: Text(e.$2, overflow: TextOverflow.ellipsis)),
            ],
            // Ja'fari times always use the Jafari method.
            onChanged: jafari
                ? null
                : (v) {
                    if (v != null) _set(_s.copyWith(method: v));
                  },
          ),
          const SizedBox(height: 12),
          Text(jafari ? l.prayerSettingsJafariNote : l.prayerSettingsInfo,
              style: TextStyle(
                  fontSize: AppText.caption,
                  color: cs.onSurface.withValues(alpha: 0.6))),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.doneLabel),
            ),
          ),
        ],
      ),
    );
  }
}
