// live_entry_floating_gate — pure gate / LIVE-判準 / display-copy helpers for the floating「現正直播」
// ENTRY card (rb-flutter-live-entry-show-non-live-video; parity iOS `lbLiveEntryFloatingGate` /
// `lbLiveEntryHasPlayableURL` / `lbLiveEntryIsLiveNow` / `lbLiveEntryDisplayItem`, Android
// `LiveEntryFloatingGate.kt`, RN `liveEntryFloatingGate.ts`).
//
// The backend (`/sdk/widget/live`, inapp=1) already filters by the merchant's `floating_setting`
// (enable / live / video / video_source / video_id): it returns the live, or — when there is no live
// and `video` is on — the latest / a specific VIDEO (replay, `type = 1`; or a `type = 2` whose
// `live_status` is 0 / 2 / 3). The SDK does NOT re-select; it only asks "is there something playable?".
//
// `liveEntryGate` (live_buy_live_entry.dart, `liveStatus == 1` only) is deliberately UNTOUCHED: it still
// feeds the in-player live-now pill (`LiveNowPollController`), which must stay live-only.
//
// PURE: plain Dart, no widget import, no clock, no I/O.

import 'package:livebuy_flutter/livebuy_flutter.dart' show LBVideoItem;

/// Non-empty after trimming. Anything that is not a `String` (`null`, numbers…) counts as empty.
bool _nonBlank(Object? value) => value is String && value.trim().isNotEmpty;

/// Playable = [liveurl] OR [playbackurl] is non-empty after trimming. Nullable on purpose: the
/// native bridge may hand out `null` for either field. No file-extension rule (a non-`.m3u8` VOD is
/// fine).
bool lbLiveEntryAnyPlayableUrl(String? liveurl, String? playbackurl) =>
    _nonBlank(liveurl) || _nonBlank(playbackurl);

/// [lbLiveEntryAnyPlayableUrl] for a video.
bool lbLiveEntryHasPlayableUrl(LBVideoItem video) =>
    lbLiveEntryAnyPlayableUrl(video.liveurl, video.playbackurl);

/// The ONLY "is live right now" criterion for the floating entry: `type == 2 && liveStatus == 1`.
/// `null` → false. A `type = 1` replay that happens to carry `liveStatus == 1` is NOT live.
bool lbLiveEntryIsLiveNow(LBVideoItem? video) =>
    video != null && video.type == 2 && video.liveStatus == 1;

/// Floating-entry gate: any returned video with a playable URL shows; `null` or no playable URL →
/// `null` (= "no video": not an error, no fast retry, the poll cadence is unchanged).
LBVideoItem? lbLiveEntryFloatingGate(LBVideoItem? video) =>
    (video != null && lbLiveEntryHasPlayableUrl(video)) ? video : null;

/// The video handed to the PIXEL layer. The card draws its LIVE tag from `liveStatus == 1` alone, so a
/// non-live video that still carries `liveStatus == 1` (e.g. a `type = 1` replay) gets a copy with
/// `liveStatus: 3` (finished). Live, upcoming (`type 2 && liveStatus 0`) and everything else return the
/// SAME instance. Never reuse `switchedVideoItem` (collapsible player path; it re-derives `type` from
/// `liveStatus`, which would turn a replay into a different kind). Callers MUST route tap / close with
/// the ORIGINAL object, never this copy.
LBVideoItem lbLiveEntryDisplayItem(LBVideoItem video) =>
    (video.liveStatus == 1 && !lbLiveEntryIsLiveNow(video))
        ? _withLiveStatus(video, 3)
        : video;

LBVideoItem _withLiveStatus(LBVideoItem v, int liveStatus) => LBVideoItem(
      id: v.id,
      type: v.type,
      title: v.title,
      sessionName: v.sessionName,
      cover: v.cover,
      preview: v.preview,
      duration: v.duration,
      publishAt: v.publishAt,
      watchNum: v.watchNum,
      pvNum: v.pvNum,
      liveStatus: liveStatus,
      pin: v.pin,
      showPvNum: v.showPvNum,
      liveurl: v.liveurl,
      playbackurl: v.playbackurl,
      previewTime: v.previewTime,
      showStock: v.showStock,
      goods: v.goods,
    );
