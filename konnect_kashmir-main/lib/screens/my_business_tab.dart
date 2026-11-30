import 'dart:convert';

import 'package:flutter/material.dart';
import '../l10n/category_names.dart';
import '../l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/shared_http.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/business_share.dart';
import '../services/live_sync.dart';
import '../services/map_link.dart';
import '../widgets/category_meta.dart';
import '../widgets/app_header.dart';
import '../widgets/app_snack.dart';
import '../widgets/app_widgets.dart';
import '../widgets/error_retry.dart';
import '../widgets/floating_nav_bar.dart';
import '../services/lead_loader.dart';
import '../widgets/lead_contact_sheet.dart';
import '../theme/app_theme.dart';

import 'ad_credits_screen.dart';
import 'login_screen.dart';
import 'my_business/business_facts.dart';
import 'my_business/dashboard_parts.dart';
import 'my_business/lead_card.dart';
import 'my_business/leads_screen.dart';
import 'vendor_screen.dart';

/// My Business tab: a dashboard of the user's business (a button for each when
/// there are several), or a context.l10n.listMyBusiness prompt if they have none.
class MyBusinessTab extends StatefulWidget {
  /// False while another bottom-nav tab is showing (this tab stays alive in an
  /// IndexedStack); returning to it refreshes businesses and leads.
  final bool isActive;
  const MyBusinessTab({super.key, this.isActive = true});

  @override
  State<MyBusinessTab> createState() => _MyBusinessTabState();
}

class _MyBusinessTabState extends State<MyBusinessTab> {
  static const String _baseUrl = 'https://fmmpsqnpezjofsluirrv.supabase.co';

  List<Map<String, dynamic>> _businesses = [];
  Map<String, List<dynamic>> _leadsByVendor = {};
  bool _loading = true;
  String? _errorMsg;

  /// The business the dashboard is about.
  String? _selectedId;

  // The leads are on their way until one answer came. After that a failed
  // refresh keeps what is shown. "Could not ask" is never shown as "none".
  bool _leadsKnown = false;
  String? _leadsError;

  /// A lead did not say which business it is for (it is shown under each).
  bool _leadsUnassigned = false;

  /// Fires after every change here, so the full list of leads (a screen of its
  /// own) redraws with it.
  final ValueNotifier<int> _changes = ValueNotifier<int>(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _changes.value++;
  }

  // The one shared balance (live from the backend); null until first loaded.
  int? get _credits => context.read<LiveSync>().credits;
  int? _leadsTick;

  // Revealed lead phones stay for this session so re-opening never re-charges.
  final Map<String, String> _revealedPhones = {};
  final Set<String> _revealing = {};

  void _snack(String msg, {SnackType type = SnackType.info}) {
    if (!mounted) return;
    showAppSnack(context, msg, type: type);
  }

  /// The stored session can no longer be refreshed (server rejects it), so the
  /// only fix is a fresh sign-in. Same flow as Profile > Sign out.
  Future<void> _signInAgain() async {
    final nav = Navigator.of(context, rootNavigator: true);
    await context.read<AuthProvider>().logout();
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  // Revealed leads are saved in the backend (table unlocked_leads), so they
  // stay revealed after a cache clear, a reinstall or on another device. The
  // lead list says which ones are revealed and carries their number.
  Future<Map<String, dynamic>> _revealWithRetry(
      AuthProvider auth, String leadUserId,
      [String? vendorId]) async {
    ApiService api() =>
        ApiService(token: auth.accessToken, userId: auth.userId);
    var r = await api().revealLeadPhone(leadUserId, vendorId);
    // A rejected session is refused before anything is charged: refresh, retry.
    final err = '${r['error']}';
    if (r['success'] != true &&
        (err.contains('(401)') || err.contains('Session expired')) &&
        await auth.refreshToken()) {
      r = await api().revealLeadPhone(leadUserId, vendorId);
    }
    return r;
  }

  String _digits(String phone) => phone.replaceAll(RegExp(r'[^0-9]'), '');

  String _displayPhone(String phone) {
    final d = _digits(phone);
    if (d.length == 10) return '+91  $d';
    if (d.length == 12 && d.startsWith('91')) return '+91  ${d.substring(2)}';
    return phone;
  }

  Future<void> _callPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: _digits(phone));
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _openWhatsApp(String phone) async {
    final d = _digits(phone);
    final number = d.length == 10 ? '91$d' : d;
    try {
      await launchUrl(Uri.parse('https://wa.me/$number'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      _snack(context.l10n.couldntOpenWhatsapp, type: SnackType.error);
    }
  }

  /// Reveals the lead's contact (1 credit) and shows it in a sheet, in place.
  Future<void> _getLead(dynamic lead, String vendorId) async {
    final leadId = lead['id'].toString();
    final name = lead['user_name']?.toString() ?? context.l10n.customer;

    final cached = _revealedPhones[leadId];
    if (cached != null) {
      showLeadContactSheet(context, name, cached);
      return;
    }

    final auth = context.read<AuthProvider>();
    setState(() => _revealing.add(leadId));
    try {
      // The backend checks the credits, charges once, saves the reveal and
      // returns the number. A lead revealed before is returned without a charge.
      final result =
          await _revealWithRetry(auth, lead['user_id'].toString(), vendorId);
      if (!mounted) return;

      if (result['success'] == true && result['phone'] != null) {
        final phone = result['phone'].toString();
        final shownName = result['name']?.toString() ?? name;
        HapticFeedback.lightImpact(); // gentle buzz: contact revealed
        if (result['alreadyRevealed'] != true) {
          _loadCredits(force: true); // show the real balance
          context.read<LiveSync>().transactionHappened();
        }
        // Stop the button spinner BEFORE the sheet opens, not after it closes.
        setState(() {
          if (lead is Map) {
            lead['revealed'] = true;
            lead['phone'] = phone;
          }
          _revealedPhones[leadId] = phone;
          _revealing.remove(leadId);
        });
        await showLeadContactSheet(context, shownName, phone);
      } else {
        _snack(result['error']?.toString() ??
            context.l10n.snackCouldNotReveal, type: SnackType.error);
      }
    } catch (_) {
      _snack(context.l10n.snackNetworkError, type: SnackType.error);
    } finally {
      if (mounted && _revealing.contains(leadId)) {
        setState(() => _revealing.remove(leadId));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  // New lead activity reported by the backend refreshes the leads at once.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tick = context.watch<LiveSync>().leadsTick;
    if (_leadsTick != null && tick != _leadsTick) _load(silent: true);
    _leadsTick = tick;
  }

  @override
  void didUpdateWidget(MyBusinessTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Back on this tab: pick up new leads without showing the skeleton again.
    if (!oldWidget.isActive && widget.isActive) _load(silent: true);
  }

  @override
  void dispose() {
    _changes.dispose();
    super.dispose();
  }

  /// The business to show once [next] has arrived: one just added from here,
  /// else the one already shown, else the first (the newest).
  String? _pickSelected(List<Map<String, dynamic>> next) {
    final ids = [for (final b in next) b['id'].toString()];
    if (ids.isEmpty) return null;
    final had = {for (final b in _businesses) b['id'].toString()};
    if (had.isNotEmpty) {
      for (final id in ids) {
        if (!had.contains(id)) return id;
      }
    }
    return ids.contains(_selectedId) ? _selectedId : ids.first;
  }

  void _select(String id) {
    if (id != _selectedId) setState(() => _selectedId = id);
  }

  Future<void> _load({bool silent = false}) async {
    final auth = context.read<AuthProvider>();
    final userId = auth.userId;
    if (userId == null) {
      setState(() => _loading = false);
      return;
    }
    if (mounted && !silent) setState(() => _loading = true);
    _loadCredits(); // header balance (quiet)
    try {
      final uri = Uri.parse('$_baseUrl/rest/v1/vendors').replace(
        queryParameters: {
          'user_id': 'eq.$userId',
          'select': '*,localities(name)',
          'order': 'created_at.desc',
        },
      );
      final res = await sharedHttp
          .get(uri, headers: auth.authHeaders)
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (res.statusCode == 200) {
        final bizList = List<Map<String, dynamic>>.from(jsonDecode(res.body));
        
        final vendorIds = bizList.map((b) => b['id'].toString()).toList();

        // Show the businesses now; the leads (a second, slower request) fill in
        // when they arrive.
        final selected = _pickSelected(bizList);
        setState(() {
          _selectedId = selected;
          _businesses = bizList;
          _errorMsg = null;
          _loading = false;
        });

        Map<String, List<dynamic>> leadsByVendor = {};
        bool leadsFailed = false;
        bool unassigned = false;
        String? leadsError;
        if (vendorIds.isNotEmpty) {
          final leadsResult = await fetchLeadNames(auth, vendorIds);
          if (leadsResult['success'] == true && leadsResult['leads'] != null) {
            for (final lead in leadsResult['leads'] as List) {
              // Already revealed (saved in the backend): show the number.
              if (lead['revealed'] == true && lead['phone'] != null) {
                _revealedPhones[lead['id'].toString()] = lead['phone'].toString();
              }
              // A lead belongs to its business; if the list does not say which,
              // it is shown under each of the vendor's businesses.
              final vId = lead['vendor_id']?.toString();
              if (vId == null) unassigned = true;
              for (final target in (vId != null ? [vId] : vendorIds)) {
                leadsByVendor.putIfAbsent(target, () => []).add(lead);
              }
            }
          } else {
            leadsFailed = true;
            leadsError = leadsResult['error']?.toString();
          }
        }

        if (!mounted) return;
        if (leadsFailed) {
          // Don't wipe leads we already have with a false "0".
          final expired = (leadsError ?? '').contains('(401)') ||
              (leadsError ?? '').contains('Session expired');
          showAppSnack(
            context,
            expired
                ? context.l10n.snackSessionExpiredLeads
                : context.l10n.snackCouldntRefreshLeads(leadsError ?? ''),
            type: expired ? SnackType.warning : SnackType.error,
            duration: Duration(seconds: expired ? 12 : 4),
            action: expired
                ? SnackBarAction(label: context.l10n.signIn, onPressed: _signInAgain)
                : null,
          );
        }
        setState(() {
          _businesses = bizList;
          if (!leadsFailed) {
            _leadsByVendor = leadsByVendor;
            _leadsUnassigned = unassigned;
            _leadsKnown = true;
            _leadsError = null;
          } else if (!_leadsKnown) {
            _leadsError = leadsError ?? '';
          }
          _errorMsg = null;
          _loading = false;
        });
        return;
      }

      if (!mounted || silent) return; // a failed background refresh keeps old data
      setState(() {
        _errorMsg = 'Server returned status code: ${res.statusCode}\nResponse: ${res.body}';
        _loading = false;
      });
      return;
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _errorMsg = e.toString();
        _loading = false;
      });
    }
  }

  double _viewportHeight = 0;
  // The top line of the page (as tall as the logo in it).
  static const double _headerHeight = 56;
  // The list's bottom padding: just enough to scroll the last card clear of the
  // floating bottom bar, which the page runs behind.
  double _bottomPad = 24;

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    // Pick up the new or edited business. With one already on screen it is
    // updated in place, without going back to the loading shapes.
    if (mounted) _load(silent: _businesses.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LiveSync>(); // rebuild when the shared balance changes
    final size = MediaQuery.of(context).size;
    // The same page margin as Home, so the logo sits in the same spot on both.
    final hPad = size.width > 600 ? size.width * 0.12 : 16.0;
    _bottomPad = FloatingNavBar.bottomClearance(context);

    return SafeArea(
      // (No bottom inset here: the list pads its own end, see _bottomPad.)
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            color: context.brand,
            onRefresh: () => _load(silent: true),
            child: LayoutBuilder(builder: (context, constraints) {
              _viewportHeight = constraints.maxHeight;
              return ListView(
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              padding: EdgeInsets.fromLTRB(hPad, 12, hPad, _bottomPad),
              children: [
                MainTabHeader(
                  title: context.l10n.navMyBusiness,
                  credits: _credits,
                  action: !_loading && _errorMsg == null && _businesses.isNotEmpty
                      ? IconButton(
                          onPressed: () => _push(const ListBusinessScreen()),
                          icon: const Icon(Icons.add_circle_outline, size: 28),
                          color: context.brand,
                          padding: EdgeInsets.zero,
                          constraints:
                              const BoxConstraints(minWidth: 40, minHeight: 44),
                          style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        )
                      : null,
                ),
                if (_credits == 0)
                  _creditsBanner(context.l10n.noCreditsBanner)
                else if (_credits != null &&
                    _leadsKnown &&
                    _notOpenedEverywhere > _credits!)
                  _creditsBanner(context.l10n
                      .bizLowCredits(_credits!, _notOpenedEverywhere)),
                const SizedBox(height: 16),
                if (_loading)
                  const DashboardSkeleton()
                else if (_errorMsg != null)
                  _errorState()
                else if (_businesses.isEmpty)
                  _emptyState()
                else
                  ..._dashboard(),
              ],
              );
            }),
          ),
        ),
      ),
    );
  }

  // ── Credits ───────────────────────────────────────────────────────────────
  Future<void> _loadCredits({bool force = false}) async {
    await context.read<LiveSync>().refreshCredits(force: force);
  }

  Future<void> _openAds() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const AdCreditsScreen()));
    if (mounted) _loadCredits(force: true);
  }

  /// No credits left, or fewer than the leads waiting: with "Watch ad".
  Widget _creditsBanner(String text) {
    final cs = Theme.of(context).colorScheme;
    final message = Row(children: [
      const Icon(Icons.info_outline_rounded,
          size: 20, color: AppColors.accent),
      const SizedBox(width: 10),
      Expanded(
        child: Text(text,
            style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.85),
                fontSize: AppText.secondary,
                height: 1.3)),
      ),
    ]);
    final button = FilledButton.icon(
      onPressed: _openAds,
      icon: const Icon(Icons.play_arrow_rounded, size: 20),
      label: Text(context.l10n.watchAd),
      style: AppButtons.compact(AppButtons.primary),
    );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      // Beside each other; on a narrow screen or with large text the button
      // goes underneath, so the message keeps its room.
      child: LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < 300 ||
            MediaQuery.textScalerOf(context).scale(10) > 12;
        if (!narrow) {
          return Row(children: [
            Expanded(child: message),
            const SizedBox(width: 8),
            button,
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          message,
          const SizedBox(height: 6),
          button,
        ]);
      }),
    );
  }

  // "just now", "5 min ago", "2 hours ago", "3 days ago", else the date.
  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return context.l10n.timeJustNow;
    if (diff.inMinutes < 60) return context.l10n.minutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return context.l10n.hoursAgo(diff.inHours);
    if (diff.inDays < 7) return context.l10n.daysAgo(diff.inDays);
    // Older than a week: a plain day/month/year date that reads the same in any language.
    final l = dt.toLocal();
    return '${l.day}/${l.month}/${l.year}';
  }

  Widget _emptyState() {
    final cs = Theme.of(context).colorScheme;
    // Exact space left below the title: viewport minus list padding (12 top,
    // _bottomPad bottom), the top line, and the 16px gap under it.
    final double headerHeight = 12 + _headerHeight + 16 + _bottomPad;
    final double availableHeight =
        (_viewportHeight - headerHeight).clamp(360.0, double.infinity);

    return SizedBox(
      height: availableHeight,
      child: Center(
        child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 600),
          tween: Tween(begin: 0.0, end: 1.0),
          curve: Curves.easeOutCubic,
          builder: (context, val, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - val)),
              child: Opacity(
                opacity: val,
                child: child,
              ),
            );
          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                color: context.brand.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.storefront_rounded,
                  size: 56, color: context.brand),
            ),
            const SizedBox(height: 28),
            Text(context.l10n.noBusinessYet,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                context.l10n.listBusinessIntro,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: AppText.body,
                    height: 1.5,
                    color: cs.onSurface.withValues(alpha: 0.6)),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => _push(const ListBusinessScreen()),
              style: AppButtons.primary,
              icon: const Icon(Icons.add_business_rounded),
              label: Text(context.l10n.listMyBusiness,
                  style: TextStyle(fontSize: AppText.body, fontWeight: FontWeight.bold)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _errorState() => ErrorRetry.fromError(
        _errorMsg,
        title: ErrorRetry.isOfflineError(_errorMsg)
            ? null
            : context.l10n.couldntLoadBusiness,
        onRetry: () => _load(),
      );

  // ── The dashboard ─────────────────────────────────────────────────────────

  /// The business the dashboard shows.
  Map<String, dynamic> get _selected => _businesses.firstWhere(
        (b) => b['id']?.toString() == _selectedId,
        orElse: () => _businesses.first,
      );

  List<dynamic> _leadsOf(String id) => _leadsByVendor[id] ?? const [];

  /// Its contact is open already (paid for), here or on another device.
  bool _isOpened(dynamic lead) =>
      lead['revealed'] == true ||
      _revealedPhones.containsKey(lead['id'].toString());

  bool get _leadsLoading => !_leadsKnown && _leadsError == null;
  bool get _leadsFailed => !_leadsKnown && _leadsError != null;

  /// Leads still to open, over all the businesses (each counted once: one
  /// credit opens it).
  int get _notOpenedEverywhere => {
        for (final list in _leadsByVendor.values)
          for (final lead in list)
            if (!_isOpened(lead)) lead['id'].toString(),
      }.length;

  static String _slugName(String slug) => slug
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  List<Widget> _dashboard() {
    final l = context.l10n;
    final b = _selected;
    final id = b['id'].toString();
    final name = (b['business_name'] ?? 'Business').toString();
    final slug = b['service_type']?.toString() ?? '';
    final category =
        slug.isEmpty ? '' : categoryName(context, slug, _slugName(slug));
    final locality = b['localities'] is Map
        ? (b['localities']['name']?.toString() ?? '')
        : '';
    final live = b['is_approved'] == true;
    final leads = _leadsOf(id);
    final counts = LeadCounts.of(leads, isOpened: _isOpened);
    final loading = _leadsLoading;

    void open(LeadFilter filter) => _openLeads(id, name, filter);

    return [
      if (_businesses.length > 1) ...[
        BusinessSwitcher(
          businesses: [
            for (final other in _businesses)
              (
                id: other['id'].toString(),
                name: (other['business_name'] ?? 'Business').toString(),
                notOpened: _leadsOf(other['id'].toString())
                    .where((x) => !_isOpened(x))
                    .length,
              ),
          ],
          selected: id,
          onSelect: _select,
        ),
        const SizedBox(height: 12),
      ],
      BusinessHero(
        name: name,
        subtitle:
            [category, locality].where((s) => s.isNotEmpty).join(' • '),
        icon: CategoryMeta.of(slug).icon,
        live: live,
        verified: b['is_verified'] == true,
        // Only once it is live: the page it points to shows approved
        // businesses only. These are the owner's own details.
        onShare: !live
            ? null
            : (button) => shareBusiness(
                  button,
                  BusinessShareData(
                    id: id,
                    name: name,
                    category: category,
                    locality: locality,
                    address:
                        MapLink.split((b['address'] ?? '').toString()).text,
                    phone: (b['phone'] ?? '').toString(),
                  ),
                ),
        onEdit: () => _push(ListBusinessScreen(existingVendor: b)),
      ),
      // No figures at all when the leads could not be asked: a zero would be
      // a claim.
      if (!_leadsFailed) ...[
        const SizedBox(height: 10),
        StatRow(tiles: [
          StatTile(
            key: const ValueKey('stat-all'),
            label: l.bizAllLeads,
            value: loading ? null : counts.total,
            onTap: loading ? null : () => open(LeadFilter.all),
          ),
          if (loading || counts.recent != null)
            StatTile(
              key: const ValueKey('stat-recent'),
              label: l.bizLast7Days,
              value: loading ? null : counts.recent,
            ),
          StatTile(
            key: const ValueKey('stat-not-opened'),
            label: l.bizNotOpened,
            value: loading ? null : counts.notOpened,
            onTap: loading ? null : () => open(LeadFilter.notOpened),
          ),
        ]),
      ],
      const SizedBox(height: 18),
      ..._latestLeads(id, name),
    ];
  }

  /// How many leads the dashboard itself shows; the rest are behind "See all".
  static const int _dashboardLeads = 3;

  List<Widget> _latestLeads(String id, String name) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final ordered = newestFirst(_leadsOf(id));
    final leads = ordered.leads;
    final shown = leads.take(_dashboardLeads).toList();
    final muted = TextStyle(
        fontSize: AppText.caption,
        color: cs.onSurface.withValues(alpha: 0.7));

    Widget panel(List<Widget> children) => Container(
          width: double.infinity,
          decoration: dashboardCard(cs),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(children: children),
        );

    return [
      // "See all" goes to its own line when the two do not fit side by side.
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
              ordered.dated && leads.isNotEmpty ? l.bizLatestLeads : l.leads,
              style: TextStyle(
                  fontSize: AppText.heading,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface)),
        if (!_leadsLoading && !_leadsFailed && leads.isNotEmpty)
          TextButton(
            key: const ValueKey('see-all-leads'),
            onPressed: () => _openLeads(id, name, LeadFilter.all),
            style: TextButton.styleFrom(foregroundColor: context.brand),
            child: Text(l.bizSeeAll(leads.length),
                style: const TextStyle(
                    fontSize: AppText.secondary,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      const SizedBox(height: 6),
      if (_leadsLoading) ...const [
        Skeleton(height: 68, radius: AppRadius.md),
        SizedBox(height: 8),
        Skeleton(height: 68, radius: AppRadius.md),
      ] else if (_leadsFailed)
        panel([
          Text(l.bizLeadsFailed,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: AppText.body, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('retry-leads'),
            onPressed: () => _load(silent: true),
            style: AppButtons.compact(AppButtons.secondaryOf(context)),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l.retry),
          ),
        ])
      else if (leads.isEmpty)
        panel([
          Icon(Icons.people_outline_rounded,
              size: 32, color: cs.onSurface.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Text(l.noLeadsYet,
              style: const TextStyle(
                  fontSize: AppText.body, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(l.noLeadsHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: AppText.secondary,
                  color: cs.onSurface.withValues(alpha: 0.7))),
        ])
      else ...[
        if (_leadsUnassigned && _businesses.length > 1) ...[
          Text(l.bizAllBusinesses, style: muted),
          const SizedBox(height: 4),
        ],
        if (shown.any((x) => !_isOpened(x))) ...[
          Text(l.revealCostsCredit, style: muted),
          const SizedBox(height: 8),
        ],
        for (final lead in shown) ...[
          _leadCard(lead, id),
          const SizedBox(height: 8),
        ],
      ],
    ];
  }

  /// One lead of the business [bizId], with everything it can do.
  Widget _leadCard(dynamic lead, String bizId, {bool roomy = false}) {
    final id = lead['id'].toString();
    final date = leadDate(lead);
    final phone = _revealedPhones[id];
    return LeadCard(
      name: lead['user_name']?.toString() ?? context.l10n.customer,
      time: date == null ? null : _timeAgo(date),
      fresh: date != null && DateTime.now().difference(date).inHours < 24,
      phone: phone == null ? null : _displayPhone(phone),
      busy: _revealing.contains(id),
      roomy: roomy,
      // A second tap must not ask, or show the number, twice: neither while the
      // first is on its way, nor once it has answered but before the button
      // has been redrawn.
      onGetLead: () {
        if (_revealing.contains(id) || _revealedPhones.containsKey(id)) return;
        _getLead(lead, bizId);
      },
      onCall: () {
        if (phone != null) _callPhone(phone);
      },
      onWhatsApp: () {
        if (phone != null) _openWhatsApp(phone);
      },
    );
  }

  /// Every lead of one business, on its own screen.
  void _openLeads(String id, String name, LeadFilter filter) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/business_leads'),
        builder: (_) => LeadsScreen(
          businessName: name,
          filter: filter,
          changes: _changes,
          now: () => (
            leads: newestFirst(_leadsOf(id)).leads,
            isOpened: _isOpened,
            loading: _leadsLoading,
            failed: _leadsFailed,
            error: _leadsError,
          ),
          card: (lead) => _leadCard(lead, id, roomy: true),
          onRefresh: () => _load(silent: true),
        ),
      ),
    );
  }
}
