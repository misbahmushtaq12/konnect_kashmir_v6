import 'package:flutter/material.dart';
import 'l10n/l10n.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:konnect_kashmir/screens/login_screen.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/locale_provider.dart';
import 'services/backend_config.dart';
import 'services/api_service.dart';
import 'services/app_analytics.dart';
import 'services/deen_events.dart';
import 'services/app_links.dart';
import 'services/live_sync.dart';
import 'services/notification_service.dart';
import 'services/notifications/inbox_service.dart';
import 'services/prayer_alarm/prayer_alarm_background.dart';
import 'services/prayer_alarm/prayer_alarm_service.dart';
import 'screens/blocked_account_screen.dart';
import 'screens/leads_link_screen.dart';
import 'l10n/app_localizations.dart';
import 'screens/splash_screen.dart';
import 'screens/main_shell.dart';
import 'screens/customer_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/vendor_screen.dart';
import 'static/terms_screen.dart';
import 'static/privacy_screen.dart';
import 'static/refund_screen.dart';
import 'static/grevience_screen.dart';
import 'static/contact_screen.dart';
import 'screens/role_selection.dart';
import 'package:facebook_app_events/facebook_app_events.dart';
import 'theme/app_theme.dart';
import 'widgets/theme_reveal.dart';
import 'widgets/force_ltr.dart';
import 'force_update_gate.dart';

final facebookAppEvents = FacebookAppEvents();

/// Logs every screen that comes into view (the user journey) to Firebase Analytics.
final appRouteObserver = AppRouteObserver();

// ── 1. Make main() async and restore session before runApp ──────────────────
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Everything the first screen needs is loaded at the same time instead of one
  // after the other, so the app opens sooner.
  final authProvider = AuthProvider();
  final results = await Future.wait<Object?>([
    authProvider.restoreSession(), // keeps the user signed in
    Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey),
    ThemeProvider.load(),
    LocaleProvider.load(),
  ]);
  final themeProvider = results[2] as ThemeProvider;
  final localeProvider = results[3] as LocaleProvider;
  final liveSync = LiveSync(authProvider);
  // Before an important action the app asks whether the account has been blocked.
  ApiService.mayAct = authProvider.ensureNotBlocked;

  runApp(KonnectKashmirApp(
      authProvider: authProvider,
      themeProvider: themeProvider,
      localeProvider: localeProvider,
      liveSync: liveSync));

  // Not needed to draw the first screen, so they start after it.
  facebookAppEvents.setAutoLogAppEventsEnabled(true);
  // Firebase Analytics: opens (every start and one `daily_open` a day), who is
  // signed in, and the app language. Screens and key actions report themselves.
  AppAnalytics.instance.start();
  // What people do in Deen (audio plays, Deen visits), recorded for the admin's
  // Deen Analytics next to the website's.
  DeenEvents.instance.start(
    token: () => authProvider.accessToken,
    userId: () => authProvider.userId,
  );
  void syncAnalyticsUser() => AppAnalytics.instance.setUser(
      authProvider.userId, authProvider.user?.serverRole);
  syncAnalyticsUser();
  authProvider.addListener(syncAnalyticsUser);
  AppAnalytics.instance.setLanguage(localeProvider.locale.languageCode);
  NotificationService.instance.start(authProvider);
  // Prayer-time beeps: put the next days' alarms on the phone (needs no sign-in),
  // plan again whenever the app comes back to the front, and when the language
  // changes (the notification text is in the app language).
  PrayerAlarmService.instance.maintenance = AndroidPrayerAlarmMaintenance();
  PrayerAlarmService.instance.start();
  var alarmLanguage = localeProvider.locale.languageCode;
  localeProvider.addListener(() {
    final code = localeProvider.locale.languageCode;
    if (code == alarmLanguage) return;
    alarmLanguage = code;
    AppAnalytics.instance.setLanguage(code);
    PrayerAlarmService.instance.onLanguageChanged(code);
  });
  // Fetch the balance while the splash plays; Home then reuses it.
  if (authProvider.isAuthenticated) liveSync.refreshCredits();
}

final supabase = Supabase.instance.client;

class KonnectKashmirApp extends StatelessWidget {
  final AuthProvider authProvider;
  final ThemeProvider themeProvider;
  final LocaleProvider localeProvider;
  final LiveSync liveSync;
  const KonnectKashmirApp({
    super.key,
    required this.authProvider,
    required this.themeProvider,
    required this.localeProvider,
    required this.liveSync,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // ── 2. Use the already-initialised provider (not a fresh one) ──────
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: localeProvider),
        ChangeNotifierProvider.value(value: liveSync),
        // The signed-in user's notifications (the bell in the headers).
        ChangeNotifierProxyProvider<AuthProvider, InboxController>(
          create: (_) => InboxController(
            backend: SupabaseInboxBackend(token: () => authProvider.accessToken),
            pushSignal: NotificationService.instance.pushArrived,
          ),
          update: (_, auth, inbox) =>
              inbox!..setUser(auth.isAuthenticated ? auth.userId : null),
        ),
      ],
      child: Consumer2<ThemeProvider, LocaleProvider>(
        builder: (context, themeState, localeState, _) => MaterialApp(
        title: 'KonnectKashmir',
        navigatorKey: appNavigatorKey,
        navigatorObservers: [appRouteObserver],
        debugShowCheckedModeBanner: false,

        // Language (English / Hindi / Urdu). Urdu automatically flips the layout RTL.
        locale: localeState.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],

        // ── Light/dark follow the device; styling lives in theme/app_theme.dart
        themeMode: themeState.mode,
        // The reveal overlay handles the visual change; no per-frame colour lerp.
        themeAnimationDuration: Duration.zero,
        // The layout (icons, nav bar, cards, arrows) never mirrors, in any language.
        // Urdu words still run right-to-left inside their text, and the Arabic of
        // the Quran and duas sets its own direction.
        builder: (context, child) => ForceLtr(
            child: ThemeReveal(
                child: ForceUpdateGate(child: BlockedGate(child: child!)))),
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,

        // Flow: Splash -> Login (or Dashboard if already signed in).
        // A link that opens the app (the new-lead SMS) only picks the tab to show:
        // the app always starts at the splash. Someone who is signed in lands on
        // My Business; someone who is signed out signs in first and then sees
        // Home as usual (nothing is kept for after sign-in).
        // (No `home:` - Flutter does not allow it together with this.)
        onGenerateInitialRoutes: (initialRoute) {
          if (AppLinks.isLeadsLink(initialRoute) && authProvider.isAuthenticated) {
            MainShell.tabRequest.value = MainShell.tabMyBusiness;
          }
          // A shared business: kept until Home shows it (also after a sign-in).
          final sharedBusiness = AppLinks.businessId(initialRoute);
          if (sharedBusiness != null) {
            AppLinks.businessRequest.value = sharedBusiness;
          }
          return [
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/'),
              builder: (_) => const SplashScreen(),
            ),
          ];
        },

        // A link that opens the app while it is already running (any query string
        // is kept, which a plain `routes` entry would not match).
        onGenerateRoute: (settings) {
          if (!AppLinks.isAppLink(settings.name)) return null;
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => LeadsLinkScreen(route: settings.name ?? ''),
          );
        },

        routes: {
          '/':                (_) => const SplashScreen(),
          '/home':            (_) => const MainShell(),
          '/login':           (context) => LoginScreen(redirectMessage: context.l10n.signInToContinue),
          '/customer':        (_) => const CustomerScreen(),
          '/vendors':         (_) => const CustomerScreen(),
          '/dashboard':       (_) => const DashboardScreen(),
          '/register-vendor': (_) => const ListBusinessScreen(),
          '/jobs':            (_) => const _PlaceholderScreen(title: 'Jobs Coming Soon'),
          '/contact':         (_) => const ContactScreen(),
          '/terms':           (_) => const TermsScreen(),
          '/privacy':         (_) => const PrivacyScreen(),
          '/refund':          (_) => const RefundPolicy(),
          '/grievance':       (_) => const GrievanceScreen(),
        },
        ),
      ),
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  final String title;
  const _PlaceholderScreen({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      appBar: AppBar(
        backgroundColor: AppColors.darkBg,
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: Center(
        child: Text(
          title,
          style: const TextStyle(color: Colors.white, fontSize: AppText.heading),
        ),
      ),
    );
  }
}