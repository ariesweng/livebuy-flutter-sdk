// floating_entry_setting — host > backend `floating_setting` > built-in fallback, as ONE pure
// resolution (rb-flutter-live-entry-auto-apply-floating-setting; parity iOS
// `lbResolveFloatingEntrySetting` / Android `lbResolveFloatingEntrySetting` / RN
// `resolveFloatingEntrySetting`).
//
// `POST /sdk/config` ships the merchant's floating-entry settings under
// `data.extensions.floating_setting` (flat 8 fields). `extensions` is an OPAQUE raw bag
// (`sdk-config` capability — core does not interpret it); the reference-ui CONTAINER reads it here
// so the host no longer has to. Only `enable` / `position` / `timing` / `delay` drive the
// container; `live` / `video` are read ONLY to skip a request the backend would answer with nothing
// (rb-flutter-live-entry-show-non-live-video: `enable` closed, or `live` AND `video` both closed —
// see [lbFloatingSettingEntryActive]). They never select WHICH video shows (that is the backend's
// job); `video_source` / `video_id` are not read.
//
// PURE: no Flutter widget import, no clock, no I/O — plain Dart, deterministic to unit-test.

import 'live_entry_position_timing.dart';

/// The final, already-resolved floating-entry setting.
typedef FloatingEntrySetting = ({
  LBFloatingEntryPosition position,
  LBFloatingEntryTiming timing,

  /// Un-collapsed seconds — may be negative / non-finite; [lbLiveEntryAppearDelay] collapses them
  /// at the schedule point. Fractions are KEPT (iOS / RN parity; Android truncates because of its
  /// public `Long` signature).
  double delaySeconds,
  bool enabled,
});

/// `extensions['floating_setting']` as a plain map; anything else (missing / null / string / list)
/// → `null` ("no backend setting").
Map<Object?, Object?>? lbFloatingSettingMap(Map<String, Object?>? extensions) {
  final raw = extensions?['floating_setting'];
  return raw is Map ? raw : null;
}

/// `enable`: ONLY an explicit `0` / `'0'` / `false` closes it; everything else (missing, null, `1`,
/// `true`, `2`, `'abc'`, `'0.0'`, `' 0'` …) is open. A numeric zero of any width (`0` / `0.0`) closes,
/// like JS `=== 0`. No trimming, no numeric coercion of strings (iOS / Android / RN parity).
bool lbFloatingSettingEnabled(Object? raw) =>
    !((raw is num && raw == 0) || raw == '0' || raw == false);

/// Should the entry fetch / render at all? `enable` open AND (`live` open OR `video` open). `live` and
/// `video` BOTH explicitly closed → the backend answers `video: null`, so asking is a wasted request.
/// Only ONE of them closed is NOT enough: `live=0,video=1` still returns the latest / a specific video,
/// `live=1,video=0` still returns a running live — the backend decides, the SDK just does not ask when
/// the answer is certainly empty. Each field uses the `enable` normalisation (only an explicit `0` /
/// `0.0` / `'0'` / `false` closes; missing / null / other types = open). `wire == null` → open.
bool lbFloatingSettingEntryActive(Map<Object?, Object?>? wire) {
  if (!lbFloatingSettingEnabled(wire?['enable'])) return false;
  return lbFloatingSettingEnabled(wire?['live']) || lbFloatingSettingEnabled(wire?['video']);
}

/// Is the entry active per the backend? Unreadable config / no `floating_setting` → open.
bool lbFloatingEntryEnabled(Map<String, Object?>? extensions) =>
    lbFloatingSettingEntryActive(lbFloatingSettingMap(extensions));

/// Backend `delay` (Int on the wire; any `num` and a plain numeric string are tolerated; fractions
/// KEPT) → seconds, or `null` when it cannot be read (booleans, `null`, `''`, `' 3'`, `'abc'`,
/// `'NaN'`, objects). A `double.nan` number is unreadable too; `±Infinity` is kept (the schedule
/// point collapses it).
double? lbFloatingSettingDelay(Object? raw) {
  if (raw is num) return raw.isNaN ? null : raw.toDouble();
  if (raw is! String || raw.isEmpty || raw.trim() != raw) return null;
  final parsed = double.tryParse(raw);
  return (parsed == null || parsed.isNaN) ? null : parsed;
}

String? _wireString(Map<Object?, Object?>? map, String key) {
  final value = map?[key];
  return value is String ? value : null;
}

/// THE ONLY place the three sources are merged. Per field: a host value that is not `null` wins
/// (even a white-list-external string → normalised to the fallback, it does NOT fall back to the
/// backend; even `delaySeconds: 3`, the old default), else the backend value of the right type, else
/// the built-in fallback (`right_bottom` / `immediate` / 3 s — NOT the backend's own `left_bottom`
/// fill-in). position / timing white-lists stay strict equality (no trim, no case fold) via the
/// existing `normalize*` functions.
FloatingEntrySetting resolveFloatingEntrySetting({
  String? hostPosition,
  String? hostTiming,
  int? hostDelaySeconds,
  Map<String, Object?>? extensions,
}) {
  final wire = lbFloatingSettingMap(extensions);
  return (
    position: normalizeFloatingPosition(hostPosition ?? _wireString(wire, 'position')),
    timing: normalizeFloatingTiming(hostTiming ?? _wireString(wire, 'timing')),
    delaySeconds: hostDelaySeconds?.toDouble() ??
        lbFloatingSettingDelay(wire?['delay']) ??
        kLiveEntryDefaultDelaySeconds.toDouble(),
    enabled: lbFloatingSettingEntryActive(wire),
  );
}

/// Initial value of the appearance gate, from the extensions readable AT CONSTRUCTION. Unreadable
/// (`null`) or resolved `immediate` → `true` (the default `immediate` host's entry must be "already
/// appeared" the moment it is built); readable + resolved `delay` → `false`. Goes through the one
/// existing gate [lbLiveEntryInitialAppeared] — never a hardcoded boolean.
bool lbLiveEntryInitialAppearedFor(String? hostTiming, Map<String, Object?>? extensions) =>
    lbLiveEntryInitialAppeared(
      resolveFloatingEntrySetting(hostTiming: hostTiming, extensions: extensions).timing,
    );
