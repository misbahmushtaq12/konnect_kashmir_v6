import 'package:flutter/foundation.dart';

import 'api_service.dart';

/// The two-step ad claim (`claim-ad-credits`): ask for a watch ticket when the
/// video starts, send it back after the full watch time. The server records the
/// view and gives the credits only for a ticket it issued, for this viewing.

/// Why the server said no. It always answers HTTP 200, so the reason is in the
/// reply's `error` text.
enum AdClaimProblem {
  signIn,
  adGone,
  watchAgain,
  tooEarly,
  alreadyClaimed,
  limitReached,
  refused,

  /// No internet, a server fault, anything not listed: worth another try.
  other,
}

AdClaimProblem adClaimProblem(Map<String, dynamic> reply) {
  if (reply['alreadyClaimed'] == true) return AdClaimProblem.alreadyClaimed;
  final error = (reply['error'] ?? '').toString().toLowerCase();
  bool says(String part) => error.contains(part);

  if (says('watch the ad again')) return AdClaimProblem.watchAgain;
  if (says('finish watching')) return AdClaimProblem.tooEarly;
  if (says('log in') || says('session expired')) return AdClaimProblem.signIn;
  if (says('ad not found') || says('no longer active')) {
    return AdClaimProblem.adGone;
  }
  if (says('already claimed')) return AdClaimProblem.alreadyClaimed;
  if (says('already watched')) return AdClaimProblem.limitReached;
  // Admin accounts cannot claim; nor can a blocked one.
  if (says('admin') || says('blocked')) return AdClaimProblem.refused;
  return AdClaimProblem.other;
}

/// How a viewing ended, when the server had the last word.
enum AdWatchStatus {
  claimed,
  alreadyClaimed,
  limitReached,
  adGone,
  signIn,
  refused,
}

class AdWatchResult {
  const AdWatchResult(
    this.status, {
    this.message,
    this.creditsEarned,
    this.newBalance,
    this.viewCount,
    this.maxViews,
  });

  final AdWatchStatus status;

  /// The server's `error` text when no credits were given.
  final String? message;
  final int? creditsEarned;
  final int? newBalance;
  final int? viewCount;
  final int? maxViews;

  bool get claimed => status == AdWatchStatus.claimed;

  /// How many views of this ad to count now, given that [before] were counted and
  /// the ad allows [max]. A refused viewing changes nothing.
  int watchedAfter(int before, int max) => switch (status) {
    AdWatchStatus.claimed => viewCount ?? before + 1,
    AdWatchStatus.alreadyClaimed || AdWatchStatus.limitReached => max,
    _ => before,
  };
}

enum AdWatchPhase {
  /// No ticket yet: waiting for the video to play.
  waiting,

  /// Step 1 is on its way.
  starting,

  /// Step 1 failed in a way worth another try.
  startFailed,

  /// A ticket is in hand and playback is being counted.
  watching,

  /// Watched long enough: the credits can be claimed.
  ready,

  /// Step 2 is on its way.
  claiming,

  /// Over: [AdWatchSession.result] says how.
  finished,
}

/// One viewing of one ad. A new viewing needs a new session, so a ticket is never
/// used twice.
class AdWatchSession extends ChangeNotifier {
  AdWatchSession({required this.adId, required this.api});

  final String adId;

  /// Asked for at each step, so the claim goes out with the current access token.
  final ApiService Function() api;

  /// Used until the server says otherwise (and if it does not say).
  static const int _defaultSeconds = 30;

  /// Added when the server says a claim came too early.
  static const Duration _extraAfterEarly = Duration(seconds: 5);

  AdWatchPhase _phase = AdWatchPhase.waiting;
  String? _ticket;
  Duration _required = const Duration(seconds: _defaultSeconds);
  Duration _played = Duration.zero;
  String? _error;
  AdWatchResult? _result;
  bool _disposed = false;

  AdWatchPhase get phase => _phase;

  /// The `error` text to show while the viewing goes on.
  String? get error => _error;
  AdWatchResult? get result => _result;

  /// The ticket says how long to watch; before it arrives this is not known.
  bool get hasTicket => _ticket != null;

  bool get needsMoreWatching =>
      _phase == AdWatchPhase.waiting ||
      _phase == AdWatchPhase.starting ||
      _phase == AdWatchPhase.watching;

  double get progress => _ticket == null
      ? 0
      : (_played.inMilliseconds / _required.inMilliseconds).clamp(0.0, 1.0);

  int get remainingSeconds =>
      ((_required - _played).inMilliseconds / 1000).ceil();

  /// Step 1. Call whenever the video is seen playing; it asks only when this
  /// viewing has no ticket and none is on its way.
  Future<void> playbackStarted() async {
    if (_phase != AdWatchPhase.waiting) return;
    _move(AdWatchPhase.starting);
    final reply = await api().startAdWatch(adId);
    if (_disposed) return;

    final ticket = reply['watchTicket']?.toString() ?? '';
    if (reply['success'] == true && ticket.isNotEmpty) {
      final seconds = (reply['watchSeconds'] as num?)?.toInt() ?? 0;
      _ticket = ticket;
      _required = Duration(seconds: seconds > 0 ? seconds : _defaultSeconds);
      _played = Duration.zero;
      _error = null;
      _move(AdWatchPhase.watching);
      return;
    }

    final problem = adClaimProblem(reply);
    final over = _endingFor(problem, reply);
    if (over != null) {
      _finish(over);
    } else {
      _error = _errorText(reply);
      _move(AdWatchPhase.startFailed);
    }
  }

  /// After a failed step 1: the next time the video plays, it is asked again.
  void tryAgain() {
    if (_phase != AdWatchPhase.startFailed) return;
    _error = null;
    _move(AdWatchPhase.waiting);
  }

  /// Adds [time] of real playback. Only counted once there is a ticket, because
  /// the server measures from the moment it issued it.
  void addPlayback(Duration time) {
    if (_phase != AdWatchPhase.watching) return;
    _played += time;
    if (_played >= _required) {
      _played = _required;
      _error = null;
      _phase = AdWatchPhase.ready;
    }
    notifyListeners();
  }

  /// Step 2.
  Future<void> claim() async {
    final ticket = _ticket;
    if (_phase != AdWatchPhase.ready || ticket == null) return;
    _error = null;
    _move(AdWatchPhase.claiming);
    final reply = await api().claimAdCredits(adId, ticket);
    if (_disposed) return;

    if (reply['success'] == true) {
      _finish(
        AdWatchResult(
          AdWatchStatus.claimed,
          creditsEarned: (reply['creditsEarned'] as num?)?.toInt(),
          newBalance: (reply['newBalance'] as num?)?.toInt(),
          viewCount: (reply['viewCount'] as num?)?.toInt(),
          maxViews: (reply['maxViews'] as num?)?.toInt(),
        ),
      );
      return;
    }

    final problem = adClaimProblem(reply);
    final over = _endingFor(problem, reply);
    if (over != null) {
      _finish(over);
      return;
    }
    _error = _errorText(reply);
    switch (problem) {
      case AdClaimProblem.watchAgain:
        // The ticket is no good: back to step 1.
        _ticket = null;
        _played = Duration.zero;
        _move(AdWatchPhase.waiting);
      case AdClaimProblem.tooEarly:
        _required = _played + _extraAfterEarly;
        _move(AdWatchPhase.watching);
      default:
        // Same ticket, same button: the claim can be sent again.
        _move(AdWatchPhase.ready);
    }
  }

  /// The result when [problem] ends the viewing; null when it can go on.
  AdWatchResult? _endingFor(
    AdClaimProblem problem,
    Map<String, dynamic> reply,
  ) {
    final status = switch (problem) {
      AdClaimProblem.signIn => AdWatchStatus.signIn,
      AdClaimProblem.adGone => AdWatchStatus.adGone,
      AdClaimProblem.alreadyClaimed => AdWatchStatus.alreadyClaimed,
      AdClaimProblem.limitReached => AdWatchStatus.limitReached,
      AdClaimProblem.refused => AdWatchStatus.refused,
      _ => null,
    };
    if (status == null) return null;
    return AdWatchResult(
      status,
      message: _errorText(reply),
      viewCount: (reply['viewCount'] as num?)?.toInt(),
      maxViews: (reply['maxViews'] as num?)?.toInt(),
    );
  }

  String? _errorText(Map<String, dynamic> reply) {
    final text = (reply['error'] ?? reply['message'])?.toString().trim() ?? '';
    return text.isEmpty ? "Couldn't add credits. Try again." : text;
  }

  void _finish(AdWatchResult result) {
    _result = result;
    _move(AdWatchPhase.finished);
  }

  void _move(AdWatchPhase phase) {
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
