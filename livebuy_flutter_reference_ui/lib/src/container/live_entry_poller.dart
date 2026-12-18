// live_entry_poller — the `LivebuyLiveEntry` poll loop as a plain, dependency-injected state machine
// (rb-flutter-live-entry-auto-apply-floating-setting; parity iOS `LivebuyLiveEntryController.pollRound`
// / Android `LivebuyLiveEntryController.pollRound` / RN `createLiveEntryPoller`).
//
// It owns the three things the backend `floating_setting` adds to the loop:
//   1. `enable` / (`live` AND `video`) ([lbFloatingEntryEnabled]) — a closed entry never calls `fetchLatestLive` (the loop
//      itself stays alive and just skips the fetch, so a later "open" is picked up next round);
//   2. two re-reads of the SDKConfig per fetch cycle — at the START of a round (before deciding
//      `enable`) and right BEFORE `apply` (after the fetch returned) — both idempotent (an
//      unreadable config keeps the current value);
//   3. a one-time, capped wait for the config on the very first round.
//
// Flutter platform note (same as RN): the SDKConfig is only readable through the async method-channel
// call `LivebuySDK.getSdkConfig()` (no synchronous cache), so a "re-read" is an `await` here whereas
// iOS / Android read a synchronous provider. The guarantee that matters is kept: the LAST read and
// `apply` run in the same synchronous continuation (no `await` between them). Everything is
// injected, so the loop is deterministic under a fake clock. No Flutter widget import.

import 'dart:async';

import 'package:livebuy_flutter/livebuy_flutter.dart' show LBVideoItem;

import 'floating_entry_setting.dart';
import 'live_entry_floating_gate.dart' show lbLiveEntryFloatingGate;
import 'sdk_config_resolution.dart'
    show kLiveEntryFirstRoundConfigWaitCapMs, lbAwaitSdkConfigCapped;

/// Fast-retry delay after a failed round (pre-configure / network).
const Duration kLiveEntryFastRetry = Duration(seconds: 3);

/// Side effects of [createLiveEntryPoller], all injected.
class LiveEntryPollerDeps {
  const LiveEntryPollerDeps({
    required this.pollInterval,
    required this.initialExtensions,
    required this.readExtensions,
    required this.fetchLatestLive,
    required this.sleep,
    required this.isCancelled,
    required this.publishExtensions,
    required this.clearLive,
    required this.apply,
  });

  /// Read each round (a host may change `config.pollInterval` in place).
  final Duration Function() pollInterval;

  /// The extensions known at construction (an explicit `config.sdkConfig`), else `null`.
  final Map<String, Object?>? initialExtensions;

  /// Resolve the SDKConfig's `extensions`, or `null` / throw while it is not readable yet.
  final Future<Map<String, Object?>?> Function() readExtensions;

  /// The RAW `fetchLatestLive` result; the poller applies the floating gate itself
  /// ([lbLiveEntryFloatingGate]: has a playable URL), so "no playable URL" is testable here.
  final Future<LBVideoItem?> Function() fetchLatestLive;
  final Future<void> Function(Duration) sleep;
  final bool Function() isCancelled;

  /// Called only when the extensions actually changed.
  final void Function(Map<String, Object?> extensions) publishExtensions;

  /// Called after a read that left the entry disabled — hides a live that is currently shown.
  final void Function() clearLive;

  /// Apply an already-gated live (or `null`).
  final void Function(LBVideoItem? gated) apply;
}

/// One round + the loop.
class LiveEntryPoller {
  const LiveEntryPoller({required this.round, required this.run});

  /// One round; resolves to how long to wait before the next one.
  final Future<Duration> Function() round;

  /// The loop: `round`, sleep, repeat, until cancelled.
  final Future<void> Function() run;
}

/// Deep structural equality of two extension bags (JSON-shaped data from the platform channel).
bool lbSameExtensions(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !lbSameExtensions(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!lbSameExtensions(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Build the poller. `hasAwaitedConfig` lives in this closure (one poller per widget State).
LiveEntryPoller createLiveEntryPoller(LiveEntryPollerDeps deps) {
  Map<String, Object?>? current = deps.initialExtensions;
  var hasAwaitedConfig = false;

  Future<Map<String, Object?>?> safeRead() async {
    try {
      return await deps.readExtensions();
    } catch (_) {
      return null;
    }
  }

  /// Fold a read into `current` (unreadable → keep it). Returns whether the config was readable.
  bool absorb(Map<String, Object?>? next) {
    if (next == null) return false;
    if (!lbSameExtensions(next, current)) {
      current = next;
      deps.publishExtensions(next);
    }
    if (!lbFloatingEntryEnabled(current)) deps.clearLive();
    return true;
  }

  Future<bool> reload() async => absorb(await safeRead());

  /// First round only: wait (capped) for the config when it was not readable. Skipped when ready.
  Future<void> awaitConfigOnce({required bool ready}) async {
    if (ready || hasAwaitedConfig) return;
    hasAwaitedConfig = true;
    await lbAwaitSdkConfigCapped(
      capMs: kLiveEntryFirstRoundConfigWaitCapMs,
      isReady: reload,
      sleep: deps.sleep,
      isCancelled: deps.isCancelled,
    );
  }

  /// fetch → re-read → apply. The re-read and `apply` share one synchronous continuation.
  Future<Duration> fetchAndApply() async {
    try {
      final video = await deps.fetchLatestLive();
      if (deps.isCancelled()) return deps.pollInterval();
      absorb(await safeRead());
      if (deps.isCancelled()) return deps.pollInterval();
      deps.apply(lbFloatingEntryEnabled(current) ? lbLiveEntryFloatingGate(video) : null);
      return deps.pollInterval();
    } catch (_) {
      return kLiveEntryFastRetry; // NOT_CONFIGURED / network → keep state, retry soon
    }
  }

  Future<Duration> round() async {
    final ready = await reload();
    if (deps.isCancelled()) return deps.pollInterval();
    await awaitConfigOnce(ready: ready);
    if (deps.isCancelled() || !lbFloatingEntryEnabled(current)) return deps.pollInterval();
    return fetchAndApply();
  }

  Future<void> run() async {
    while (!deps.isCancelled()) {
      final wait = await round();
      if (deps.isCancelled()) return;
      await deps.sleep(wait);
    }
  }

  return LiveEntryPoller(round: round, run: run);
}

/// A cancellable `Future.delayed`: [cancel] drops the pending `Timer` (so nothing outlives an
/// unmounted widget) and completes the awaiting future so the loop can see `isCancelled` and exit.
class LiveEntrySleeper {
  Timer? _timer;
  Completer<void>? _completer;

  Future<void> sleep(Duration duration) {
    final completer = Completer<void>();
    _completer = completer;
    _timer = Timer(duration, () {
      _timer = null;
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  /// Number of pending timers (test seam; `0` after [cancel] or after the wait elapsed).
  int get pendingForTesting => _timer == null ? 0 : 1;

  void cancel() {
    _timer?.cancel();
    _timer = null;
    final completer = _completer;
    if (completer != null && !completer.isCompleted) completer.complete();
  }
}
