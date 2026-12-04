import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/l10n.dart';
import '../providers/auth_provider.dart';
import '../services/ad_watch.dart';
import '../services/api_service.dart';
import '../services/live_sync.dart';
import '../services/youtube_link.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import 'package:flutter/services.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

/// Plays [ad] and claims its credits (the two-step claim, see [AdWatchSession]).
/// Every place that gives ad credits goes through here: it keeps the shared
/// balance in step, tells the user why nothing was given, and opens sign-in when
/// the server asks for it. Null when the user closed the ad first; otherwise the
/// caller updates its own list of ads from the result.
Future<AdWatchResult?> showAdWatch(
  BuildContext context,
  Map<String, dynamic> ad,
) async {
  final auth = context.read<AuthProvider>();
  final live = context.read<LiveSync>();
  final result = await showDialog<AdWatchResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AdWatchDialog(
      ad: ad,
      api: () => ApiService(token: auth.accessToken, userId: auth.userId),
    ),
  );
  if (result == null) return null;

  if (result.claimed) {
    final balance = result.newBalance;
    if (balance != null) {
      live.setCredits(balance);
    } else {
      unawaited(live.refreshCredits(force: true));
    }
    live.transactionHappened();
    return result;
  }
  // Credits claimed earlier may not be in the balance on screen yet.
  if (result.status == AdWatchStatus.alreadyClaimed) {
    unawaited(live.refreshCredits(force: true));
  }
  if (context.mounted) {
    showAppSnack(
      context,
      result.message ?? context.l10n.couldntAddCredits,
      type: SnackType.error,
    );
    if (result.status == AdWatchStatus.signIn) {
      Navigator.of(context).pushNamed('/login');
    }
  }
  return result;
}

/// The ad on the whole screen. It asks for a watch ticket when the video starts,
/// counts the time the video really plays and claims with the ticket. Pops with
/// an [AdWatchResult], or null when closed first. Open it with [showAdWatch].
class AdWatchDialog extends StatefulWidget {
  final Map<String, dynamic> ad;

  /// The API with the signed-in user's current token, asked for at each step.
  final ApiService Function() api;

  const AdWatchDialog({Key? key, required this.ad, required this.api})
    : super(key: key);

  @override
  State<AdWatchDialog> createState() => _AdWatchDialogState();
}

class _AdWatchDialogState extends State<AdWatchDialog>
    with WidgetsBindingObserver {
  /// How often playback is looked at; the watch time is counted in these steps.
  static const Duration _tick = Duration(milliseconds: 250);

  late YoutubePlayerController _controller;
  late final AdWatchSession _session;
  AdWatchPhase _lastPhase = AdWatchPhase.waiting;
  bool _isFullScreen = false;
  bool _foreground = true;
  bool _wasPlaying = false;
  bool _closed = false;
  Timer? _watchTimer;

  /// Really playing in front of the user: not paused, buffering or ended, and
  /// the app not in the background.
  bool get _playing =>
      _foreground && _controller.value.playerState == PlayerState.playing;

  // Our own reader first: it accepts links where "v=" is not the first
  // parameter (YouTube's "Copy link" often gives those), which the package misses.
  String _extractVideoId(String url) =>
      YoutubeLink.videoId(url) ?? YoutubePlayer.convertUrlToId(url) ?? '';

  @override
  void initState() {
    super.initState();
    // Portrait only while the ad plays: turned sideways, the player would be shown
    // on its own, without the lock on the video below.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    final videoId = _extractVideoId(widget.ad['url'] as String? ?? '');
    _controller = YoutubePlayerController(
      initialVideoId: videoId,
      flags: const YoutubePlayerFlags(
        autoPlay: true,
        mute: false,
        enableCaption: true,
        captionLanguage: 'en',
        forceHD: false,
        useHybridComposition: true,
        // The video is only watched: no controls, no seeking, no fullscreen.
        hideControls: true,
        disableDragSeek: true,
        showLiveFullscreenButton: false,
      ),
    )..addListener(_onPlayer);
    // A session per viewing: its ticket is never used again.
    _session = AdWatchSession(adId: widget.ad['id'].toString(), api: widget.api)
      ..addListener(_onSession);
    final life = WidgetsBinding.instance.lifecycleState;
    _foreground = life == null || life == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _watchTimer = Timer.periodic(_tick, (_) => _onTick());
  }

  void _onPlayer() {
    if (!mounted) return;
    if (_playing) {
      _session.playbackStarted();
    } else {
      _wasPlaying = false;
    }
  }

  void _onTick() {
    final playing = _playing;
    // A step counts only with the video playing at both ends of it.
    if (playing && _wasPlaying) _session.addPlayback(_tick);
    _wasPlaying = playing;
    if (playing) _session.playbackStarted();
  }

  void _onSession() {
    if (!mounted) return;
    final phase = _session.phase;
    if (phase != _lastPhase) {
      _lastPhase = phase;
      // The step in which the ticket arrived is not counted: the server starts
      // its own clock when it issues the ticket.
      if (phase == AdWatchPhase.watching) _wasPlaying = false;
      if (phase == AdWatchPhase.finished) {
        _close(_session.result);
        return;
      }
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _wasPlaying = false;
    // The player restarts by itself only if it was playing when the app left, and
    // its controls are hidden, so nothing else could start it again.
    if (_foreground && _session.needsMoreWatching) _controller.play();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watchTimer?.cancel();
    _session.dispose();
    _controller.removeListener(_onPlayer);
    _controller.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _claim() async {
    await _session.claim();
    if (!mounted || _closed) return;
    // The server asked for more watching: from the start when the ticket was no
    // good, or when the video has already run out.
    final phase = _session.phase;
    if (phase == AdWatchPhase.waiting ||
        (phase == AdWatchPhase.watching &&
            _controller.value.playerState == PlayerState.ended)) {
      _controller.seekTo(Duration.zero);
    }
  }

  void _close(AdWatchResult? result) {
    if (_closed || !mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    _closed = true;
    // Something may have opened on top while the server was answering.
    if (route.isCurrent) {
      Navigator.of(context).pop(result);
    } else {
      Navigator.of(context).removeRoute(route, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final dialogBg = AppColors.solid(cs);
    final titleColor = cs.onSurface;
    final subtitleColor = cs.mutedInk;
    final rewardBadgeBg = isDark
        ? AppColors.primary.withValues(alpha: 0.35)
        : cs.primary.withOpacity(0.12);
    final teal = cs.primary;
    final progressBg = AppColors.sage.withValues(alpha: 0.25);
    final waitBtnBg = cs.selectedFill;
    final waitBtnFg = cs.mutedInk;
    final timerTextColor = cs.mutedInk;

    final int reward =
        widget.ad['reward'] as int? ?? widget.ad['credits_reward'] as int? ?? 1;
    final String title = widget.ad['title'] as String? ?? 'Ad';

    final phase = _session.phase;
    // Closing now would hide whether the credits were given.
    final claiming = phase == AdWatchPhase.claiming;
    final remaining = _session.remainingSeconds;
    final status = switch (phase) {
      AdWatchPhase.waiting || AdWatchPhase.starting => 'Starting the video…',
      AdWatchPhase.startFailed => 'Not started',
      AdWatchPhase.watching => 'Watch for ${remaining}s',
      _ => 'Done!',
    };

    // The video area takes all the room between the header and the claim
    // button (the video is centred in it); the player shrinks if this is
    // slightly more than what is free.
    final mq = MediaQuery.of(context);
    final freeHeight = mq.size.height - mq.padding.vertical - 190;
    final playerRatio = (mq.size.width / freeHeight).clamp(0.5, 16 / 9);

    return YoutubePlayerBuilder(
      onEnterFullScreen: () {
        setState(() => _isFullScreen = true);
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      },
      onExitFullScreen: () {
        setState(() => _isFullScreen = false);
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      },
      player: YoutubePlayer(
        controller: _controller,
        aspectRatio: playerRatio.toDouble(),
        // No YouTube progress line: our own bar below shows the time left.
        showVideoProgressIndicator: false,
        onReady: () => _controller.play(),
        // A video shorter than the watch time plays again until it is reached.
        onEnded: (_) {
          if (_session.needsMoreWatching) _controller.seekTo(Duration.zero);
        },
      ),
      builder: (context, player) {
        if (_isFullScreen) {
          return Scaffold(
            backgroundColor: Colors.black,
            body: Center(child: player),
          );
        }
        // The ad fills the whole screen: header on top, the video in the middle,
        // progress and the claim button at the bottom.
        return PopScope(
          canPop: !claiming,
          child: Dialog.fullscreen(
            backgroundColor: dialogBg,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ─────────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: AppText.body,
                                  fontWeight: FontWeight.bold,
                                  color: titleColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Watch to earn credits',
                                style: TextStyle(
                                  fontSize: AppText.caption,
                                  color: subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: rewardBadgeBg,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Text(
                            '+$reward',
                            style: TextStyle(
                              color: teal,
                              fontWeight: FontWeight.bold,
                              fontSize: AppText.caption,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: claiming ? null : () => _close(null),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close,
                              color: subtitleColor,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── YouTube Player ──────────────────────────────────────
                  Expanded(
                    child: Center(
                      // Nothing on the video reacts to touch (no pause, no YouTube
                      // links); only the close button above and the claim button work.
                      child: IgnorePointer(
                        child: ClipRRect(
                          borderRadius: BorderRadius.zero,
                          child: player,
                        ),
                      ),
                    ),
                  ),

                  // ── Progress & Claim ────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    child: Column(
                      children: [
                        // What the server said, when the viewing can still go on.
                        if (_session.error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              _session.error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: cs.error,
                                fontSize: AppText.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.access_time_outlined,
                                  color: timerTextColor,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  status,
                                  style: TextStyle(
                                    color: timerTextColor,
                                    fontSize: AppText.secondary,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${(_session.progress * 100).round()}%',
                              style: TextStyle(
                                color: titleColor,
                                fontWeight: FontWeight.bold,
                                fontSize: AppText.secondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _session.progress,
                            minHeight: 6,
                            backgroundColor: progressBg,
                            valueColor: AlwaysStoppedAnimation<Color>(teal),
                          ),
                        ),
                        const SizedBox(height: 14),

                        SizedBox(
                          width: double.infinity,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child:
                                phase == AdWatchPhase.ready ||
                                    phase == AdWatchPhase.startFailed
                                // The app's own teal button (no party icon or emoji).
                                ? ElevatedButton(
                                    key: ValueKey(phase),
                                    onPressed: phase == AdWatchPhase.ready
                                        ? _claim
                                        : _session.tryAgain,
                                    style: AppButtons.block(AppButtons.primary),
                                    child: Text(
                                      phase == AdWatchPhase.ready
                                          ? 'Claim credits'
                                          : 'Try again',
                                    ),
                                  )
                                : ElevatedButton.icon(
                                    key: const ValueKey('wait'),
                                    onPressed: null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: waitBtnBg,
                                      disabledBackgroundColor: waitBtnBg,
                                      // Same size as the claim button, so nothing jumps.
                                      minimumSize: const Size(
                                        double.infinity,
                                        48,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.md,
                                        ),
                                      ),
                                    ),
                                    icon: Icon(
                                      Icons.access_time_outlined,
                                      size: 18,
                                      color: waitBtnFg,
                                    ),
                                    label: Text(
                                      claiming
                                          ? 'Claiming…'
                                          : _session.hasTicket
                                          ? 'Please wait...  $remaining'
                                          : 'Please wait...',
                                      style: TextStyle(
                                        color: waitBtnFg,
                                        fontSize: AppText.body,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
