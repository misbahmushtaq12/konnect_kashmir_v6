import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import 'app_snack.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/live_sync.dart';
import '../theme/app_theme.dart';
import 'app_widgets.dart';
import '../screens/ad_watch_dialog.dart';

/// The Add Credit UI: the balance card and the ads to watch for more credits.
/// Shown on the Profile screen and, on its own, by [AdCreditsScreen].
class AddCreditSection extends StatefulWidget {
  /// False where the balance is already on the screen (the Profile card).
  final bool showBalance;

  const AddCreditSection({super.key, this.showBalance = true});

  @override
  State<AddCreditSection> createState() => AddCreditSectionState();
}

class AddCreditSectionState extends State<AddCreditSection> {
  List<Map<String, dynamic>> _ads = [];
  Map<String, int> _counts = {};
  int? _credits;
  bool _loading = true;
  String? _claimingId;

  ApiService get _api {
    final auth = context.read<AuthProvider>();
    return ApiService(token: auth.accessToken, userId: auth.userId);
  }

  @override
  void initState() {
    super.initState();
    _credits = context.read<LiveSync>().credits;
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The one shared balance (kept live from the backend).
    final shared = context.watch<LiveSync>().credits;
    if (shared != null) _credits = shared;
  }

  Future<void> _load() async {
    List<Map<String, dynamic>> ads = [];
    Map<String, int> counts = {};
    int? credits;
    try {
      final r = await Future.wait([
        _api.getAvailableAds(),
        _api.getUserAdViewCounts(),
        context.read<LiveSync>().refreshCredits(),
      ]);
      ads = r[0] as List<Map<String, dynamic>>;
      counts = r[1] as Map<String, int>;
      credits = r[2] as int?;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _ads = ads;
      _counts = counts;
      _credits = credits;
      _loading = false;
    });
  }

  int _reward(Map<String, dynamic> ad) =>
      (ad['credits_reward'] as num?)?.toInt() ?? 1;
  int _max(Map<String, dynamic> ad) =>
      (ad['max_views_per_user'] as num?)?.toInt() ?? 1;

  Future<void> _watch(Map<String, dynamic> ad) async {
    final id = ad['id'].toString();
    final claimed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdWatchDialog(ad: ad),
    );
    if (claimed != true || !mounted) return;

    setState(() => _claimingId = id);
    final result = await _api.claimAdCredits(id);
    if (!mounted) return;
    setState(() => _claimingId = null);

    if (result['success'] == false) {
      showAppSnack(context, (result['error'] ?? context.l10n.couldntAddCredits)
            .toString(), type: SnackType.error);
      return;
    }

    final reward = _reward(ad);
    setState(() {
      _counts[id] = (_counts[id] ?? 0) + 1;
      _credits = (result['newBalance'] as num?)?.toInt() ??
          ((_credits ?? 0) + reward);
    });
    final live = context.read<LiveSync>();
    live.setCredits(_credits!);
    live.transactionHappened();
    showAppSnack(context, context.l10n.creditsAdded(reward), type: SnackType.success);
  }

  /// Reloads the ads and the balance (used by pull-to-refresh).
  Future<void> reload() => _load();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.showBalance) ...[
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, AppColors.primaryDark],
                ),
              ),
              child: Row(children: [
                const Icon(Icons.stars_rounded, color: Colors.white, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.l10n.yourBalance,
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: AppText.secondary)),
                        const SizedBox(height: 2),
                        if (_credits == null)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Skeleton(
                                width: 130,
                                height: 28,
                                radius: 8,
                                baseColor: Colors.white),
                          )
                        else
                          Text(
                            context.l10n.creditsCount(_credits!),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800),
                          ),
                      ]),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            ],
            Text(context.l10n.creditUnlocksOne,
                style: TextStyle(
                    fontSize: AppText.caption,
                    color: cs.onSurface.withValues(alpha: 0.6))),
            const SizedBox(height: 22),
            Text(context.l10n.watchAndEarn,
                style: TextStyle(fontSize: AppText.heading, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (_loading)
              for (var i = 0; i < 3; i++) _adSkeletonCard()
            else if (_ads.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.ondemand_video_outlined,
                        size: 40, color: AppColors.primary),
                  ),
                  const SizedBox(height: 16),
                  Text(context.l10n.noAdsNow,
                      style:
                          TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(context.l10n.noAdsHint,
                      style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.6))),
                ]),
              )
            else
              for (var i = 0; i < _ads.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 70 * i),
                  child: _adCard(_ads[i]),
                ),
    ]);
  }

  // Looks like a real ad card (thumbnail, two text lines, button) so the layout
  // does not jump when the data arrives.
  Widget _adSkeletonCard() => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const Skeleton(width: 48, height: 48, radius: AppRadius.md),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Skeleton(height: 14, radius: 6),
                    SizedBox(height: 8),
                    Skeleton(width: 110, height: 12, radius: 6),
                  ]),
            ),
            const SizedBox(width: 12),
            const Skeleton(width: 74, height: 38, radius: 999),
          ]),
        ),
      );

  Widget _adCard(Map<String, dynamic> ad) {
    final cs = Theme.of(context).colorScheme;
    final id = ad['id'].toString();
    final watched = _counts[id] ?? 0;
    final max = _max(ad);
    final done = watched >= max;
    final reward = _reward(ad);
    final busy = _claimingId == id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.play_arrow_rounded,
                color: AppColors.primary, size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((ad['title'] ?? context.l10n.sponsoredVideo).toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: AppText.body)),
              const SizedBox(height: 3),
              Text(context.l10n.adRewardProgress(reward, watched, max),
                  style: TextStyle(
                      fontSize: AppText.caption,
                      color: cs.onSurface.withValues(alpha: 0.6))),
            ]),
          ),
          const SizedBox(width: 8),
          done
              ? const Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 28)
              : busy
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.4))
                  : ElevatedButton(
                      onPressed: () => _watch(ad),
                      style: AppButtons.compact(AppButtons.primary),
                      child: Text(context.l10n.watchBtn),
                    ),
        ]),
      ),
    );
  }
}
