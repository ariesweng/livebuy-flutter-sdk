import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:livebuy_flutter/livebuy_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config_merger.dart';
import 'default_active_event.dart';
import 'default_activity_feed.dart';
import 'default_moderation.dart';
import 'default_auth_gate.dart';
import 'default_error_state.dart';
import 'default_goods_tracking.dart';
import 'default_identity_label.dart';
import 'default_info_tab.dart';
import 'default_live_bid.dart';
import 'default_moment_state.dart';
import 'default_notice_tab.dart';
import 'default_operation_rail.dart';
import 'default_product_sheet.dart';
import 'default_widget_content.dart';
import 'default_win_claim.dart';
import 'lb_ui_options.dart';
import 'video_feed_snapshot_cache.dart';

/// Marker class identifying the built-in Default template.
class DefaultTemplate {}

/// Event-join requester (livebuy-ui-event-join-and-error-state-template).
/// Injectable so the host wires the player ref's `requestEventJoin` (core emits
/// `eventJoinIntent`). The template calls this on a host-triggered「加入活動」
/// intent. When omitted, `joinEvent` still marks the item optimistically but
/// performs no core call (inert — headless).
typedef EventJoinRequester = void Function(int eid, String keyword);

/// Widget video-tap requester (fix-flutter-widget-template-handle-video-tap).
/// Injectable so the host wires navigation to a full-screen Player when a widget
/// card is tapped (RN/Flutter UI templates cannot present the native player
/// themselves — the native player is owned by the core bridge). The template
/// calls this with the tapped card's `videoId`. When omitted, `handleVideoTap`
/// is an inert no-op (headless-safe; does not change install/attach flow).
/// Mirrors RN `onVideoTap?(videoId)`; iOS/Android templates hold + present the
/// native player directly with a full `LBVideoItem`.
typedef WidgetVideoTapRequester = void Function(String videoId);

/// Guest rename-intent requester (auth-gate-template-state). Injectable so the
/// host wires the closure that calls its `LivebuyPlayerController.operationPanel
/// .simulateGuestNameEditTap()` (the core exit emitting `GUEST_NAME_EDIT_REQUEST`
/// — passthrough, non-navigation, no auto-PiP). On Flutter the core
/// `LivebuyPlayerController` exposes NO `guestNameEditRequest()` symbol the
/// template could hold (no native Player ref in Dart), so the「請求改名」forward
/// is this injectable typedef — EXACT parity with [EventJoinRequester] / RN's
/// `requestEventJoin` forward. Default `(){}` is an inert no-op (headless-safe);
/// the template draws NO rename UI and changes NO event semantics.
typedef GuestNameEditRequester = void Function();

/// View-cart requester (view-cart-event-flutter-template). The「查看購物車」CTA
/// forward — injectable so the host wires the player ref's
/// `requestViewCart(productId:)` (core emits `VIEW_CART`, notification /
/// non-navigation / no auto-PiP). `productId` is the current product detail's id
/// (商品詳情頁 CTA) or `null` (商品列表底部 CTA, so the core seam omits the
/// `product_id` key). EXACT parity with [GuestNameEditRequester] /
/// [EventJoinRequester]. Default `(_) {}` is an inert no-op (headless-safe); the
/// template owns NO cart / checkout UI and changes NO event semantics.
typedef ViewCartRequester = void Function(String? productId);

/// Video-load requester (swipe-navigate-flutter-template). Injectable so the host
/// wires the player ref's `load(videoId)` (the Flutter template holds NO native
/// player ref — `LBChannel` is not bridged to Dart). The template's
/// `navigateToPrev()` / `navigateToNext()` forwarders call this with the resolved
/// adjacent-video id so a vertical swipe can switch videos. When omitted, the
/// default `(_) {}` is an inert no-op (headless-safe) — EXACT parity with
/// [EventJoinRequester] / [GuestNameEditRequester] / `AddToCartRequester`.
typedef VideoLoadRequester = void Function(String videoId);

/// flutter-cart-add-proactive-gate-retry-token-template — injectable seam over
/// `LivebuySDK.registerPendingRetry` (parity iOS `registerPendingRetryProvider` /
/// Android `registerPendingRetryProvider`). Returns the opaque retry token.
typedef PendingRetryRegistrar = String Function(void Function() action);

/// flutter-cart-add-proactive-gate-retry-token-template — injectable seam over
/// `LivebuySDK.dispatchAuthRequired` (parity Android `dispatchAuthRequiredProvider`).
typedef AuthRequiredDispatcher = Future<bool> Function(
  String triggerAction, {
  String? videoId,
  String? retryToken,
});

/// Mute-intent forwarder (flutter-player-toggle-mute-template). Injectable so the
/// reference-ui / host wires the core `LivebuyPlayerController.setMuted` (which
/// routes to the active engine — IVS / AVPlayer) and unit tests assert the
/// forward with a `Capturing` fake. The Flutter template holds NO native player
/// ref (`LBChannel` is not bridged to Dart), so [DefaultPlayerTemplate.setMuted]
/// delegates the mute intent to this setter — EXACT parity with
/// [VideoLoadRequester] / Android `MutedSetter`. Default `(_) {}` is an inert
/// no-op (headless-safe / unit tests / no wiring → no core call; the presentation
/// half via [DefaultPlayerTemplate.handleMuted] still updates). The ACTUAL wiring
/// (`(muted) => controller.setMuted(muted)`) is injected by the downstream
/// `flutter-reference-ui` container, not this template layer.
typedef MutedSetter = void Function(bool muted);

/// Play/pause-toggle forwarder (flutter-vod-playback-progress-template, VOD-2
/// control exit). Injectable so the `flutter-reference-ui` container wires the
/// core `LivebuyPlayerController.togglePlayPause()` — EXACT parity with
/// [MutedSetter]: the Flutter template holds no native player ref, so
/// [DefaultPlayerTemplate.togglePlayPause] delegates to this closure. Default
/// `(){}` is an inert no-op (headless-safe).
typedef TogglePlayPauseRequester = void Function();

/// VOD seek forwarder (flutter-vod-playback-progress-template, VOD-2 control
/// exit). Shared shape for BOTH [DefaultPlayerTemplate.seek] and
/// [DefaultPlayerTemplate.seekBy] (injected as two SEPARATE closures — one per
/// method — since a real wiring routes them to two different core methods,
/// `LivebuyPlayerController.seek` / `.seekBy`). `liveStatus` / `duration` are
/// verbatim pass-through to the injected closure — the template does NOT
/// derive them from its own [DefaultPlayerHeaderState.isLive] /
/// [DefaultPlaybackProgressState.duration]; the caller supplies them to opt
/// into the core's `vodScrubAllowed` gate, mirroring the core's own optional-
/// gate contract. EXACT parity with [MutedSetter]: default no-op is inert
/// (headless-safe); the `flutter-reference-ui` container injects the real
/// `(seconds, {liveStatus, duration}) => controller.seek(...)` /
/// `.seekBy(...)` closures.
typedef VodSeekRequester = void Function(double seconds,
    {int? liveStatus, double? duration});

/// In-app browser opener (Task 2.3 / 2.5). Injectable so unit tests can verify
/// the diversion path with a fake opener instead of launching a real browser.
///
/// url-open-host-routing-template-flutter: this is the `LBURLOpenTarget.inApp`
/// -branch-only seam. [_openResolvedUrl] is the only caller; it always passes
/// [LBURLOpenDecision.url]`.toString()` (never the raw `diversionUrl` string).
/// See [ExternalUrlOpener] for the sibling seam that handles the other branch.
typedef InAppBrowserOpener = Future<void> Function(String url);

/// External URL opener (url-open-host-routing-template-flutter). Injectable so
/// unit tests can verify the diversion path with a fake opener instead of
/// launching a real browser / OS chooser.
///
/// This is the `LBURLOpenTarget.external`-branch-only seam — the URL is handed
/// to the SYSTEM URL router (`LaunchMode.externalApplication`); the user may
/// leave the app. MUST NOT be loaded into any WebView / in-app browser view.
/// Deliberately a SEPARATE typedef from [InAppBrowserOpener] (not one seam plus
/// a `target` parameter) so an injector cannot silently forget to branch on
/// `target` — misrouting requires writing the wrong thing, not merely omitting
/// a check.
typedef ExternalUrlOpener = Future<void> Function(String url);

/// Default opener: launches the purchase page in an in-app browser view
/// (`LaunchMode.inAppBrowserView`) so the user stays in-app, the live keeps
/// playing, and they can return. Malformed URL → safe no-op.
Future<void> _defaultInAppBrowserOpener(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
}

/// Default opener: hands the URL to the SYSTEM URL router
/// (`LaunchMode.externalApplication`, url-open-host-routing-template-flutter)
/// — the user may leave the app. Malformed URL → safe no-op. Mirrors
/// [_defaultInAppBrowserOpener]; the only difference is the [LaunchMode].
Future<void> _defaultExternalUrlOpener(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// The layout keys each Default template understands (Task 3.1 / D7). Keys the
/// backend (`sdkConfig.layout`) sends that are not in these sets are silently
/// ignored (no crash, other keys unaffected) but surfaced via a debug log.
class DefaultLayoutKeys {
  static const Set<String> player = {'productOverlay_position', 'productOverlay_style'};
  static const Set<String> widget = {'carousel_effect', 'carousel_autoPlay', 'grid_columns'};

  static void logUnknown(String scope, Map<String, Object?>? incoming) {
    if (incoming == null) return;
    final known = scope == 'widget' ? widget : player;
    for (final key in incoming.keys) {
      if (!known.contains(key)) {
        assert(() {
          debugPrint('[DefaultTemplate] unrecognized $scope layout key: $key');
          return true;
        }());
      }
    }
  }
}

/// Effective config snapshot for a single Player / Widget instance.
/// Reads config once at instantiate time (D6 — not reactive).
class EffectiveConfig {
  final SDKConfig _sdkConfig;
  final LBUIOptions? _hostOptions;

  const EffectiveConfig(this._sdkConfig, this._hostOptions);

  // templateDefaults always contains `key`, so the merge never returns null for
  // a well-known key — the old `result == null` log was dead code (D7). Unknown-key
  // detection now happens once at instantiate time via DefaultLayoutKeys.logUnknown().
  Object? layoutValue(String key, Object defaultValue) {
    final result = ConfigMerger.effectiveLayoutValue(
      key: key,
      sdkMap: _sdkConfig.layout?.player,
      hostMap: _hostOptions?.layoutPlayer,
      templateDefaults: {key: defaultValue},
    );
    return result ?? defaultValue;
  }

  Object? widgetLayoutValue(String key, Object defaultValue) {
    final result = ConfigMerger.effectiveLayoutValue(
      key: key,
      sdkMap: _sdkConfig.layout?.widget,
      hostMap: _hostOptions?.layoutWidget,
      templateDefaults: {key: defaultValue},
    );
    return result ?? defaultValue;
  }
}

/// 置頂留言（chat-message-taxonomy ⑤，messages `data.top`，parity iOS `LBPinnedMessage` / RN
/// `PinnedMessage`）。`kind` 為 wire 字串（僅 `comment`（`name` 非空）或 `host`（`name` 空），上游
/// 無法細分）。reference-ui 讀 [DefaultPlayerTemplate.pinned] 渲染置頂橫幅。
class PinnedMessage {
  final String kind;
  final String text;
  final String name;
  final int id;
  const PinnedMessage({
    required this.kind,
    required this.text,
    required this.name,
    required this.id,
  });

  /// Decode a unified POLL_RECEIVED `top` (`{kind, text, name, id}`) → [PinnedMessage] | null.
  /// 無有效置頂文字（text 空）→ null（視為無釘選）。
  static PinnedMessage? fromTop(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String || text.isEmpty) return null;
    return PinnedMessage(
      kind: raw['kind'] is String ? raw['kind'] as String : 'comment',
      text: text,
      name: raw['name'] is String ? raw['name'] as String : '',
      id: (raw['id'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PinnedMessage &&
      other.kind == kind &&
      other.text == text &&
      other.name == name &&
      other.id == id;

  @override
  int get hashCode => Object.hash(kind, text, name, id);
}

// MARK: - Replay chat bridge (fix-flutter-replay-chat-progressive-reveal-template)
//
// Flutter parity port of iOS `DefaultPlayerTemplate.ReplayChatReconcile` / Android
// `DefaultPlayerTemplate.ReplayChatReconcile` (sealed interface there; a small plain
// class hierarchy here — this file has no existing `sealed class` precedent, see
// design.md D4). Reconciles the core's `onReplayChatRevealed` "currently-revealed
// prefix" into the merged `feed` so replay (finished-live) shows chat history the
// same way iOS/Android already do.
//
// 🔴 Driven DIRECTLY by the `flutter-reference-ui` container's `onReplayChatRevealed`
// forward (`LivebuyPlayerCore.onReplayChatRevealed` → `handleReplayChatRevealed`),
// NOT by `TemplateAttachment` / the unified `LBEvent` listener. An EARLIER version of
// this bridge (`flutter-replay-chat-history-reveal-template`) wrongly routed the
// unified-listener event `LBEvent.chatHistoryLoaded` (`CHAT_HISTORY_LOADED`) into this
// method — that event is a ONE-SHOT, full-list notification fired once when comment
// pagination completes (unrelated to playback position), NOT a progressively-growing
// prefix, so it made the whole video's history append in one shot instead of
// following playback. `fix-flutter-replay-chat-progressive-reveal-template` removed
// that wiring; `TemplateAttachment` no longer has a case for `LBEvent.chatHistoryLoaded`
// at all.

/// Pure reconcile decision for [DefaultPlayerTemplate.handleReplayChatRevealed] (parity
/// iOS `ReplayChatReconcile` / Android `ReplayChatReconcile`). The core always sends
/// "the same ascending-time prefix" (longer on forward progress, shorter on seek-back /
/// cleared / switch) — this is the ONE decision point translating "incoming prefix
/// length vs. already-appended cursor" into an action.
abstract class ReplayChatReconcile {
  const ReplayChatReconcile();
}

/// Append the new tail `comments[from, to)` only (prefix grew or is unchanged;
/// `to == from` is an empty delta — a no-op, MUST NOT rebuild/flash the existing rows).
class ReplayChatAppendDelta extends ReplayChatReconcile {
  final int from;
  final int to;
  const ReplayChatAppendDelta({required this.from, required this.to});

  @override
  bool operator ==(Object other) =>
      other is ReplayChatAppendDelta && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
}

/// Clear then rebuild `comments[0, to)` in full (prefix shrank: seek backward / cleared
/// (`to == 0`) / video switch).
class ReplayChatRebuild extends ReplayChatReconcile {
  final int to;
  const ReplayChatRebuild({required this.to});

  @override
  bool operator ==(Object other) => other is ReplayChatRebuild && other.to == to;
  @override
  int get hashCode => to.hashCode;
}

/// Pure classifier (parity iOS/Android/RN `isAddToCartAuthRequired`): `true` only for the core
///「needs login」signal — [LBErrorServer] with `code == 401` (raised for an empty `buy_no`).
/// `false` for every other error (other server codes / network / generic exceptions). Extracted
/// so the route-B catch's branching is unit-testable in isolation.
bool isAddToCartAuthRequired(Object error) =>
    error is LBErrorServer && error.code == 401;

/// Pure classifier (cart-add-tier2-unify, parity iOS/Android/RN `LBError.cartAddDeduplicated`):
/// `true` only for the core 30s 重複加購 dedupe-hit — [LBErrorCartAddDeduplicated]. `false` for
/// every other error. Extracted so the route-B catch's branching is unit-testable in isolation.
bool isAddToCartDeduplicated(Object error) => error is LBErrorCartAddDeduplicated;

/// Pure decision (flutter-add-to-cart-login-gate-template, parity iOS/Android/RN
/// `addToCartRequiresLoginLocally`): does the host's global opt-in policy
/// (`LivebuySDK.requireLoginForAddToCart`) require blocking [DefaultPlayerTemplate.addToCart]
/// locally — before any network call — right now, given the current login state? Extracted so
/// the decision is unit-testable without a real `LivebuySDK` / method channel.
bool addToCartRequiresLoginLocally(bool requireLogin, bool isLoggedIn) =>
    requireLogin && !isLoggedIn;

/// Default Player template event handler (Task 6.5, 6.7).
///
/// `DISMISS_REQUEST` → `Navigator.pop(context)`
class DefaultPlayerTemplate {
  final SDKConfig sdkConfig;
  final LBUIOptions? hostOptions;
  final InAppBrowserOpener _openInAppBrowser;

  /// url-open-host-routing-template-flutter — the `external`-branch seam for
  /// [_openResolvedUrl]. See [ExternalUrlOpener] doc for the seam's contract.
  final ExternalUrlOpener _openExternalUrl;

  /// §1 — merged activity + chat feed view-model (host binds [DefaultActivityFeed.items]).
  final DefaultActivityFeed feed;

  /// 留言檢舉 / 封鎖（sdk-comment-moderation-flutter-template，parity iOS / Android / RN
  /// `template.moderation`）：長按選單 / 檢舉理由 / 條款同意 / 封鎖名單狀態機（自己的 `ChangeNotifier`；
  /// host / reference-ui 以 `ListenableBuilder` 綁定）。入口只在 [DefaultModeration.isModerationEnabled]
  /// （`sdkConfig.moderation?.enabled == true`）時存在。Zero-pixel。
  late final DefaultModeration moderation;

  /// 目前生效的 moderation config（建構時取自 [sdkConfig]，`SDK_CONFIG_REFRESHED` 時更新）。
  LBModerationConfig? _moderationConfig;

  /// §2 / §3 / §4 — win unclaimed entry + claim submit + result-state view-model.
  final DefaultWinClaim winClaim;

  /// live-activity-entry-flutter-template — merged「進行中活動」view-model
  /// (`activeEvents()` snapshot + `ACTIVE_EVENT_STARTED` fire-once push). Host
  /// binds [DefaultActiveEvent.current] / [DefaultActiveEvent.hasActiveEvent]
  /// to draw the `LBWinEntry(variant="activity")` entry + `LBActivitySheet`,
  /// and calls [DefaultActiveEvent.join] for the「立即參加」CTA (reuses the
  /// SAME [EventJoinRequester] seam as [joinEvent] — design.md D3).
  final DefaultActiveEvent activeEvent;

  /// Player error-state view-model (livebuy-ui-event-join-and-error-state-template).
  /// Host binds [DefaultErrorState.current] for `LBPErrorScreen`. The host wires
  /// its `LivebuyPlayer.onError` → [handleError]; clearing is auto-driven from
  /// the unified `VIDEO_STATE_CHANGE` via [handlePlayerStateChange].
  final DefaultErrorState errorState = DefaultErrorState();

  // expose-player-moment-state-template — five host-bindable moment view-models
  // (each its own ChangeNotifier; host binds with `ListenableBuilder`). All are
  // host-wired via the `handle*` methods below (momentState is NOT bridged to
  // Flutter — D8); only StartScreen phase is auto-wired from VIDEO_STATE_CHANGE
  // (see [handlePlayerStateChange]). READ surface public; ingestion `@internal`.

  /// StartScreen phase view-model — host draws / dismisses the opening splash.
  final DefaultStartScreenState startScreen = DefaultStartScreenState();

  /// Upcoming (直播預告 awaiting-live) view-model — host / reference-ui draw the
  /// upcoming LIVE chrome (countdown background `cover` + `scheduledStartAt`) +
  /// the opening-MP4 (`introPlaying`) gate. Parity iOS / Android `DefaultUpcomingState`.
  /// HOST-FED via [handleUpcoming] (the Flutter core forwards only the upcoming
  /// channel fields as `LBPlayerChannelInfo` — `upcoming-intro-core-flutter`).
  final DefaultUpcomingState upcoming = DefaultUpcomingState();

  /// EndScreen view-model — `next` / `hot` + optional auto-next countdown.
  final DefaultEndScreenState endScreen = DefaultEndScreenState();

  /// ProductOverlay view-model — products snapshot + in-narration active product.
  final DefaultProductOverlayState productOverlay = DefaultProductOverlayState();

  /// PlayerHeader view-model — isSubscribed / viewerCount / muted.
  final DefaultPlayerHeaderState header = DefaultPlayerHeaderState();

  /// SubtitleTrack view-model — available / enabled.
  final DefaultSubtitleState subtitle = DefaultSubtitleState();

  /// VOD playback-progress view-model (VOD-2) — position / duration / isPlaying /
  /// isReplay. Host-fed (the host echoes the native progress). `isReplay` drives
  /// the reference-ui LIVE bottom bar's "聊天室已關閉" replay variant.
  final DefaultPlaybackProgressState playbackProgress =
      DefaultPlaybackProgressState();

  /// VOD「正在介紹中的商品」清單（rb-flutter-now-introducing parity，問題 9/10）：所有
  /// `[beginTime, endTime)` 涵蓋 `playbackProgress.position` 的商品，依 `beginTime` **升冪**。純
  /// computed——讀既有 `productOverlay.products` + `playbackProgress.position`，無第二份狀態。
  /// reference-ui 的 VOD 介紹中卡輪播（真實圖 + 滿寬 + 多商品輪播）讀此清單。
  ///
  /// 註：與既有 singular `productOverlay.activeProduct`（← core narratingProduct）為不同來源——
  /// 後者是 core「講解中」單一商品，本清單是 playhead vs beginTime/endTime 推導的複數。
  List<LBProduct> get vodActiveProducts {
    final pos = playbackProgress.position;
    final hits = productOverlay.products.where((p) {
      final b = p.beginTime;
      final e = p.endTime;
      return b != null && e != null && b.toDouble() <= pos && pos < e.toDouble();
    }).toList();
    hits.sort((a, b) => (a.beginTime ?? 0).compareTo(b.beginTime ?? 0));
    return hits;
  }

  /// LIVE「正在介紹中」商品清單（rb-flutter-live-now-introducing parity，問題 7）：所有
  /// `narrate_status == 2` 的商品，依資料層 `productOverlay.products` 順序（**不 re-sort**）。後端 LIVE
  /// **可同時多件** `narrate_status == 2`（live-multi-narrating-product-contract）。純 computed——讀既有
  /// `productOverlay.products`，無第二份狀態，不改既有 singular `productOverlay.activeProduct`（← core
  /// narratingProduct 取第一件）/ pinned 卡路徑。reference-ui LIVE 介紹中卡輪播（多商品 + 分頁點）讀此清單。
  /// 對等 VOD 的 [vodActiveProducts]。Mirrors iOS / Android / RN `liveActiveProducts`.
  List<LBProduct> get liveActiveProducts =>
      productOverlay.products.where((p) => p.narrateStatus == 2).toList();

  /// 商品清單「介紹中優先」排序，統一涵蓋 LIVE 與直播回放，**排除純 VOD**
  /// （rb-flutter-vod-product-list-introducing-order-template 初版 + 本 change 訂正，parity
  /// iOS/Android同批次同設計）：
  ///
  ///   • **LIVE**（[header].isLive == true）：原樣委派 [DefaultProductOverlayState
  ///     .productsIntroducingFirst]（既有單一 `narrate_status==2` active product 置頂邏輯，
  ///     行為不變）。
  ///   • **直播回放**（`isLive == false && `[header].isFinishedLiveReplay `== true`）：把
  ///     [vodActiveProducts]（已依 beginTime 升冪排序好的「所有」`[beginTime,endTime)` 命中
  ///     商品）整批移到清單最前，維持其既有順序；其餘商品維持 [productOverlay].products 的
  ///     原始相對順序接在後面。[vodActiveProducts] 為空（無命中視窗；開場影片播放中時
  ///     [vodActiveProducts] 內部讀的 `productOverlay.products` / `playbackProgress.position`
  ///     皆已被既有介紹中閘門收斂，天然也收斂為空）時等於 [productOverlay].products（順序
  ///     不變）。
  ///   • **純 VOD 點播**（`isLive == false && `[header].isFinishedLiveReplay `== false`）：
  ///     **不置頂**——直接等於 [productOverlay].products，維持原始清單順序，不依
  ///     [vodActiveProducts] 重排。2026-09-07 使用者拍板訂正：純 VOD 排除在置頂之外，只有
  ///     直播與直播回放置頂（`flutter-vod-product-list-introducing-order-exclude-vod-template`），
  ///     對齊設計稿 `design/templates/minimal/screens.jsx:ProductListSheet` 的 `ordered` 從
  ///     一開始就只在 `live=true` 才重排的原始行為。
  ///
  /// 分支判斷 MUST 依序用明確的 [header].isLive、[header].isFinishedLiveReplay 兩個旗標，
  /// MUST NOT 用「[vodActiveProducts] 是否非空」判斷——[vodActiveProducts] 本身沒有直播狀態
  /// 閘門，理論上極端情況兩者可能同時有值；`isLive` 為 true 時 MUST 優先走 LIVE 分支。
  ///
  /// 純 computed 唯讀：MUST NOT 新增第二份狀態、MUST NOT 新增輪詢或通知管道、MUST NOT 改變既有
  /// [DefaultProductOverlayState.productsIntroducingFirst] / [vodActiveProducts] /
  /// [header].isLive / [header].isFinishedLiveReplay 任一者的既有合約——本 getter 只是在既有
  /// 排序結果之上依 live / 回放 / 純 VOD 三分支旗標擇一 forward。與
  /// [DefaultProductOverlayState.productsIntroducingFirst]（LIVE-only，同名、不同類別
  /// receiver，維持不動、繼續可單獨測試）是不同屬性、不互相取代——後者供任何只想看 LIVE 排序
  /// 的呼叫端使用，本 getter 是在它之上再組合直播回放分支的聚合版。
  ///
  /// reference-ui（`ProductSheetsModel.products`）綁定**這個**聚合 getter 取代直讀
  /// `productOverlay.productsIntroducingFirst`；排序仍是資料層職責，reference-ui MUST NOT
  /// 自行 slice / merge / 排序。
  List<LBProduct> get productsIntroducingFirst {
    if (header.isLive) return productOverlay.productsIntroducingFirst;
    if (!header.isFinishedLiveReplay) return productOverlay.products;
    final active = vodActiveProducts;
    if (active.isEmpty) return productOverlay.products;
    final activeIds = active.map((p) => p.id).toSet();
    final rest = productOverlay.products.where((p) => !activeIds.contains(p.id));
    return List.unmodifiable([...active, ...rest]);
  }

  /// swipe-navigate-flutter-template — read-only prev/next adjacent-video nav
  /// targets view-model (its own ChangeNotifier; host binds with
  /// `ListenableBuilder`). Host-fed via [handleNavTargets] (the Flutter core does
  /// NOT bridge `LBChannel` to Dart). Drives the reference-ui vertical-swipe
  /// switch-video gesture via [navigateToPrev] / [navigateToNext].
  final DefaultPlayerNavigation navigation = DefaultPlayerNavigation();

  // auth-gate-template-state — two host-bindable auth view-models (each its own
  // ChangeNotifier; host binds with `ListenableBuilder`, fan-in is automatic).
  // Driven by the unified bridge listener (route B): `AUTH_REQUIRED` →
  // [handleAuthRequired], `AUTH_STATE_CHANGED` → [handleAuthStateChanged].

  /// Auth-gate「請先登入」view-model — host binds [DefaultAuthGate.current]. A host
  /// that installs its own primary `AUTH_REQUIRED` handling sets
  /// `authGate.hostOwnsAuthGate = true` to exclude the template's auth-gate state.
  final DefaultAuthGate authGate = DefaultAuthGate();

  /// Identity-label view-model — host binds [DefaultIdentityLabel.current] for
  /// `PlayerHeader` / `ChatView`. null until the first `AUTH_STATE_CHANGED`
  /// (NOT seeded from configure identity — single source = `AUTH_STATE_CHANGED`).
  final DefaultIdentityLabel identityLabel = DefaultIdentityLabel();

  // await-toggle-and-notice-tab-template-state — goods-tracking dual switch +
  // notice-tab open-state (each its own ChangeNotifier; host binds with
  // `ListenableBuilder`). Driven by the unified bridge listener for the
  // authoritative `AWAIT/NOTICE_GOODS_CHANGED` broadcasts; seed + notice text are
  // host-fed (Flutter `LBProduct` has no isAwait flags and no channel ref here).

  /// Per-product 到貨追蹤 / 補貨通知 dual switch — host binds and reads
  /// [DefaultGoodsTracking.awaitEnabled] / [DefaultGoodsTracking.noticeEnabled].
  final DefaultGoodsTracking goodsTracking;

  /// VideoInfoPanel 公告分頁 open-state — host binds [DefaultNoticeTab.current].
  final DefaultNoticeTab noticeTab = DefaultNoticeTab();

  // player-chrome-template — two host-bindable player-chrome view-models (each its
  // own ChangeNotifier; host binds with `ListenableBuilder`, fan-in is automatic).
  // The PlayerHeader top-bar chrome補欄 lives ON the existing [header] view-model
  // (D3 — pure添欄, no new model). All host-fed via the `handle*` methods below
  // (channel / momentState are NOT bridged to Flutter — D6), like moment-state.

  /// OperationPanel side-rail view-model — ordered `{ kind, enabled }` items +
  /// bag-count + heart-burst tick + muted. Host binds and reads
  /// [DefaultOperationRail.items] / .bagCount / .heartBurstTick / .muted.
  final DefaultOperationRail operationRail = DefaultOperationRail();

  /// VideoInfoPanel info-tab + two-tab-switch view-model. `isSubscribed` reads the
  /// SAME truth as [header] (single-source, D4); the `notice` tab is gated on
  /// [noticeTab].canOpen (auto-falls-back to `info` when 公告轉空). Host binds
  /// [DefaultInfoTab.fields] / .activeTab / .isSubscribed.
  late final DefaultInfoTab infoTab =
      DefaultInfoTab(header: header, noticeTab: noticeTab);

  // product-sheet-stack-template — five host-bindable 商品 sheet-stack view-models
  // (each its own ChangeNotifier; host binds with `ListenableBuilder`, fan-in is
  // automatic). Driven by [handleProductTap] (diversion==0) + the route-B
  // [addToCart] intent (delegates the injected [_addToCartRequester]). The
  // DATA comes from the bridge `LBProduct` (price / photos / stock /
  // specifications / specOptions — supplied by product-bridge-data-core).

  /// product-detail sheet view-model — host binds [DefaultProductSheet.detail]
  /// for `LBPBottomSheet` + `LBPProductRow`. Set on a `diversion==0` productTap.
  final DefaultProductSheet productSheet = DefaultProductSheet();

  /// variant-picker view-model — host binds [DefaultVariantPicker.groups] /
  /// .selection / .selectedSpec for `LBPVariantPicker`.
  final DefaultVariantPicker variantPicker = DefaultVariantPicker();

  /// qty-stepper view-model — host binds [DefaultQtyStepper.state] for
  /// `LBPQtyStepper`.
  final DefaultQtyStepper qtyStepper = DefaultQtyStepper();

  /// mini-cart peek view-model — host binds [DefaultMiniCart.peek] for
  /// `LBPMiniCart`.
  final DefaultMiniCart miniCart = DefaultMiniCart();

  /// cart-CTA view-model — host binds [DefaultCartCTA.count] for `LBPCartCTA`.
  final DefaultCartCTA cartCTA = DefaultCartCTA();

  /// Set by the host when it installs its own primary `productTap` / 加購 handling
  /// and takes over add-to-cart via route A (`CART_ADD_REQUEST`). While true the
  /// template does NOT set product-detail state on productTap AND does NOT
  /// delegate route-B `addToCart` (avoids double-write with route A). Parity
  /// with `DefaultAuthGate.hostOwnsAuthGate` / `DefaultActivityFeed.hostOwnsActivity`.
  bool hostOwnsCart = false;

  /// Last route-B add-to-cart failure flag — host binds to show「加購失敗」(D5).
  /// Reset to false at the start of each [addToCart] attempt; set true on a
  /// throwing delegate. Exposed via [addToCartFailed].
  bool _addToCartFailed = false;

  /// True when the most recent [addToCart] attempt failed (host shows a toast).
  bool get addToCartFailed => _addToCartFailed;

  /// Last route-B add-to-cart「需登入」flag, orthogonal to [_addToCartFailed]. Set true when
  /// the route-B add threw the core「needs login」signal ([LBErrorServer] code 401, raised for an
  /// empty `buy_no`) so the reference-ui shows the login gate instead of the failure banner.
  /// Reset alongside the failure flag (new attempt / sheet open). parity iOS/Android/RN.
  bool _addToCartNeedsLogin = false;

  /// True when the most recent [addToCart] rejected with the「需登入」signal (serverError 401).
  /// Orthogonal to [addToCartFailed] — the reference-ui shows the login gate, not the banner.
  bool get addToCartNeedsLogin => _addToCartNeedsLogin;

  /// True when [addToCart] was blocked because the product has specs but the
  /// selection is not complete (host shows「請選規格」, D5). Reset at each attempt.
  bool _needsVariantSelection = false;

  /// True when the last [addToCart] was gated by an incomplete variant selection.
  bool get needsVariantSelection => _needsVariantSelection;

  /// 加購「請求中」flag（cart-add-loading-state-flutter, parity iOS/Android/RN `addToCartInFlight`）。
  /// [addToCart] 通過全部 guards 後、委派 [addToCartRequester] 前同步設 true（在第一個 `await` 之前，
  /// 使 reference-ui `final f = addToCart()` 回來時可立即讀），各結果（success / dedupe / needs-login /
  /// failure）皆設回 false；開新詳情（[_openProductDetail]）reset。與 [addToCartFailed] /
  /// [addToCartNeedsLogin] / [needsVariantSelection] 正交。**純欄位、無 notify**（template 非
  /// ChangeNotifier；reference-ui 以同步前綴讀 + await 後 setState 呈現，與既有 transient 旗標同模式）。
  bool _addToCartInFlight = false;

  /// True 當一次 [addToCart] 請求正在飛（已通過 guards、尚未回結果）。reference-ui 據此鎖加購 CTA /
  /// 顯示 spinner（spinner +「加入中…」、鎖 stepper/規格）。預設 false。
  bool get addToCartInFlight => _addToCartInFlight;

  /// 會員等級限定旗標（restriction-gate ②），由統一 `VIDEO_OPEN` 事件的 `is_restriction`
  /// 衍生（`== 1` → true）供 reference-ui 疊升級遮罩。**軟性顯示閘門**：core 不擋播放。
  /// Flutter 無 `ingestChannel()`，故由 [TemplateAttachment] 路由 `VIDEO_OPEN` 呼叫
  /// [applyRestriction]（iOS / Android 由 `ingestChannel` 衍生）。預設 false。其自有
  /// `ChangeNotifier`（reference-ui 併入 `Listenable.merge`），內建 diff-then-notify。
  final ValueNotifier<bool> restriction = ValueNotifier<bool>(false);

  /// 置頂留言（chat-message-taxonomy ⑤），由 [handlePinned] 從 `poll.top` 設定，供 reference-ui
  /// 渲染置頂橫幅。冪等：每輪以當前釘選狀態覆蓋，取消釘選 → null。其自有 `ValueNotifier`
  /// （reference-ui 併入 `Listenable.merge`），內建 diff-then-notify（值相等 `==` 不重發）。
  final ValueNotifier<PinnedMessage?> pinned = ValueNotifier<PinnedMessage?>(null);

  /// 置頂留言 view-model（chat-message-taxonomy ⑤，來自 `poll.top`）。無釘選 → null。
  PinnedMessage? get pinnedMessage => pinned.value;

  /// 由統一 `POLL_RECEIVED` 的 `top` 設定置頂（`{kind, text, name, id}`；text 空 / 缺 → null）。
  /// `ValueNotifier` 內建 diff-then-notify。由 [TemplateAttachment] 的 push 路由後呼叫。
  void handlePinned(Object? top) => pinned.value = PinnedMessage.fromTop(top);

  /// 會員等級限定 view-model（restriction-gate ②）。reference-ui 讀此值在 `isRestricted`
  /// 時疊升級遮罩；core 不擋播放（軟性顯示閘門）。預設 false。
  bool get isRestricted => restriction.value;

  /// 由統一 `VIDEO_OPEN` 事件的 `is_restriction` 衍生 `isRestricted`（`== 1` → true，
  /// 非 1 / 缺欄 → false fail-open）。`ValueNotifier` 內建 diff-then-notify（相同值不重發），
  /// 對齊 iOS `ingestChannel` 的 coalescing 語意。由 [TemplateAttachment] 的 `VIDEO_OPEN`
  /// case 呼叫（Flutter 無 ingestChannel）。
  void applyRestriction(bool restricted) => restriction.value = restricted;

  /// 通用 loading cover（player-loading-cover-background-template-flutter），channel-derived、
  /// 不分 upcoming，映射 `channel.cover`，供 host / reference-ui 在播放器 loading 期
  /// （`startPhase == LOADING` 的 loading surface）把純色底改繪成封面圖背景（實際像素由後續
  /// reference-ui change 繪製）。**MUST 與既有 upcoming-scoped [DefaultUpcomingState.cover]
  /// 語意分離、並存**——`loadingCover` 涵蓋一般 live / VOD / upcoming 的 loading 期，
  /// `upcoming.cover` 專供直播預告倒數背景。Flutter 無 `ingestChannel()`，故本欄位由 host 呼叫
  /// [applyLoadingCover] 餵入（parity [restriction] / [applyRestriction]）；host-wiring
  /// （`onChannelChange` → reference-ui `forwardChannelChangeToTemplate` 餵入）留給後續
  /// `player-loading-cover-background-reference-ui-flutter` change——[applyLoadingCover]
  /// 目前 MUST NOT 被任何生產呼叫端呼叫。預設 `""`。其自有 `ValueNotifier`（reference-ui 併入
  /// `Listenable.merge`），內建 diff-then-notify。
  final ValueNotifier<String> loadingCoverNotifier = ValueNotifier<String>('');

  /// 通用 loading cover view-model（對齊 iOS/Android 已使用的跨平台公開欄位名 `loadingCover`）。
  /// 預設 `""`；由 [applyLoadingCover] 原樣 passthrough（template 本身 MUST NOT 載入圖片、
  /// MUST NOT 繪製任何視覺）。
  String get loadingCover => loadingCoverNotifier.value;

  /// 由 host 呼叫，原樣 passthrough `cover` 字串（`channel.cover ?? ""`），parity
  /// [applyRestriction]。`ValueNotifier` 內建 diff-then-notify（相同值不重複通知）。目前
  /// MUST NOT 被任何生產呼叫端呼叫——host-wiring 留給後續 reference-ui 層 change。
  void applyLoadingCover(String cover) => loadingCoverNotifier.value = cover;

  /// 當前影片短碼（cart-add-tier2-unify），由統一 `VIDEO_OPEN` 事件（`params.video_id`）追蹤，
  /// 串接進 [addToCart] → `LBAddToCartOptions.videoId`，使 core 的 `CART_ADD_REQUEST` 帶正確
  /// `video_id`。Flutter 無 `ingestChannel()`，故由 [TemplateAttachment] VIDEO_OPEN 呼叫
  /// [setCurrentVideoId]。null until first VIDEO_OPEN（事件 `video_id` 退化為 `""`，不阻擋加購）。
  String? _currentVideoId;

  /// 當前影片短碼（cart-add-tier2-unify）。供測試 / host 檢視。
  String? get currentVideoId => _currentVideoId;

  /// 由統一 `VIDEO_OPEN` 事件的 `video_id` 追蹤當前影片短碼（cart-add-tier2-unify）。
  /// pure assignment（無像素影響、不 notify）。空 / 非字串 → 不覆寫（fail-safe）。由
  /// [TemplateAttachment] 的 `VIDEO_OPEN` case 呼叫（Flutter 無 ingestChannel）。
  void setCurrentVideoId(String? videoId) {
    if (videoId != null && videoId.isNotEmpty) _currentVideoId = videoId;
  }

  /// 當前 channel 的「更多商品」候選清單(`LBChannel.otherGoods`,
  /// expose-other-goods-recommendations-template)。Flutter 無 `ingestChannel()`,
  /// 由 host 呼叫 [setOtherGoods] 餵入(parity `setCurrentVideoId` / `setShopId`)。
  /// [_openProductDetail] 開啟商品詳情時據此算出
  /// `LBProductDetailState.recommendations`(排除目前商品、不裁切張數)。未餵入 /
  /// headless 單元測試時為空清單。
  List<LBProduct> _currentOtherGoods = const [];

  /// Host-fed「更多商品」候選清單(`channel.otherGoods`)。pure assignment(無像素
  /// 影響、不 notify)——下次開啟商品詳情時才生效(parity `setCurrentVideoId`)。
  void setOtherGoods(List<LBProduct>? otherGoods) {
    _currentOtherGoods = otherGoods ?? const [];
  }

  final AddToCartRequester _addToCartRequester;

  // live-bid-flutter-template — 搶購下標與得標視窗（parity iOS / Android / RN）。

  /// 搶購下標 delegate（預設 [defaultBidRequester] → `LivebuySDK.placeBid`）。
  final BidRequester _bidRequester;

  /// 得標確認 delegate（預設 [defaultBidConfirmRequester] → `LivebuySDK.confirmBidWin`，fire-and-forget）。
  final BidConfirmRequester _bidConfirmRequester;

  /// 「恭喜搶購成功」視窗 view-model（自己的 ChangeNotifier；host / reference-ui 以
  /// `ListenableBuilder` 綁定）。由 [TemplateAttachment] 的 `BID_WON` 經 [handleBidWon] 餵入。
  final DefaultBidWon bidWon = DefaultBidWon();

  /// keyword-bid-result-toast-flutter-template — 聊天關鍵字下標結果通知（自己的 ChangeNotifier；
  /// reference-ui 監聽後顯示提示）。由 [TemplateAttachment] 的 `BID_PLACE_RESULT` 經 [handleBidPlaceResult] 餵入。
  final DefaultKeywordBidResult keywordBidResult = DefaultKeywordBidResult();

  /// 最近一次搶購下標結果；null = 這次嘗試 / 這個明細還沒有結果。純欄位、無 notify（同
  /// [addToCartFailed]：template 非 ChangeNotifier，reference-ui 在 `await addToCart()` 後讀取）。
  LBBidOutcome? _bidOutcome;

  /// 最近一次搶購下標結果（`LBBidOutcomePlaced` / `LBBidOutcomeFailed(code)`）或 null。每次新的
  /// [addToCart]、開啟商品明細、換片時重設為 null。
  LBBidOutcome? get bidOutcome => _bidOutcome;

  /// 開啟中商品的商品層 `limitNum`，供選規格時回退（[effectiveLimitNum]）。
  int _openProductLimitNum = 0;

  /// 搶購模式 = 搶購場直播中（`header.isFlashSale && header.isLive`）。
  bool get isBidMode => header.isFlashSale && header.isLive;

  /// The shop id used to build route-B `LBAddToCartOptions` (host-supplied — the
  /// Flutter bridge `LBProduct` has no shopId; the host knows it from its
  /// `channel`). Empty until [setShopId] is called. Since
  /// flutter-add-to-cart-channel-shop-id-template it is the SECOND source of the
  /// add-to-cart shopId (after the channel shop id fed via [handleChannelShopId]).
  String _shopId = '';

  /// flutter-add-to-cart-channel-shop-id-template — 當前頻道商家 id（`LBPlayerChannelInfo.shopId`），
  /// 由 host／容器經 [handleChannelShopId] 餵入。與 host 的 [setShopId] 分開存放，容器餵入時
  /// 不會覆寫 host 設的值。刻意不在 [handleVideoSwitch] 重設（換片事件與頻道資料先後無保證；
  /// 每次頻道資料都會帶 `shopId`，覆寫即可保證不沿用前一支的值）。
  String _channelShopId = '';

  /// 目前快取的頻道商家 id（供測試 / host 檢視）。未餵入時為空字串。
  String get channelShopId => _channelShopId;

  // `channel.start` non-empty drives the StartScreen splash phase (D2). It is
  // NOT carried by VIDEO_STATE_CHANGE, so the host supplies it via
  // [handleStartUrl] / [handleUpcoming]; default false → no-splash path
  // (loading → done). Both sources are `channel.start` (one authoritative field).
  bool _hasStart = false;

  // upcoming-intro-template — the latest canonical player state, cached by
  // [handlePlayerStateChange] so [handleUpcoming] (the host calls it on channel load,
  // typically right after the state callback) can derive `upcoming` against it.
  // Parity with the Android template's cached `lastState`.
  String _lastState = 'loading';

  final EventJoinRequester _eventJoinRequester;

  final GuestNameEditRequester _guestNameEditRequester;

  /// view-cart-event-flutter-template — host-wired `requestViewCart(productId)`
  /// delegate for [openCart]. Default `(_) {}` is an inert no-op (headless-safe).
  final ViewCartRequester _viewCartRequester;

  /// swipe-navigate-flutter-template — host-wired `load(videoId)` delegate for the
  /// nav forwarders. Default `(_) {}` is an inert no-op (headless-safe).
  final VideoLoadRequester _videoLoadRequester;

  /// flutter-cart-add-proactive-gate-retry-token-template — test-injectable seams for the
  /// proactive add-to-cart gate's retry-token registration + AUTH_REQUIRED dispatch.
  /// Defaults point at `LivebuySDK.*` (source-compatible).
  final PendingRetryRegistrar _registerPendingRetry;
  final AuthRequiredDispatcher _dispatchAuthRequired;

  /// flutter-player-toggle-mute-template — reference-ui/host-wired mute-intent
  /// forwarder for [setMuted] / [toggleMute] (`(muted) =>
  /// controller.setMuted(muted)`). Default `(_) {}` is an inert no-op
  /// (headless-safe). Mirrors Android `setMutedRequester`.
  final MutedSetter _setMutedRequester;

  /// flutter-vod-playback-progress-template — reference-ui/host-wired
  /// play/pause forwarder for [togglePlayPause] (`() =>
  /// controller.togglePlayPause()`). Default `(){}` is an inert no-op
  /// (headless-safe).
  final TogglePlayPauseRequester _togglePlayPauseRequester;

  /// flutter-vod-playback-progress-template — reference-ui/host-wired absolute
  /// seek forwarder for [seek] (`(seconds, {liveStatus, duration}) =>
  /// controller.seek(seconds, liveStatus: liveStatus, duration: duration)`).
  /// Default is an inert no-op (headless-safe).
  final VodSeekRequester _seekRequester;

  /// flutter-vod-playback-progress-template — reference-ui/host-wired relative
  /// seek forwarder for [seekBy] (`(seconds, {liveStatus, duration}) =>
  /// controller.seekBy(seconds, liveStatus: liveStatus, duration: duration)`).
  /// A SEPARATE closure from [_seekRequester] (independent injection; same
  /// [VodSeekRequester] shape). Default is an inert no-op (headless-safe).
  final VodSeekRequester _seekByRequester;

  /// chat-history-video-switch-cache-flutter — process-level bounded cache (parity
  /// iOS/Android `VideoFeedSnapshotCache.shared`, D3) so an in-place video switch back to an
  /// already-visited video restores its chat/activity history instead of showing empty.
  /// Defaults to the shared singleton; tests inject an independent instance (or call
  /// `VideoFeedSnapshotCache.shared.resetForTesting()`) to avoid cross-test bleed.
  final VideoFeedSnapshotCache _feedSnapshotCache;

  DefaultPlayerTemplate({
    required this.sdkConfig,
    this.hostOptions,
    InAppBrowserOpener? openInAppBrowser,
    // url-open-host-routing-template-flutter — the `external`-branch seam.
    // Optional named parameter; omitted → falls back to `_defaultExternalUrlOpener`
    // (`LaunchMode.externalApplication`). Existing call sites are unaffected
    // (Dart named constructor parameters, no positional/trailing-lambda ordering
    // hazard like Kotlin/Swift).
    ExternalUrlOpener? openExternalUrl,
    DefaultActivityFeed? feed,
    // win-claim-email-submit-flutter-template: DEPRECATED EMAIL-LESS seam. Kept
    // (shape unchanged) so existing hosts still compile — Dart does NOT allow a
    // fewer-parameter callback to be assigned to a wider function type, so this
    // parameter's type could not be swapped in place without BREAKING them
    // (design.md D5). Removal: next MAJOR. Use [claimContactSubmitter].
    // ignore: deprecated_member_use_from_same_package
    @Deprecated('EMAIL-LESS seam — 改用 claimContactSubmitter；下一個 major 移除。')
    AwardClaimSubmitter? claimSubmitter,
    /// win-claim-email-submit-flutter-template — contact-carrying claim seam. The
    /// host wires `controller.requestAwardClaim` (identical shape, tear-off works)
    /// so the email collected by the `LBWinSheet` reaches core. When omitted the
    /// submit is an inert no-op (headless) but the in-flight state machine still runs.
    AwardClaimContactSubmitter? claimContactSubmitter,
    EventJoinRequester? eventJoinRequester,
    GuestNameEditRequester? guestNameEditRequester,
    ViewCartRequester? viewCartRequester,
    GoodsTrackingSetter? setAwaitGoods,
    GoodsTrackingSetter? setNoticeGoods,
    AddToCartRequester? addToCartRequester,
    VideoLoadRequester? videoLoadRequester,
    PendingRetryRegistrar? registerPendingRetryProvider,
    AuthRequiredDispatcher? dispatchAuthRequiredProvider,
    MutedSetter? setMutedRequester,
    TogglePlayPauseRequester? togglePlayPauseRequester,
    VodSeekRequester? seekRequester,
    VodSeekRequester? seekByRequester,
    // live-bid-flutter-template — 搶購下標 / 得標確認 delegates（預設接 core）。
    BidRequester? bidRequester,
    BidConfirmRequester? bidConfirmRequester,
    // chat-history-video-switch-cache-flutter — optional override seam (design.md D3).
    // Defaults to the process-level `VideoFeedSnapshotCache.shared` singleton; tests inject an
    // independent instance to avoid cross-test bleed.
    VideoFeedSnapshotCache? feedSnapshotCache,
    // sdk-comment-moderation-flutter-template — 留言檢舉 / 封鎖的 core 呼叫縫、條款同意紀錄與 config
    // provider（皆選用）。預設：接真實 `LivebuySDK` / native-backed 同意紀錄（`NativeModerationTermsStore`，原生方法缺席時降級
    // 為記憶體；host 注入的 store 優先）/ 本 template 持有的 config（建構時取 `sdkConfig.moderation`，隨 `SDK_CONFIG_REFRESHED` 更新）。
    ModerationService? moderationService,
    ModerationTermsStore? moderationTermsStore,
    LBModerationConfig? Function()? moderationConfigProvider,
    // comment-moderation-own-comment-flutter-template — 「自己的留言不可長按」的判斷縫（皆選用）。預設：
    // 對 core `LivebuySDK.isOwnAuthorKey` 非同步探測並快取（未命中視為非自己）；測試 / host 可覆寫。
    bool Function(String? author)? isOwnAuthor,
    OwnAuthorProbe? ownAuthorProbe,
    // comment-moderation-adjustments-flutter-template — 條款模式的讀取縫（選用；每次決定時才呼叫、不快取）。
    // 預設讀 core `LivebuySDK.moderationTermsMode`；測試可注入。
    LBModerationTermsMode Function()? moderationTermsModeProvider,
  })  : _openInAppBrowser = openInAppBrowser ?? _defaultInAppBrowserOpener,
        _openExternalUrl = openExternalUrl ?? _defaultExternalUrlOpener,
        feed = feed ?? DefaultActivityFeed(),
        _feedSnapshotCache = feedSnapshotCache ?? VideoFeedSnapshotCache.shared,
        _eventJoinRequester = eventJoinRequester ?? ((_, __) {}),
        // live-activity-entry-flutter-template — [activeEvent] reuses the SAME
        // injected [EventJoinRequester] seam as [_eventJoinRequester] / [joinEvent]
        // (design.md D3): NOT a second typedef, NOT a second call-into-core path.
        // `DefaultActiveEvent`'s own constructor applies the identical inert
        // `(_, __) {}` no-op default when [eventJoinRequester] is omitted.
        activeEvent = DefaultActiveEvent(eventJoinRequester: eventJoinRequester),
        _guestNameEditRequester = guestNameEditRequester ?? (() {}),
        _viewCartRequester = viewCartRequester ?? ((_) {}),
        _videoLoadRequester = videoLoadRequester ?? ((_) {}),
        _registerPendingRetry =
            registerPendingRetryProvider ?? LivebuySDK.registerPendingRetry,
        _dispatchAuthRequired = dispatchAuthRequiredProvider ??
            ((action, {videoId, retryToken}) => LivebuySDK.dispatchAuthRequired(
                  action,
                  videoId: videoId,
                  retryToken: retryToken,
                )),
        // flutter-player-toggle-mute-template — mute-intent forwarder. Default
        // no-op (headless-safe / unit tests); the `flutter-reference-ui`
        // container injects `(muted) => controller.setMuted(muted)`.
        _setMutedRequester = setMutedRequester ?? ((_) {}),
        // flutter-vod-playback-progress-template — VOD-2 control-exit
        // forwarders. Default no-op (headless-safe / unit tests); the
        // `flutter-reference-ui` container injects the real
        // `controller.togglePlayPause()` / `.seek(...)` / `.seekBy(...)`
        // closures (EXACT parity with the mute-forwarder wiring above).
        _togglePlayPauseRequester = togglePlayPauseRequester ?? (() {}),
        _seekRequester = seekRequester ?? ((_, {liveStatus, duration}) {}),
        _seekByRequester = seekByRequester ?? ((_, {liveStatus, duration}) {}),
        // product-sheet-stack-template — route-B add-to-cart delegate. Default
        // delegates to the core SDK endpoint; the host may override to route
        // through its own player ref. Tests inject a capturing / throwing fake.
        // MUST NOT build HTTP in the template (mirrors goodsTracking setAwait).
        // flutter-add-to-cart-channel-shop-id-template — 預設 requester 在 shopId 為空白時
        // 丟錯、不呼叫 core（parity Android／RN）；host 注入的 requester 不受影響。
        _addToCartRequester =
            addToCartRequester ?? makeDefaultAddToCartRequester(LivebuySDK.addToCart),
        // live-bid-flutter-template — 下標不需要 host 的 shopId，預設直接接 core。
        _bidRequester = bidRequester ?? defaultBidRequester,
        _bidConfirmRequester = bidConfirmRequester ?? defaultBidConfirmRequester,
        // Default delegates the toggle to the core SDK endpoint (fire-and-forget);
        // the host may override to route through its own player ref. Tests inject
        // a capturing fake.
        goodsTracking = DefaultGoodsTracking(
          setAwait: setAwaitGoods ?? ((gpn, enabled) {
            LivebuySDK.setAwaitGoods(gpn, enabled);
          }),
          setNotice: setNoticeGoods ?? ((gpn, enabled) {
            LivebuySDK.setNoticeGoods(gpn, enabled);
          }),
        ),
        winClaim = DefaultWinClaim(
          // win-claim-email-submit-flutter-template: the host wires
          // `claimContactSubmitter: controller.requestAwardClaim` so the email
          // collected by `LBWinSheet` reaches core. `claimSubmitter` is the
          // DEPRECATED EMAIL-LESS seam, still forwarded for source compatibility
          // (contact is necessarily lost on that path). Neither supplied → the
          // submit is an inert no-op (headless).
          // ignore: deprecated_member_use_from_same_package
          submitter: claimSubmitter,
          contactSubmitter: claimContactSubmitter,
        ) {
    _moderationConfig = moderationConfigOf(sdkConfig);
    moderation = DefaultModeration(
      service: moderationService,
      termsStore: moderationTermsStore,
      configProvider: moderationConfigProvider ?? () => _moderationConfig,
      videoIdProvider: () => _currentVideoId ?? '',
      shopIdProvider: () => _channelShopId,
      removeFromFeed: (authors, commentIds) => this.feed.removeChat(commentIds, authors),
      isOwnAuthor: isOwnAuthor,
      ownAuthorProbe: ownAuthorProbe,
      termsModeProvider: moderationTermsModeProvider,
    );
    // #3 — surface backend layout keys this template version doesn't recognise.
    DefaultLayoutKeys.logUnknown('player', sdkConfig.layout?.player);
  }

  /// 新播放器開啟（`LivebuyUI.install()` 經 `LivebuyPlayerController.onInstantiate` 呼叫）：重置
  /// moderation 的 session 狀態（拒絕旗標、已進入主播放、對話框），就地換片不會呼叫。
  void beginPlayerSession() => moderation.beginPlayerSession();

  /// SDK_CONFIG_REFRESHED（背景刷新 / `refreshConfig()` 成功）— 以 `params['current']` 更新 moderation
  /// config，使入口旗標（⋯ 鈕、長按）在商家設定改變後即時生效（iOS / Android 每次讀取當下 config，Flutter
  /// 以事件餵入）。`current` 缺 / 非 Map → 忽略。內容有變才通知 [moderation] 一次（diff-then-notify）。
  void handleSdkConfigRefreshed(Map<String, Object?> params) {
    final current = params['current'];
    if (current is! Map) return;
    final next = moderationConfigOf(SDKConfig.fromMap(current.cast<Object?, Object?>()));
    if (moderationConfigEquals(next, _moderationConfig)) return;
    _moderationConfig = next;
    // comment-moderation-own-comment-flutter-template：入口剛啟用時，補探測畫面上已有的留言作者。
    moderation.observeAuthors(feed.history.map((it) => it.author));
    moderation.notifyConfigChanged();
  }

  /// `VIDEO_COMMENT` — 原生在「自己送出留言成功」後 dispatch（此時原生已記下作者鍵）。對 feed 內尚非自己的
  /// 作者重查，使剛送出的留言（與同一作者鍵的舊留言）不再可長按（comment-moderation-own-comment-flutter-template）。
  void handleVideoComment() => moderation.refreshOwnAuthors();

  /// POLL_RECEIVED 的 `removed`（撤回的留言 id 清單）— 即時從 [feed] 移除對應聊天列。冪等：重複 / 已不在
  /// 畫面的 id 不動、不通知（[DefaultActivityFeed.removeChat] 只在真的移除時通知一次）。不 gate 在
  /// backlog 分流之外（與 [handlePinned] 同，每輪呼叫）。
  void handlePollRemoved(Object? removed) => feed.removeChat(removedIdsOf(removed), const {});

  /// §2 — core delivered a personalized win (`showWin` / `WIN_RECEIVED`). Adds
  /// the win-tier item to the merged feed AND the winner to the unclaimed set
  /// (two independent records — §2). Host-owned activity is excluded from the
  /// feed by [DefaultActivityFeed] but the unclaimed entry still tracks it.
  void handleWin(String text, LBWinner winner) {
    feed.onWin(text, winner);
    winClaim.onWin(winner);
  }

  /// `VIDEO_SWITCH` — reset the per-video-session family-2 overlay so the next video
  /// starts clean: clear (or, for `feed`, restore-if-cached — see below) the merged feed
  /// + the win-claim unclaimed entry / result (parity with iOS `handleVideoSwitch`). Also
  /// resets the per-session backlog-ingested flag so an unvisited video's first round
  /// re-shows its history backlog (chat-history-dedupe-template).
  ///
  /// [from] / [to] (activity-entry-video-switch-cache-and-hide-flutter) are the
  /// wire's `from_video_id` / `to_video_id` (forwarded by `TemplateAttachment`'s
  /// `LBEvent.videoSwitch` case) — optional named params so existing no-arg call
  /// sites (direct unit tests) keep working unchanged. Forwarded to
  /// `activeEvent.switchVideo(from:, to:)` (replacing the plain `activeEvent.clear()`)
  /// so the activity entry resolves IMMEDIATELY for the new video — a session-cached
  /// snapshot restores instantly, an unvisited video collapses to empty — instead of
  /// waiting for the next 5s poll.
  ///
  /// chat-history-video-switch-cache-flutter — `feed` now gets the SAME switch-cache
  /// treatment (parity iOS/Android `VideoFeedSnapshotCache`, design.md D1–D3): [from]'s
  /// current `{feed.history, _seenPushIds}` is saved as one atomic snapshot (skipped when
  /// history is empty — nothing to restore later) BEFORE any reset; [to] is then resolved
  /// against the same cache — a hit restores `feed` + `_seenPushIds` together and forces
  /// `_hasIngestedBacklog = true` (D2 — a stray backlog round for an already-known video
  /// must be dropped wholesale, not merged into the restored snapshot); a miss (never
  /// visited this process, or `to == null`) keeps TODAY's exact `feed.clear()` +
  /// `_hasIngestedBacklog = false` + `_seenPushIds.clear()` behavior so the normal
  /// backlog-fetch path populates it from the network. `winClaim` is unaffected (out of
  /// scope, unchanged); each clear/restore still fires its own coalesced notification.
  void handleVideoSwitch({String? from, String? to}) {
    if (from != null) {
      _feedSnapshotCache.save(from, feed.history, _seenPushIds);
    }
    winClaim.clear();
    // sdk-comment-moderation-flutter-template — 檢舉 / 封鎖流程的目標留言屬於上一支影片 → 回 idle
    // （封鎖作者集合是使用者層級，保留）。moderation 自己通知一次（與 feed 的 clear / restore 各自一次）。
    moderation.reset();
    // flutter-replay-chat-history-reveal-template — 回放聊天游標同步歸 0（feed 即將 clear 或
    // restore，否則下一場前綴會誤判前進/倒退）。parity iOS/Android 同一行為；core 也會在換片時
    // 送 `[]`，兩路皆安全。
    _replayChatAppendedCount = 0;
    activeEvent.switchVideo(from: from, to: to);
    final cached = to == null ? null : _feedSnapshotCache.snapshotFor(to);
    if (cached != null) {
      // 快取快照可能含之後才被封鎖的作者 → 還原前先濾掉（單次 restore，單次通知）。
      feed.restore(moderation.withoutModeratedItems(cached.history));
      moderation.observeAuthors(feed.history.map((it) => it.author));
      _seenPushIds
        ..clear()
        ..addAll(cached.seenPushIds);
      _hasIngestedBacklog = true;
    } else {
      feed.clear();
      _hasIngestedBacklog = false;
      // flutter-chat-push-id-dedupe-template — a new video session's push ids must not collide
      // with the previous session's already-seen set.
      _seenPushIds.clear();
    }
    // flutter-notice-tab-video-switch-reset-template — parity Android/RN `clear()`, which have
    // always cleared the notice tab on switch. `notice`/`sys_notice` only ever arrive via
    // POLL_RECEIVED (no channel-load-time source on Flutter), and POLL_RECEIVED never fires for
    // a finished-live replay (native PollManager only runs while liveStatus == 1) — without this,
    // switching to a replay left the PREVIOUS video's notice banner stuck permanently, with no
    // future event able to correct it.
    noticeTab.clear();
    // flutter-startscreen-reset-on-new-session-template — parity with the fresh-per-instance
    // `startScreen.phase` (`loading` default) iOS/Android/RN get "for free" when a new
    // template object is constructed per player open: this singleton's `_phase` otherwise
    // keeps whatever value the PREVIOUS video's session left it at (typically `done`) until
    // a genuine native state-change event round-trips back. Reset it here alongside the
    // other five view-models so `handleVideoSwitch()` remains the single place a caller can
    // rely on for "this is a fresh video session now" — diff-then-notify, no-op if already
    // loading.
    startScreen.resetForNewSession();
    // flutter-loadingcover-reset-on-new-session-template — same singleton-staleness family as
    // `startScreen` above: `loadingCoverNotifier` only updates once `onChannelChange` round-trips
    // back with the NEW video's channel data, so without this reset the loading surface keeps
    // painting the PREVIOUS video's cover photo as its backdrop until that arrives (real-device
    // report: closing a pink-haired streamer's video then opening a different, dark-haired one
    // showed the pink-haired cover under the loading mark for several frames). Resetting to ''
    // falls back to the existing solid `#0C0C10` brand backdrop (`StartScreenView
    // .loadingCoverURL`'s existing empty-cover branch) instead of a stale wrong photo.
    applyLoadingCover('');
    // flutter-product-sheet-stack-video-switch-reset-template — the five product-sheet-stack
    // view-models (product-sheet-stack-template, §447) were NEVER reset on video switch: opening
    // video A's product detail, picking a variant/qty, then switching to video B WITHOUT
    // dismissing the sheet left A's product id / spec selection / qty live — a data-correctness
    // risk (not just visual staleness), since [addToCart] would submit A's product/spec while the
    // UI context is already B. Parity with RN `DefaultTemplate.clear()`, which resets all five
    // (`productSheet.clear()` / `variantPicker.clear()` / `qtyStepper.clear()` /
    // `miniCart.clear()` / `cartCTA.clear()`); Android's `clear()` resets four of the five
    // (missing `variantPicker` — a known, out-of-scope Android gap, see proposal.md Platform
    // Scope). All five clears are diff-then-notify / no-op-safe when already empty.
    productSheet.clearDetail();
    variantPicker.clear();
    qtyStepper.clear();
    miniCart.dismissMiniCart();
    cartCTA.resetForSession();
    // live-bid-flutter-template — 換片清空得標視窗與下標結果（同一支影片重新餵 channel 不會走到這裡）。
    bidWon.clear();
    keywordBidResult.clear();
    _bidOutcome = null;
  }

  // chat-history-dedupe-template — cursor-based backlog 分流 (取代會誤殺後台刻意重送之真實通知的內容指紋
  // 去重)。core 每份 `LBPollResponse` 帶 `isBacklogReplay`，序列化於 POLL_RECEIVED `is_backlog`。

  /// Per-session flag — set once the first backlog round has been ingested into the feed; a later
  /// backlog REPLAY (cursor reset / re-enter) is then skipped. Reset on [handleVideoSwitch].
  bool _hasIngestedBacklog = false;

  /// Pure decision: should this poll round's feed buckets be ingested? `!isBacklogReplay` (a
  /// non-backlog round always ingests — real new messages incl. 後台 deliberate re-sends) OR
  /// `!alreadyIngestedBacklog` (the FIRST backlog round seeds the history). Unit-testable; parity
  /// iOS / Android / RN `shouldIngestPoll`.
  static bool shouldIngestPollDecision(
          bool isBacklogReplay, bool alreadyIngestedBacklog) =>
      !isBacklogReplay || !alreadyIngestedBacklog;

  /// Instance gate over [shouldIngestPollDecision] using the per-session [_hasIngestedBacklog]
  /// flag. Marks the flag once the FIRST backlog round is ingested so subsequent backlog replays
  /// skip. Returns whether `TemplateAttachment` should route this round's feed buckets.
  bool shouldIngestPoll(bool isBacklogReplay) {
    final ingest = shouldIngestPollDecision(isBacklogReplay, _hasIngestedBacklog);
    if (isBacklogReplay && ingest) _hasIngestedBacklog = true;
    return ingest;
  }

  // flutter-chat-push-id-dedupe-template — push id 身分去重，與上面的 cursor-based backlog 分流
  // 正交（後者是整批 round 層級的判定，本機制是單筆 id 層級的判定）。Port 自 iOS
  // `DefaultPlayerTemplate.shouldIngestPush(id:seen:)` / Android
  // `DefaultPlayerTemplate.shouldIngestPush(id, seen)`（chat-push-id-dedupe-template /
  // -android，2026-07-03）——native 端的 `POLL_RECEIVED` push item 帶穩定後端 `id`
  // （`pollPushItem`，omit-when-nil），因為後端在相鄰兩輪 `last`-cursor poll 之間會把同一筆最近的
  // push 重送一次；native 自己的 `chatView` 用這個 id 去重，但那個去重碰不到 headless host（RN /
  // Flutter），wire 特意帶上 `id` 供 host 自行去重。

  /// Per-session set of already-seen push ids. **範圍僅限 push 桶**——`user[]`/`rush[]` 無 id 欄位，
  /// `handleJoin`/`handlePurchase` 不受影響。Reset on [handleVideoSwitch].
  final Set<String> _seenPushIds = {};

  /// Pure: should this push item be ingested? `id == null`（缺省 / 舊後端）→ 一律 `true`，NOT 記錄
  /// （fallback，不去重）。非 null `id` 已存在於 [seen] → 回傳 `false`（重複，丟棄）；首次出現 →
  /// 記錄進 [seen] + 回傳 `true`。這是**身分**判定，NEVER 讀取或比較 `text`/`name` 等內容欄位——與
  /// [shouldIngestPollDecision] 及 `DefaultActivityFeed` 的「MUST NOT 比對訊息內容」正交、不衝突：
  /// 後者防的是「後台刻意重送的相同文字真實通知被內容去重誤殺」（resend 一律換新 id，不受本函式
  /// 影響）；本函式只擋「完全相同 id」的重複。`Set.add` 的回傳值（新增成功 → `true`）天然給出所需
  /// 的「是否已見過」語意，parity Swift `seen.insert(id).inserted` / Kotlin `seen.add(id)`。
  static bool shouldIngestPush(String? id, Set<String> seen) {
    if (id == null) return true;
    return seen.add(id);
  }

  /// §1 — core delivered a `showJoin` (poll `user[]`). Merges an 入場-tier item
  /// into the feed (excluded when the host owns activity). Parity with iOS/Android
  /// `handleJoin` / `handleShowJoin`.
  void handleJoin(String text) => feed.onJoin(text);

  /// §1 — core delivered a `showPurchase` (poll `rush[]`). Merges a 購買-tier item.
  void handlePurchase(String text) => feed.onPurchase(text);

  /// §1 — a chat message (poll `push[]`). Merges a chat row into the SAME feed
  /// model (data-layer merge only — NOT written back into the ChatView source).
  void handleChat(String userName, String text) => feed.onChat(userName, text);

  // fix-flutter-replay-chat-progressive-reveal-template — 回放聊天 bridge（parity iOS
  // `handleReplayChatRevealed(_:)` / Android `handleReplayChatRevealed(comments)`）。Flutter 沒有
  // 原生 typed callback 可持有（design D3），由 `flutter-reference-ui` 容器直接呼叫本方法（見
  // `fix-flutter-replay-chat-progressive-reveal-reference-ui`），NOT 經 `TemplateAttachment` /
  // 統一 `LBEvent` 監聽器（該路徑曾誤接 `LBEvent.chatHistoryLoaded`，已移除，見本檔案上方 MARK
  // 區塊說明）。

  /// 已 append 進 [feed] 的回放已揭露前綴長度（單調游標，parity iOS `replayChatAppendedCount` /
  /// Android 同名欄位）。core 的 `onReplayChatRevealed` 一律送「同一條依 time 升序串的前綴」，此值即
  /// 上次 reconcile 過的長度，用來判定「前進只 append 新尾段」或「倒退 / 清空 / 換片重建」。
  /// [handleVideoSwitch] 換片時歸 0。
  int _replayChatAppendedCount = 0;

  /// Pure reconcile decision（唯一決策點，parity iOS/Android 同名函式）：`incomingCount >=
  /// appendedCount`（前進 / 不變）→ 只 append 新尾段 `[appendedCount, incomingCount)`
  /// （`incomingCount == appendedCount` 為空尾段 = no-op）；`incomingCount < appendedCount`
  /// （seek 倒退 / 收到 `[]` 清空 / 換片）→ 先 clear 再重建全部 `[0, incomingCount)`。
  static ReplayChatReconcile replayChatReconcile(int incomingCount, int appendedCount) =>
      incomingCount >= appendedCount
          ? ReplayChatAppendDelta(from: appendedCount, to: incomingCount)
          : ReplayChatRebuild(to: incomingCount);

  /// 把回放歷史 [LBComment] 映射成 chat feed row 的角色 metadata（parity iOS `replayChatRow(for:)`
  /// / Android `replayChatRow(c)`）。**`kind` 優先**（`fix-flutter-comment-kind-wire-priority-
  /// core` 補上的欄位，承接原生 SDK 已解析完成的 `LBMessageKind.rawValue`）：非 null 時直接依其值
  /// 判型（`"host"` → 主播留言；`"host_reply"` / `"greeting"` / `"ai_reply"` → 主播回覆版型，
  /// 見下方 chat-greeting-ai-reply-flutter-template 段落；其餘值（含 `"comment"`）→ 觀眾留言），
  /// 與 iOS/Android 對齊。僅當 `kind` 為 `null`（橋接尚未攜帶，例如
  /// 搭配舊版原生 binary）才 fallback 到舊有的 `name`/`reply` 推導：`name` 非空 → 觀眾留言
  /// （`isHost = false`）；`name` 空 + `reply` 非空 → 主播回覆（`isHost = true`，
  /// `replyText = reply`）；`name` 空 + 無 `reply` → 主播留言（`isHost = true`，無
  /// `replyText`）。**訂正說明**：舊版純 `name`/`reply` 推導假設「主播訊息 `name` 恆為空字串」，
  /// 但真實後端資料主播列 `name` 其實是非空的真實暱稱，方向與推導相反，回放時所有主播留言都被誤判
  /// 為觀眾留言（詳見本 change 的 proposal.md）。Pure / testable。
  ///
  /// chat-composed-text-flutter-template — 回傳的 `replyText` 改用 [LBComment.composedReply]
  /// （原生 core 已代入 `{live_master}`；缺時 getter 退回 `reply`）。**判型**仍看原始 `name` /
  /// `reply`（判型規則不因顯示文字來源改變）。
  ///
  /// chat-greeting-ai-reply-flutter-template — 後端回放 `/sdk/video/comments` 也會送
  /// `kind == "ai_reply"`（AI 回覆）與 `kind == "greeting"`（歡迎訊息），回傳值因此多帶 `isAI`：
  /// `"ai_reply"` → `(true, composedReply 非空時, true)`；`"greeting"` → 同主播回覆
  /// `(true, composedReply 非空時, false)`。`"host_reply"` 改為空引用不帶 `replyText`（與直播
  /// [handlePush] 一致）。名字一律由 [_replayChatFeedItem] 讀 [LBComment.composedName]（AI 名稱 /
  /// 直播主名由原生 core 決定）。`kind == null` 的 fallback 推導不會產生 AI 回覆（`isAI == false`）。
  static (bool isHost, String? replyText, bool isAI) replayChatRow(LBComment comment) {
    final kind = comment.kind;
    if (kind != null) {
      if (kind == 'host') return (true, null, false);
      if (kind == 'host_reply' || kind == 'greeting' || kind == 'ai_reply') {
        final r = comment.composedReply;
        return (true, r.isNotEmpty ? r : null, kind == 'ai_reply');
      }
      return (false, null, false);
    }
    if (comment.name.isNotEmpty) return (false, null, false);
    if (comment.reply.isNotEmpty) return (true, comment.composedReply, false);
    return (true, null, false);
  }

  /// Build the merged-feed chat row for one replay-history [LBComment] (helper for
  /// [handleReplayChatRevealed]). chat-composed-text-flutter-template — name / text 改用
  /// [LBComment.composedName] / [LBComment.composedText]（缺時退回 `name` / `text`），於 row
  /// 建立當下定格。
  ///
  /// sdk-comment-moderation-flutter-template — `kind == 'comment'` 的留言另帶 `commentId` / `author`
  /// （[moderationIdentity]；其他 kind 一律不帶），供長按檢舉 / 封鎖。
  static LBFeedItem _replayChatFeedItem(LBComment comment) {
    final (isHost, replyText, isAI) = replayChatRow(comment);
    final ident = moderationIdentity(comment.kind, comment.id, comment.author);
    return LBFeedItem.chat(comment.composedName, comment.composedText,
        isHost: isHost,
        isAI: isAI,
        replyText: replyText,
        commentId: ident.commentId,
        author: ident.author);
  }

  /// 回放留言 → feed 列；本 session 已封鎖的作者不再被回放重建帶回來（濾掉的不產生列）。
  List<LBFeedItem> _replayChatFeedItems(Iterable<LBComment> comments) => [
        for (final c in comments)
          if (!moderation.isAuthorBlocked(c.author) && !moderation.isCommentReported(c.id))
            _replayChatFeedItem(c),
      ];

  /// 回放聊天 bridge：把 core `onReplayChatRevealed` 送來的「回放當前已揭露前綴」reconcile 進
  /// [feed]，使 reference-ui 的聊天 feed（只讀 [feed]，不讀 core 內部聊天緩衝）在回放也隨播放進度
  /// 顯示歷史留言（與直播走相同的 [feed] → `notifyListeners` 管線）。前進只 append 新尾段（不
  /// 閃爍）、倒退 / `[]` / 換片重建。一筆 reveal = 一次 coalesced 通知——[feed] 沒有可用的批次
  /// append 原語（`default_activity_feed.dart` 不在本 change 檔案範圍內），改用既有公開
  /// [DefaultActivityFeed.restore]（唯一能一次 replace-and-notify-once 的既有 API，見
  /// design.md D3）：append-delta 分支傳「既有 [feed.history] + 新尾段」、rebuild 分支傳全新重建的
  /// `[0, to)` 列表——`restore` 本身「整批替換 + 單次通知」的既有契約不被改動。直播絕不觸發此路徑
  /// （core 非回放期不 fire `onReplayChatRevealed`）。呼叫方是 `flutter-reference-ui` 容器（見
  /// `fix-flutter-replay-chat-progressive-reveal-reference-ui`），不是 `TemplateAttachment` ——
  /// 統一 `LBEvent` 監聽器的 `CHAT_HISTORY_LOADED`（一次性、全量、與播放進度無關）已確認**不是**
  /// 這個 reconcile 該用的資料來源，`TemplateAttachment` 對它已無任何 case。
  void handleReplayChatRevealed(List<LBComment> comments) {
    final decision = replayChatReconcile(comments.length, _replayChatAppendedCount);
    // `ReplayChatAppendDelta` with `to == from` is a genuine empty-tail no-op (identical
    // prefix re-feed) — MUST NOT rebuild/flash the existing rows and MUST NOT notify (parity
    // RN `changed = decision.to > decision.from` / iOS's zero-iteration append loop never
    // calling `appendChat`). `ReplayChatRebuild` always changes (even `to == 0` clears a
    // non-empty feed) so it always calls through.
    final changed = switch (decision) {
      ReplayChatAppendDelta(:final from, :final to) => to > from,
      ReplayChatRebuild() => true,
      _ => false,
    };
    if (changed) {
      final rows = switch (decision) {
        ReplayChatAppendDelta(:final from, :final to) => [
            ...feed.history,
            ..._replayChatFeedItems(comments.sublist(from, to)),
          ],
        ReplayChatRebuild(:final to) => _replayChatFeedItems(comments.sublist(0, to)),
        _ => const <LBFeedItem>[],
      };
      feed.restore(rows);
      moderation.observeAuthors(rows.map((it) => it.author));
    }
    // Cursor tracks "revealed-through" regardless of whether the feed changed — it reflects
    // what the core has told us, not whether the UI was notified (distinct concerns).
    _replayChatAppendedCount = comments.length;
  }

  /// §1 — a poll `push[]` row → merged feed. A core event-BEGIN push
  /// (`eid > 0 && (ek 非空 || at == 'begin')`) is surfaced as an INDEPENDENT
  /// event-join item (host draws `LBEventJoinLine`); everything else — including
  /// event-END and ordinary pushes — stays a plain chat row.
  void handlePush({
    required String userName,
    required String text,
    int? eid,
    String? ek,
    String? at,
    String? color,
    String? ct,
    String? p,
    // chat-message-taxonomy ⑤ — 已格式化開賣價（onsale 商品開賣卡現價，權威輸出欄，非上游 `p`）。
    String? price,
    // chat-message-kind ⑤ — 判型 wire 字串（narrate/comment/host/host_reply/ai_reply/greeting/onsale/event；
    // 未知直通 raw）。新核心一律送；舊核心缺 kind 時退回既有 color 反推（backward-compat）。
    String? kind,
    // 主播 / AI 回覆 / 歡迎訊息的被回覆引用內容（backend `LBPushMsg.reply`），獨立字串。
    String? reply,
    // flutter-chat-push-id-dedupe-template — POLL_RECEIVED push item 的穩定後端 id（omit-when-nil
    // 的既有 wire 欄位，`TemplateAttachment._routePollBuckets` 轉呼叫時餵入）。用於身分去重，見
    // [shouldIngestPush]。
    String? id,
    // sdk-comment-moderation-flutter-template — 作者鍵（`kind == 'comment'` 才寫進 feed，供檢舉 / 封鎖清畫面）。
    String? author,
  }) {
    if (!shouldIngestPush(id, _seenPushIds)) return;
    // event-join-cta-isset-ek（push.ek 版）：`kind == 'event'` 活動公告（**含 event-end**）最先判定 →
    // 獨立 event-join 項；舊核心無 kind 時退回 ek/at 偵測（向後相容）。CTA keyword 來源 = messages `push.ek`
    // （後台「ek isset 才顯示 CTA」契約，與 push 同筆同步到達，MUST NOT 改用 goods event[]）。begin/end 由
    // `ek` isset 與否自然分流：isset → 非空 keyword → CTA；unset → '' → 純公告（reference-ui 依非空 gate CTA）。
    final isEvent = (eid != null && eid > 0) &&
        (kind == 'event' || (ek != null && ek.isNotEmpty) || at == 'begin');
    if (isEvent) {
      // event-join-streamer-name-template-flutter — `userName` (= push.name,
      // this message's own streamer name) was already in hand but never
      // forwarded; the row now carries it so downstream is NOT forced to fall
      // back to the channel-level shared `hostName` (shop name).
      feed.onEventJoin(eid: eid, keyword: ek ?? '', text: text, userName: userName);
      return;
    }
    if (kind != null && kind.isNotEmpty) {
      // chat-message-kind ⑤ — 依 `kind` 判型路由（停止 color 反推）。parity iOS / RN `handlePush`。
      switch (kind) {
        case 'narrate':
          // 觀眾選購（`#66F796`, ty=ds）= 社會認同廣播，**性質同 join / purchase、非主播、非介紹中**。
          // （舊版誤把 `#66F796` 當「介紹中」走 onIntro，本批次語意校正為 browse tier。）
          feed.onNarrate(text);
          break;
        case 'onsale':
          // onsale 商品開賣改用主播訊息氣泡（isHost）。text 直顯後端組裝完整文案；name（= `userName`，
          // 即 push.name 主播名）；空 text 不 append（不出空氣泡）。取代既有 productSale 商品開賣卡路由。
          // reference-ui 既有 `.chat`(isHost:true) 渲染為主播氣泡，無需渲染層改動。Parity iOS / Android / RN。
          // dead-onsale-productsale-feed-flutter-template — `onProductSale` producer 與
          // `openProductSaleByName` / `matchSaleProduct` exit 已移除；`LBFeedKind.productSale` enum +
          // `LBFeedItem.productSale` factory + `price` 欄暫留（跨層共用，reference-ui 仍有 no-op case，
          // 完整移除需跨層 change）。
          if (text.isNotEmpty) feed.onChat(userName, text, isHost: true);
          break;
        case 'comment':
          // 一般用戶 / 訪客留言 → chat row 帶暱稱，isHost=false，不去重。
          // sdk-comment-moderation-flutter-template：帶 commentId / author 供長按檢舉 / 封鎖；已封鎖作者直接略過
          // （不 append、不通知）。
          if (moderation.isAuthorBlocked(author) || moderation.isCommentReported(id)) return;
          final ident = moderationIdentity('comment', id, author);
          feed.onChat(userName, text, commentId: ident.commentId, author: ident.author);
          moderation.observeAuthor(ident.author);
          break;
        case 'host':
        case 'host_reply':
        case 'ai_reply':
        case 'greeting':
        case 'event':
          // 主播訊息 / 活動結束：帶 event / promo metadata（`eid>0` / `ct` / `p`）→ DE-DUPED 系統
          // 通知；其餘主播留言 → chat row 帶暱稱 + 角色 metadata。維持既有去重語意。
          // chat-greeting-ai-reply-flutter-template — `greeting`（歡迎訊息）同主播回覆版型：
          // isHost=true、引用（非空）→ replyText、isAI=false；名字 = composed_name（直播主名，原生組好）。
          if (isSystemNoticePush(eid: eid, color: color, ct: ct, p: p)) {
            feed.onSystemNotice(text);
          } else {
            final isAI = kind == 'ai_reply';
            final isReply = kind == 'host_reply' || kind == 'ai_reply' || kind == 'greeting';
            final r = (isReply && reply != null && reply.isNotEmpty) ? reply : null;
            feed.onChat(userName, text, isHost: true, isAI: isAI, replyText: r);
          }
          break;
        default:
          // .join / .purchase / .win 不會落 push 桶；未知 kind → 保守當 chat。
          feed.onChat(userName, text);
      }
      return;
    }
    // backward-compat（舊核心未送 kind）：保留既有 color 反推路徑。
    if (color == DefaultActivityFeed.productPushColor) {
      // 商品推播 (`#66F796`, e.g.「商品開賣 / 開始介紹」) → the dedicated `intro` activity row.
      // The `push[]` bucket has no stable id, so a backend re-send on an adjacent poll would
      // duplicate it — `onIntro` routes through the same DE-DUPED activity path so it shows once.
      feed.onIntro(text);
    } else if (isSystemNoticePush(eid: eid, color: color, ct: ct, p: p)) {
      // Remaining system notice (event-end `eid>0` / promo `ct` / `p`) — DE-DUPED chat row so a
      // re-send shows once. Free user chat (below) stays un-deduped.
      feed.onSystemNotice(text);
    } else {
      feed.onChat(userName, text);
    }
  }

  /// Whether a (non-event-begin, non-product-push) `push[]` row is a SYSTEM / 事件 / 促銷 notice
  /// rather than free user chat — used to route it through the DE-DUPED
  /// [DefaultActivityFeed.onSystemNotice] path. Flagged by event metadata (`eid > 0`, e.g.
  /// event-end / event-tied), OR promo metadata (`ct` / `p`). NOTE: the product-push color
  /// ([DefaultActivityFeed.productPushColor], spec §PollManager fan-out) is handled BEFORE this
  /// check in [handlePush] (→ the `intro` activity row), so it is NOT part of this predicate.
  /// Ordinary user chat carries none of these → stays un-deduped. Static for testability.
  static bool isSystemNoticePush({int? eid, String? color, String? ct, String? p}) {
    return (eid != null && eid > 0) ||
        (ct != null && ct.isNotEmpty) ||
        (p != null && p.isNotEmpty);
  }

  /// Host-triggered「加入活動」intent for an event-join feed item. Calls the
  /// injected event-join requester (which calls the player's `requestEventJoin`
  /// → core emits `eventJoinIntent`; if the host intercepts it, the host fulfils
  /// the join) and OPTIMISTICALLY marks the item joined (core has no "join
  /// succeeded" callback). MUST NOT auto-`sendChat`.
  void joinEvent(int eid, String keyword) {
    _eventJoinRequester(eid, keyword);
    feed.markJoined(eid);
  }

  /// auth-gate-template-state — an un-intercepted `AUTH_REQUIRED` arrived. Sets
  /// the single latest auth-gate state (excluded when the host owns the gate).
  /// Reads snake_case wire (`trigger_action` / `product_id` / `video_id`).
  void handleAuthRequired(Map<String, Object?> params) =>
      authGate.recordRequired(params);

  /// auth-gate-template-state — an `AUTH_STATE_CHANGED` notification arrived.
  /// Updates the identity-label AND, on `logged_in`, clears the auth-gate prompt
  /// (two independent view-models → each fires its own single notification).
  /// Reads snake_case wire (`state` / `display_name`); `resumed_action` ignored.
  ///
  /// template-clear-viewer-state-on-identity-change: when [identityTransition] says the
  /// viewer changed, the previous viewer's [winClaim] state (unclaimed wins, result incl.
  /// award code, last submitted id, in-flight flag) and [bidWon] items are dropped, each
  /// view-model firing its own single notification (same convention as above).
  void handleAuthStateChanged(Map<String, Object?> params) {
    final st = params['state'] as String?;
    identityLabel.update(st, params['display_name'] as String?);
    if (st == 'logged_in') authGate.clearOnLogin();
    // comment-moderation-own-comment-flutter-template — 登出 / clearUser()：原生已清空自己的作者鍵，探測快取一併
    // 清空。刻意不綁 identityTransition.clearsViewerState（原生換使用者登入並不清作者鍵）。
    if (st == 'logged_out') moderation.clearOwnAuthors();
    final transition = identityTransition(
        _viewerIdentity, st ?? '', params['external_user_id'] as String?);
    _viewerIdentity = transition.next;
    if (transition.clearsViewerState) {
      winClaim.resetForIdentityChange();
      bidWon.clear();
    }
  }

  /// Last identity seen through `AUTH_STATE_CHANGED` (`loggedIn: false` = guest / not
  /// yet seen); see [identityTransition].
  ({bool loggedIn, String? externalUserId}) _viewerIdentity =
      (loggedIn: false, externalUserId: null);

  /// Pure (parity iOS / Android / RN `identityTransition`): does this
  /// `AUTH_STATE_CHANGED` mean a different viewer?
  ///  - `logged_out` → yes (forget the identity).
  ///  - `logged_in` after guest / nothing seen → no (guest → login keeps the guest's
  ///    wins: a product award blocked by `requireLoginForAddToCart` is claimed right
  ///    after login).
  ///  - `logged_in` after `logged_in` → no only when both `external_user_id`s are
  ///    non-empty and equal; a missing id cannot prove "same viewer", so it clears.
  ///  - `guest` (nickname set) / unknown states → no, identity unchanged.
  @visibleForTesting
  static ({
    bool clearsViewerState,
    ({bool loggedIn, String? externalUserId}) next
  }) identityTransition(
    ({bool loggedIn, String? externalUserId}) previous,
    String state,
    String? externalUserId,
  ) {
    if (state == 'logged_out') {
      return (
        clearsViewerState: true,
        next: (loggedIn: false, externalUserId: null)
      );
    }
    if (state != 'logged_in') {
      return (clearsViewerState: false, next: previous);
    }
    final id =
        (externalUserId != null && externalUserId.isNotEmpty) ? externalUserId : null;
    final sameViewer = id != null && id == previous.externalUserId;
    return (
      clearsViewerState: previous.loggedIn && !sameViewer,
      next: (loggedIn: true, externalUserId: id)
    );
  }

  /// Host-triggered「請求改名」intent (guest態). Forwards to the injected
  /// requester (which calls the core exit emitting `GUEST_NAME_EDIT_REQUEST` —
  /// passthrough, non-navigation, no auto-PiP). Inert no-op when no requester was
  /// injected. The template draws NO rename UI and changes NO event semantics.
  void requestGuestNameEdit() => _guestNameEditRequester();

  /// Host-dismiss clear for the auth-gate prompt (symmetric with
  /// [DefaultErrorState.clear]).
  void clearAuthGate() => authGate.clear();

  // swipe-navigate-flutter-template — prev/next adjacent-video navigation.

  /// Host-fed prev/next adjacent-video nav targets (the host resolves
  /// `channel.prev.first?.id` / `channel.next.first?.id` from its own channel —
  /// the Flutter core does NOT bridge `LBChannel` to Dart; host-fed like
  /// `handleHeaderChrome` / `handleEndScreen`). Diff-then-notify inside the
  /// view-model (one real change → one notify on [navigation]).
  void handleNavTargets({String? prevVideoId, String? nextVideoId}) =>
      navigation.setNavTargets(
        prevVideoId: prevVideoId,
        nextVideoId: nextVideoId,
      );

  /// Switch to the previous adjacent video (reference-ui上滑手勢 / host). Calls the
  /// injected [VideoLoadRequester] with [DefaultPlayerNavigation.prevVideoId];
  /// no-op when `prevVideoId == null` (no previous video) or the requester is
  /// unwired (default no-op).
  void navigateToPrev() {
    final id = navigation.prevVideoId;
    if (id != null) _videoLoadRequester(id);
  }

  /// Switch to the next adjacent video (reference-ui下滑手勢 / host). Calls the
  /// injected [VideoLoadRequester] with [DefaultPlayerNavigation.nextVideoId];
  /// no-op when `nextVideoId == null` (no next video) or the requester is unwired.
  void navigateToNext() {
    final id = navigation.nextVideoId;
    if (id != null) _videoLoadRequester(id);
  }

  // await-toggle-and-notice-tab-template-state — goods-tracking + notice-tab.

  /// Seed a product's initial 到貨追蹤 / 補貨通知 flags. Host-fed because Flutter's
  /// `LBProduct` does not carry `isAwait` / `isAwaitNotice` (host reads them from
  /// its own data, like moment-state). Non-clobbering (a known key wins).
  void seedGoodsTracking(String goodsGpn,
          {required int isAwait, required int isAwaitNotice}) =>
      goodsTracking.seed(goodsGpn, isAwait: isAwait, isAwaitNotice: isAwaitNotice);

  /// Host toggle 到貨追蹤 (type=1): optimistic flip of ONLY the await flag, then
  /// delegate to `setAwaitGoods`.
  void toggleAwait(String goodsGpn) => goodsTracking.toggleAwait(goodsGpn);

  /// Host toggle 補貨通知 (type=2): optimistic flip of ONLY the notice flag.
  void toggleNotice(String goodsGpn) => goodsTracking.toggleNotice(goodsGpn);

  /// `AWAIT_GOODS_CHANGED` (notify) → correct the await flag (authoritative).
  /// Reads snake_case wire (`goods_gpn` / `enabled`).
  void handleAwaitGoodsChanged(Map<String, Object?> params) {
    final gpn = params['goods_gpn'] as String?;
    if (gpn == null) return;
    goodsTracking.applyAwaitBroadcast(gpn, params['enabled'] == true);
  }

  /// `NOTICE_GOODS_CHANGED` (notify) → correct the notice flag.
  void handleNoticeGoodsChanged(Map<String, Object?> params) {
    final gpn = params['goods_gpn'] as String?;
    if (gpn == null) return;
    goodsTracking.applyNoticeBroadcast(gpn, params['enabled'] == true);
  }

  /// Host-fed VideoInfoPanel notice texts (from its channel). idempotent.
  void handleChannelNotices(
          {required String systemNotice, required String notice}) =>
      noticeTab.injectNotices(systemNotice, notice);

  /// Host opens the notice tab (no-op when not openable).
  void openNoticeTab() => noticeTab.openNoticeTab();

  /// Host closes the notice tab.
  void closeNoticeTab() => noticeTab.closeNoticeTab();

  /// Map a typed core [LBError] into the host-bindable error-state (kind +
  /// failed phase). The host wires its `LivebuyPlayer.onError` here (Flutter's
  /// unified bridge listener does not carry the cross-platform error type — see
  /// `DefaultErrorState` doc). core stays headless; the template only maps.
  void handleError(LBError error) => errorState.recordError(error);

  /// §4 — map a core `awardClaimResult` into the result-state model and, on a
  /// claimed result, decrement the unclaimed entry for [winnerId].
  void handleAwardClaimResult({
    required LBAwardClaimStatus status,
    required String awardType,
    int? eventId,
    String? awardCode,
    String? winnerId,
  }) {
    winClaim.onAwardClaimResult(
      status: status,
      awardType: awardType,
      eventId: eventId,
      awardCode: awardCode,
      winnerId: winnerId,
    );
  }

  late final EffectiveConfig _effectiveConfig =
      EffectiveConfig(sdkConfig, hostOptions);

  /// VIDEO_STATE_CHANGE — SDK is headless; host provides overlay UI. Drives:
  /// (1) error-state clearing — when the player LEAVES `error` (host re-loaded)
  /// the error-state clears so the host dismisses `LBPErrorScreen`; (2) the
  /// StartScreen phase mapping (D2) — auto-wired so the host's splash dismisses
  /// with zero extra bridge code. `splash` requires [_hasStart] (set via
  /// [handleStartUrl]); without it the phase goes loading → done (never splash).
  void handlePlayerStateChange(String state) {
    assert(() {
      debugPrint('[DefaultTemplate] playerState: $state');
      return true;
    }());
    // upcoming-intro-template — cache the canonical state so handleUpcoming (the host
    // calls it on channel load, right after this state callback) can derive `upcoming`.
    _lastState = state;
    // comment-moderation-entry-trigger-flutter-template：進入主播放（`playing`）即判定提前條款。
    moderation.handlePlayerState(state);
    errorState.handleStateChange(state);
    startScreen.handleStateChange(state, hasStart: _hasStart);
    _syncProductOverlayIntroGate();
    // end-screen-no-countdown — the end screen is visible ⟺ the player is in the
    // `endScreenShown` sub-state (the native core enters it on live end REGARDLESS of
    // next/hot, #3). Flutter does NOT bridge momentState, so endScreenVisible is derived
    // from the bridged player-state string (equivalent to iOS deriving it from
    // momentState.endScreenShown). ORTHOGONAL to the auto-next countdown.
    endScreen.setVisible(state == 'endScreenShown');
  }

  /// suppress-product-overlay-during-intro-flutter-template — the intro MP4
  /// preroll shares the SAME canonical-state inputs (`_lastState` + `_hasStart`)
  /// as `startScreen.phase == splash` (D2); products/activeProduct MUST NOT
  /// surface over the intro (使用者回報「開場影片不要出現商品卡」). Flutter does NOT
  /// bridge `LBPlayerMomentState.startScreenActive` (no momentState bridge — see
  /// [handlePlayerStateChange]'s `endScreenVisible` note for the same pattern),
  /// so `startScreen.phase` — already derived from the same inputs — is reused as
  /// the equivalent signal instead of duplicating the condition. Re-applied
  /// wherever `_lastState` / `_hasStart` change so the gate never lags the
  /// StartScreen splash it mirrors.
  void _syncProductOverlayIntroGate() {
    productOverlay.setIntroPlaying(startScreen.phase == LBPStartPhase.splash);
  }

  /// Host supplies `channel.start` (the opening MP4 URL) so the StartScreen
  /// phase can honour 「splash only when start non-empty」 (D2). Call before /
  /// alongside the state route; empty / null → no-splash path. Re-applies the
  /// last state through the phase mapping so a late-arriving start URL still
  /// surfaces splash. expose-player-moment-state-template; host-wired (D8).
  void handleStartUrl(String? startUrl) {
    _hasStart = startUrl != null && startUrl.trim().isNotEmpty;
  }

  /// upcoming-intro-template — host feeds the upcoming-relevant channel fields
  /// (from the core bridge's `LBPlayerChannelInfo` via `onChannelChange`) so the
  /// template can derive the [upcoming] view-model. Call on channel load, alongside
  /// the state route. Derives (parity iOS / Android):
  ///   • `active`       = the cached `lastState == "awaitingLive"`;
  ///   • `introPlaying` = `lastState == "startScreenPlaying" && hasStart &&
  ///     isUpcomingChannel`, where `hasStart = start 非空`,
  ///     `isUpcomingChannel(liveStatus, type) = liveStatus == 0 && type == 2`（後端 scheduled-live
  ///     訊號，rb-flutter-upcoming-intro-type / 問題 7；取代未來 publishAt heuristic、去 DateTime.now()
  ///     → 預計開播時間過了仍維持 introPlaying）;
  ///   • `scheduledStartAt` = `publishAt` (verbatim — the template MUST NOT parse);
  ///   • `cover` = `cover` (verbatim — the reference-ui paints it).
  /// `hasStart` is sourced from `channel.start` (parity 4788fae — NOT
  /// `momentState.startUrl`): it refreshes [_hasStart] AND re-applies the StartScreen
  /// splash phase so a late-arriving start URL surfaces splash. Diff-then-notify
  /// inside the view-models (one real change → one notify each). Inert before any
  /// state callback (`lastState == "loading"` → active / introPlaying false).
  /// [type] is the backend channel `type` (host-fed); default `-1` keeps existing callers
  /// non-upcoming (back-compat) until they forward the channel `type`.
  void handleUpcoming({
    required String publishAt,
    required String cover,
    required String start,
    required int liveStatus,
    int type = -1,
  }) {
    _hasStart = start.trim().isNotEmpty;
    // Re-apply the StartScreen splash with the fresh channel.start (parity 4788fae).
    startScreen.handleStateChange(_lastState, hasStart: _hasStart);
    _syncProductOverlayIntroGate();
    final upcomingChannel = isUpcomingChannel(liveStatus, type);
    upcoming.apply(
      active: _lastState == 'awaitingLive',
      introPlaying:
          _lastState == 'startScreenPlaying' && _hasStart && upcomingChannel,
      scheduledStartAt: publishAt,
      cover: cover,
    );
  }

  /// Reset the upcoming view-model (+ its derivation inputs) for a new video /
  /// teardown (parity with [resetCartForSession] — the Flutter template has no
  /// aggregate `clear()`; per-view-model session resets are the convention). The
  /// host calls this on `unload` / hot-switch so a stale 直播預告 chrome does not
  /// linger on the next video.
  void resetUpcomingForSession() {
    _lastState = 'loading';
    _hasStart = false;
    // Note: this method does NOT recompute `startScreen.phase` (pre-existing —
    // unlike handlePlayerStateChange / handleUpcoming, it never calls
    // `startScreen.handleStateChange`), so this reads the phase as it stood
    // BEFORE the reset above; kept for defensive consistency with the other two
    // `_lastState`/`_hasStart`-mutating call sites (see design.md D2).
    _syncProductOverlayIntroGate();
    upcoming.apply(
      active: false,
      introPlaying: false,
      scheduledStartAt: '',
      cover: '',
    );
  }

  /// EndScreen `next` / `hot` (host feeds its end-screen data on `endScreenShown`).
  /// expose-player-moment-state-template (D3); host-wired (D8).
  void handleEndScreen(List<LBEndNavItem> next, List<LBEndHotItem> hot) =>
      endScreen.setEnd(next, hot);

  /// Mirror one core auto-next countdown tick (`remain` + `active`). total is
  /// derived at the inactive→active edge inside the view-model (D3).
  void handleAutoNextTick(int remain, bool active) =>
      endScreen.tick(remain, active);

  /// User cancelled the auto-next (`Player.cancelAutoNext()` / empty `next`).
  void handleAutoNextCancel() => endScreen.cancel();

  /// ProductOverlay snapshot — host feeds the core `/sdk/video/goods` refresh
  /// (the template does NOT re-poll — D4). The host passes the single
  /// `narrate_status==2` product as [active] (Flutter `LBProduct` has no
  /// narrate_status field). Diff-then-notify inside the view-model. The
  /// OperationPanel bag-count is DERIVED from the SAME snapshot (no second
  /// products copy — player-chrome-template D2), so it stays in sync here.
  void handleProducts(List<LBProduct> products, {LBProduct? active}) {
    productOverlay.handleSnapshot(products, active: active);
    operationRail.handleBagCount(products.length);
    // minicart-peek-add-only (tmpl-ios-remove-minicart-peek-fallback): the mini-cart
    // peek is populated ONLY by a successful route-B add (see addToCart), NOT by the
    // in-narration `active` product. The 講解中商品 is already shown by the pinned card
    // (LIVE) / now-introducing card (VOD); seeding the peek with it duplicated that
    // surface (same MiniCart component) and leaked the VOD-only peek into LIVE. The
    // prior `active` fallback setPeek is removed.
  }

  /// PlayerHeader subscribe state (host echoes after subscribe success / from
  /// `channel.shop.is_subscribe`).
  void handleHeaderSubscribed(bool isSubscribed) =>
      header.setSubscribed(isSubscribed);

  /// PlayerHeader viewer count (host echoes `pv_num`).
  void handleViewerCount(int viewerCount) => header.setViewerCount(viewerCount);

  /// PlayerHeader mute flag — host echoes alongside `controller.setMuted` (the
  /// Flutter player exposes only the mute INTENT, no mute-state callback; D5).
  /// player-chrome-template (D2): the OperationPanel side-rail mirrors the SAME
  /// muted truth (single source — both PlayerHeader and side-rail echo here).
  void handleMuted(bool muted) {
    header.setMuted(muted);
    operationRail.setMuted(muted);
  }

  /// Host/reference-ui-callable mute that closes the Flutter mute-wiring gap
  /// (flutter-player-toggle-mute-template, parity iOS `setMuted` / Android
  /// `setMuted`): it forwards the intent to the core player via the injected
  /// [MutedSetter] (`LivebuyPlayerController.setMuted` → the active engine —
  /// IVS / AVPlayer, the audio path that actually un/mutes the stream) AND
  /// mirrors the presentation `muted` flag ([handleMuted]) from the SAME call, so
  /// the header / side-rail never diverge from the engine. The presentation-only
  /// [handleMuted] seam above stays the auto-muted / host-echo entry; this is the
  /// exit the tap-to-unmute gesture / host drive so the player actually produces
  /// sound. The Flutter template holds NO native player ref, so the forward is
  /// the injected [MutedSetter] (EXACT parity with Android's injected requester),
  /// wired by the `flutter-reference-ui` container at attach.
  void setMuted(bool muted) {
    _setMutedRequester(muted); // core: routes to the active engine (IVS / AVPlayer)
    handleMuted(muted); // presentation: PlayerHeader + side-rail mirror
  }

  /// Toggle mute relative to the current presentation truth ([header] `.muted`).
  /// Convenience for the tap-to-unmute gesture / a mute button — flips and
  /// forwards in one call (parity iOS / Android `toggleMute`,
  /// `setMuted(!currentMuted)`).
  void toggleMute() {
    setMuted(!header.muted);
  }

  /// VOD-2 control exit (flutter-vod-playback-progress-template, parity iOS
  /// `player.togglePlayPause()`): forwards the play/pause-toggle intent to the
  /// core via the injected [TogglePlayPauseRequester]
  /// (`LivebuyPlayerController.togglePlayPause()`). Pure forward — template
  /// MUST NOT redo any gating (there is none for this command). Unwired
  /// (default) requester is an inert no-op (headless-safe).
  void togglePlayPause() => _togglePlayPauseRequester();

  /// VOD-2 control exit (flutter-vod-playback-progress-template, parity iOS
  /// `player.seek(seconds:)`): forwards an ABSOLUTE seek to the core via the
  /// injected [VodSeekRequester] (`LivebuyPlayerController.seek(...)`).
  /// `liveStatus` / `duration` are passed through VERBATIM — the template does
  /// NOT derive them from its own [header].isLive / [playbackProgress].duration;
  /// the caller supplies them to opt into the core's `vodScrubAllowed` gate
  /// (gating itself lives entirely in core — template MUST NOT redo it).
  /// Unwired (default) requester is an inert no-op (headless-safe).
  void seek(double seconds, {int? liveStatus, double? duration}) =>
      _seekRequester(seconds, liveStatus: liveStatus, duration: duration);

  /// VOD-2 control exit (flutter-vod-playback-progress-template, parity iOS
  /// `player.seekBy(_:)`): forwards a RELATIVE seek to the core via the
  /// injected [VodSeekRequester] (`LivebuyPlayerController.seekBy(...)`) — a
  /// SEPARATE injected closure from [seek] (independent wiring, same param
  /// pass-through contract). Unwired (default) requester is an inert no-op
  /// (headless-safe).
  void seekBy(double seconds, {int? liveStatus, double? duration}) =>
      _seekByRequester(seconds, liveStatus: liveStatus, duration: duration);

  /// SubtitleTrack availability + toggle state (host knows `is_subtitle` from
  /// `/sdk/video` and its own toggle via `SubtitleTrack.setEnabled`).
  void handleSubtitle({required bool available, required bool enabled}) =>
      subtitle.setAvailability(available: available, enabled: enabled);

  /// SubtitleTrack channel-static half (flutter-subtitle-template-wiring) — the host
  /// (whatever constructs `LivebuyPlayerCore(...)`, i.e. reference-ui's drop-in container)
  /// wires `onSubtitleChange: (info) => template.handleSubtitleChannelInfo(available:
  /// info.available, url: info.url)`. Updates `subtitle.available` / `subtitle.url` while
  /// PRESERVING `subtitle.enabled` (an independent source — the runtime CC toggle, see
  /// [handleSubtitleToggle]). Also mirrors `available` into the side-rail's subtitle item
  /// (parity iOS `handleMomentState`'s single `s.subtitleAvailable` feeding both `subtitle
  /// .handle(...)` and `operationRail.handleEnablement(...)` from the SAME snapshot) — this
  /// is the fix for the CC pill never appearing (`operationRail`'s only OTHER feed path,
  /// `handleRailEnablement`, is not wired in production reference-ui today).
  void handleSubtitleChannelInfo({required bool available, required String url}) {
    subtitle.setAvailability(available: available, enabled: subtitle.enabled, url: url);
    operationRail.handleSubtitleAvailable(available);
  }

  /// SubtitleTrack runtime CC toggle (flutter-subtitle-template-wiring) — routed from the
  /// unified `SUBTITLE_TOGGLE` event by [TemplateAttachment] (the ONE internal
  /// `LivebuySDK.setListener(...)` subscriber this package owns). Routes THROUGH the existing
  /// [handleSubtitle] seam, reading the CURRENT `subtitle.available` (single source of truth,
  /// no extra cached field) to preserve it — `url` is likewise preserved (unchanged by
  /// [handleSubtitle]'s 2-arg signature).
  void handleSubtitleToggle(bool enabled) =>
      handleSubtitle(available: subtitle.available, enabled: enabled);

  // player-chrome-template — PlayerHeader top-bar chrome / OperationPanel
  // side-rail / VideoInfoPanel info-tab host-fed wiring (D3 / D2 / D4 / D6).

  /// PlayerHeader top-bar chrome (D3) — host feeds the host-pill fields from its
  /// `channel` (title / shop.name / shop.logo / share_url) once channel loads.
  /// Lives on the EXISTING [header] view-model (pure添欄). `momentState` MUST NOT
  /// carry these (double-source). One channel-load → one notify.
  void handleHeaderChrome({
    required String title,
    required String hostName,
    required String shopLogo,
    required String shareUrl,
    bool isLive = false,
    // 回放（已結束直播）flag — host-fed (`type == 3 || (type == 2 && liveStatus == 3)`,
    // 用 top-level `isFinishedLiveReplay(type, liveStatus)` 計算). parity iOS/Android/RN.
    bool isFinishedLiveReplay = false,
    // 搶購中 flag — host-fed raw passthrough of `channel.isFlashSale`
    // (channel-flash-sale-flag-template-flutter). 與 isLive / isFinishedLiveReplay
    // 獨立、互不影響。Default false.
    bool isFlashSale = false,
    // 直播管家搶購場需要商品關鍵字 — host-fed raw passthrough of `channel.saleKeywordRequired`
    // (live-bid-flutter-template；接法同 isFlashSale)。Default false.
    bool saleKeywordRequired = false,
  }) =>
      header.setChrome(
        title: title,
        hostName: hostName,
        shopLogo: shopLogo,
        shareUrl: shareUrl,
        isLive: isLive,
        isFinishedLiveReplay: isFinishedLiveReplay,
        isFlashSale: isFlashSale,
        saleKeywordRequired: saleKeywordRequired,
      );

  /// VOD playback progress (VOD-2) — host echoes a progress snapshot
  /// (position / duration / isPlaying / isReplay). `isReplay` (a LIVE stream
  /// scrubbed behind the live edge) drives the reference-ui bottom-bar replay
  /// variant. One change → one notify (diff on the state).
  ///
  /// flutter-vod-playback-progress-template: in production a host typically
  /// wires this directly from the REAL native-backed
  /// `LivebuyPlayerCore(onPlaybackProgressChange: template.handlePlaybackProgress)`
  /// bridge callback added by `flutter-vod-playback-progress-core` (driven by
  /// the `'playbackProgress'` case on `EventChannel('tv.livebuy/player_events')`)
  /// — this method's signature and diff-then-notify contract are unchanged;
  /// only the typical data source is now a real bridge event instead of an
  /// arbitrary host echo. See [togglePlayPause] / [seek] / [seekBy] for the
  /// VOD-2 control-exit counterparts.
  void handlePlaybackProgress({
    required double position,
    required double duration,
    required bool isPlaying,
    required bool isReplay,
  }) =>
      playbackProgress.setProgress(
        position: position,
        duration: duration,
        isPlaying: isPlaying,
        isReplay: isReplay,
      );

  /// OperationPanel side-rail enablement (D2) — host feeds the derived flags from
  /// its `channel` (live_status / guest_comment / shop.service_link) +
  /// `momentState` (is_subtitle). `goods` / `like` / `share` / `more` are always
  /// enabled. One change → one notify.
  void handleRailEnablement({
    required bool chatEnabled,
    required bool subtitleAvailable,
    required bool serviceLinkAvailable,
    required bool guestEditAvailable,
  }) =>
      operationRail.handleEnablement(
        chatEnabled: chatEnabled,
        subtitleAvailable: subtitleAvailable,
        serviceLinkAvailable: serviceLinkAvailable,
        guestEditAvailable: guestEditAvailable,
      );

  /// Update ONLY the LIVE chat-enabled flag (問題4) — a mid-live `guest_comment` change relayed by
  /// the native core via POLL_RECEIVED; the other rail flags are preserved. Lets RN/Flutter apply a
  /// backend「開啟訪客留言」change WITHOUT a re-enter.
  void handleChatEnabled(bool chatEnabled) => operationRail.handleChatEnabled(chatEnabled);

  /// Update ONLY the LIVE guest-name-edit-availability flag — a mid-live `guest_comment` change
  /// relayed by the native core via POLL_RECEIVED (`guest-edit-available-poll-derive-template-
  /// flutter`); the other rail flags are preserved.
  void handleGuestEditAvailable(bool guestEditAvailable) =>
      operationRail.handleGuestEditAvailable(guestEditAvailable);

  /// OperationPanel bag-count (D2) — host echoes `products.count` alongside the
  /// products snapshot (DERIVED from ProductOverlay's products — no second copy).
  void handleBagCount(int count) => operationRail.handleBagCount(count);

  /// OperationPanel heart-burst (D2) — one core `likePerformed` / unified
  /// `VIDEO_LIKE` arrived (愛心 API succeeded) → bump the monotonic burst tick so
  /// the host plays the heart-burst animation. The template draws NO animation,
  /// does NOT call like itself (real like goes via `simulateLikeTap` + throttle).
  void handleLikePerformed() => operationRail.handleLikePerformed();

  /// VideoInfoPanel info-tab fields (D4) — host feeds the「直播資訊」fields from its
  /// `channel` (title / publish_at / shop.name / shop.intro / shop.logo). EXCLUDES
  /// `description` (LBChannel has no such field — R6). `isSubscribed` is NOT fed
  /// here — info-tab reads the SAME truth as [header] (single-source).
  void handleInfo({
    required String title,
    required String publishAt,
    required String shopName,
    required String shopIntro,
    required String shopLogo,
  }) =>
      infoTab.handleInfo(LBInfoTabFields(
        title: title,
        publishAt: publishAt,
        shopName: shopName,
        shopIntro: shopIntro,
        shopLogo: shopLogo,
      ));

  /// VideoInfoPanel tab switch (D4) — `info` always selectable; `notice` only when
  /// [noticeTab].canOpen is true (else no-op). When the current tab is `notice`
  /// and 公告轉空, the active tab auto-falls-back to `info` (handled inside
  /// [DefaultInfoTab] via a notice-tab listener — no extra wiring needed here).
  void handleSelectInfoTab(LBInfoPanelTab tab) => infoTab.selectTab(tab);

  /// DISMISS_REQUEST — Navigator.pop (Task 6.5)
  void handleDismissRequest(BuildContext context) {
    if (Navigator.canPop(context)) Navigator.pop(context);
  }

  /// PRODUCT_TAP — `diversion == 1` routes the purchase-page URL by
  /// `LBURLOpenPolicy.decide` (url-open-host-routing-template-flutter):
  /// `LBURLOpenTarget.inApp` → the in-app browser seam, `.external` → the
  /// system URL router seam, unopenable (`null`) → a safe no-op. The template
  /// MUST NOT hard-code「一律 in-app」or「一律 external」at this call site — see
  /// [_openResolvedUrl]. `diversion == 0` opens the host-bindable
  /// product-detail sheet stack (product-sheet-stack-template, D1): maps the
  /// full `LBProduct` into [productSheet], remaps [variantPicker] from its
  /// specOptions / specifications, and recomputes [qtyStepper] bounds from the
  /// effective stock (selection / qty are RESET on a new product). Only reached
  /// when the host did NOT intercept `productTap`; when [hostOwnsCart] is true
  /// (host took over via route A) the detail sheet is NOT set. Interception
  /// order is unchanged: intercept (upstream) → verdict → present.
  ///
  /// The full `LBProduct` is host-wired (the bridge `PRODUCT_CLICK` carries only
  /// `{product_id, video_id}` — too light; D7 / D8), exactly like the other
  /// host-fed moment-state typed sources.
  Future<void> handleProductTap({
    required dynamic product,
    required int diversion,
  }) async {
    if (diversion == 1) {
      await _openResolvedUrl(product?.diversionUrl as String? ?? '');
      return;
    }
    // diversion == 0 — in-app product panel → product-detail sheet stack.
    if (hostOwnsCart) return; // host took over (route A) — exclude.
    if (product is! LBProduct) return;
    _openProductDetail(product);
  }

  /// The single URL-open exit for the `diversion == 1` purchase-page flow
  /// (url-open-host-routing-template-flutter). Decides via core
  /// [LBURLOpenPolicy.decide] and dispatches to exactly one of the two
  /// injected seams. MUST use [LBURLOpenDecision.url] (never [rawUrl]) so
  /// callers never see a parser differential; `null` (not openable) is a SAFE
  /// no-op — no seam call, no exception, no blank browser.
  ///
  /// The `switch` below is a STATEMENT with no `default` clause — verified
  /// (this change's own disposable probe, see design.md decision D-B) to be a
  /// HARD compile error in this project
  /// (`non_exhaustive_switch_statement`, package language version `3.0`, both
  /// `switch` statement AND expression forms are equally hard errors here) when
  /// [LBURLOpenTarget] gains a member this helper does not handle. Statement
  /// form is chosen only because it mirrors this codebase's existing
  /// enum-switch convention (e.g. `LBActivityTier.rank` in
  /// `default_activity_feed.dart`), not because the expression form would be
  /// any less safe.
  ///
  /// flutter-url-open-crash-guard-template — the seam call is wrapped in a
  /// `try`/`catch` (this is the ONLY place both branches share, so it guards
  /// the default `url_launcher`-backed openers AND any host-injected custom
  /// opener from a single chokepoint). A real-device crash showed `launchUrl`
  /// can throw (no app can handle the URL / Android 11+ missing a `<queries>`
  /// manifest entry / any future package-behavior change) and, unguarded, that
  /// exception propagated all the way out of `handleProductTap` and crashed
  /// the host app. MUST NOT rethrow — a swallowed failure (debug log + no-op)
  /// is a strictly safer degradation than an app crash. This guard MUST NOT
  /// change the three-way routing decision itself (in-app / external /
  /// unopenable) — it only wraps the already-decided seam call.
  Future<void> _openResolvedUrl(String rawUrl) async {
    final decision = LBURLOpenPolicy.decide(rawUrl);
    if (decision == null) return;
    final resolved = decision.url.toString();
    try {
      switch (decision.target) {
        case LBURLOpenTarget.inApp:
          await _openInAppBrowser(resolved);
        case LBURLOpenTarget.external:
          await _openExternalUrl(resolved);
      }
    } catch (e) {
      debugPrint('[DefaultTemplate] url-open seam threw (swallowed, safe no-op): $e');
    }
  }

  /// Map the product into the detail sheet + reset variant/qty (D1). The
  /// selection RESET (variant picker remap) + qty bounds recompute are
  /// orchestrated here because the sibling view-models are template-held.
  void _openProductDetail(LBProduct product) {
    // Opening a (different) detail clears a stale needs-login gate from a prior product's
    // add (parity iOS/Android/RN sheet-open reset).
    _addToCartNeedsLogin = false;
    // cart-add-loading-state-flutter: 開新詳情清除 stale in-flight（與 needs-login 並列）。
    _addToCartInFlight = false;
    // live-bid-flutter-template — 點商品（含同一商品重點）都清掉上一次的下標結果。
    _bidOutcome = null;
    _openProductLimitNum = product.limitNum;
    final bidMode = isBidMode;
    productSheet.openDetail(
      product,
      _currentOtherGoods,
      LBDetailBidContext(
          bidMode: bidMode, saleKeywordRequired: header.saleKeywordRequired),
    );
    variantPicker.reset(product.specOptions, product.specifications);
    // live-bid-flutter-template — parity iOS `openProductDetail` / Android `handleProductTap`:
    // 無規格群組、只有一個規格的商品，variantPicker 會自動解析出該規格；限購與數量上限的庫存都以
    // 已解析的規格為準（沒有則商品層），soldOut 仍取商品層。
    final selected = variantPicker.selectedSpec;
    final limit = effectiveLimitNum(product.limitNum, selected, bidMode);
    productSheet.updateLimitNum(limit);
    qtyStepper.recomputeBounds(
      stock: selected?.stock ?? product.stock,
      soldOut: product.soldOut,
      resetQty: true,
      limit: limit,
    );
  }

  /// Host supplies the shop id (route-B `shop_id`) from its `channel` (the
  /// Flutter bridge `LBProduct` has no shopId). Host-wired typed source, like
  /// other channel-derived fields (header chrome / info-tab).
  void setShopId(String shopId) => _shopId = shopId;

  /// flutter-add-to-cart-channel-shop-id-template — host／容器在每次頻道資料到達時餵入當前頻道
  /// 商家 id（來源 core `LBPlayerChannelInfo.shopId`，缺值為空字串）。每次呼叫覆寫前值；
  /// `null` 存成空字串，空白視為「沒有」。只快取、不發通知（同 [setOtherGoods]）；下次加購時
  /// 優先於 [setShopId] 與 `LivebuySDK.currentShopId`（parity iOS／Android `channel.shop.id`）。
  void handleChannelShopId(String? shopId) => _channelShopId = shopId ?? '';

  /// Host picked variant option [optionIndex] in group [groupIndex]. Updates the
  /// selection and re-clamps qty to the newly-resolved spec's stock (D2 / D3).
  void selectVariant(int groupIndex, int optionIndex) {
    variantPicker.selectVariant(groupIndex, optionIndex);
    _reclampQtyForSelection();
  }

  /// Recompute qty bounds from the current selection: prefer the selected spec's
  /// stock, else the product stock (D3). Keeps qty (a spec switch is not a fresh
  /// open) but clamps it into the new range.
  void _reclampQtyForSelection() {
    final detail = productSheet.detail;
    if (detail == null) return;
    final spec = variantPicker.selectedSpec;
    final stock = spec?.stock ?? detail.stock;
    final soldOut = (spec != null && spec.stock <= 0) ? 1 : detail.soldOut;
    // live-bid-flutter-template — 規格層限購優先，否則商品層；非搶購場直播中為 0。
    final limit = effectiveLimitNum(_openProductLimitNum, spec, isBidMode);
    productSheet.updateLimitNum(limit);
    qtyStepper.recomputeBounds(stock: stock, soldOut: soldOut, limit: limit);
  }

  /// qty-stepper intents (host binds `LBPQtyStepper` ±). Clamp inside the model.
  void setQty(int value) => qtyStepper.setQty(value);
  void incQty() => qtyStepper.incQty();
  void decQty() => qtyStepper.decQty();

  /// Host「關閉商品明細 sheet」intent — clears the product-detail state
  /// ([DefaultProductSheet.detail] → null). The reference-ui sheet's dismiss wires
  /// here so the template's `detail` returns to null; otherwise [_openProductDetail]
  /// is diff-then-notify (re-opening the SAME product is a no-op), so a closed sheet
  /// could not be re-opened by tapping the same product again until a DIFFERENT
  /// product changed `detail`. [DefaultProductSheet.clearDetail] notifies its own
  /// listeners iff it cleared something (no-op when already null) — exactly the
  /// notification the bound `ListenableBuilder` needs. Parity with iOS
  /// `DefaultPlayerTemplate.closeProductDetail()` (expose-close-product-detail-template).
  void closeProductDetail() => productSheet.clearDetail();

  /// mini-cart intents. [openMiniCartDetail] re-opens the peeked product's
  /// detail sheet (host must re-feed the full `LBProduct`; the peek is light).
  void dismissMiniCart() => miniCart.dismissMiniCart();

  /// cart-CTA「開啟購物車」passthrough intent (D4, view-cart-event-flutter-template).
  /// The template owns NO checkout; it forwards to the injected [ViewCartRequester]
  /// with the current product detail's id (商品詳情頁 CTA) or `null` (商品列表底部
  /// CTA → the core seam omits the `product_id` key). The host wires the requester
  /// to the player ref's `requestViewCart(productId:)` (emit `VIEW_CART`). When no
  /// requester is injected (default), this is a safe no-op.
  void openCart() {
    _viewCartRequester(productSheet.detail?.productId);
  }

  /// Reset the per-session cart-CTA count (teardown / new video, D4 / OQ2).
  void resetCartForSession() => cartCTA.resetForSession();

  /// flutter-cart-add-proactive-gate-retry-token-template — 主動閘：註冊 retry closure 取得 token，
  /// 再以 `retry_token` 派發 `AUTH_REQUIRED('cart_add')`。fire-and-forget（不延遲 [addToCart] 完成，
  /// 例外吞掉只 debugPrint）；不論 host 是否攔截皆保留 token（parity iOS/Android）。
  /// closure 重跑 [addToCart]，閘於重試時重新評估（已登入→正常加購；仍未登入→再註冊新 token；
  /// detail 已關閉→既有 `detail == null` 早退為 no-op）。SDK 不自動 replay。
  void _dispatchProactiveCartAddAuthRequired() {
    try {
      final token = _registerPendingRetry(() {
        unawaited(addToCart().catchError((Object e) {
          debugPrint('[livebuy] cart_add retry failed: $e');
        }));
      });
      unawaited(_dispatchAuthRequired('cart_add',
              videoId: _currentVideoId, retryToken: token)
          .then((_) {}, onError: (Object e) {
        debugPrint('[livebuy] cart_add AUTH_REQUIRED dispatch failed: $e');
      }));
    } catch (e) {
      debugPrint('[livebuy] cart_add proactive gate dispatch failed: $e');
    }
  }

  /// product-sheet-stack-template (D5) — route-B add-to-cart intent. Gates on:
  /// (a) [hostOwnsCart] (host took over via route A) → MUST NOT delegate;
  /// (b) product has spec groups but selection is incomplete (`selectedSpec ==
  /// null`) → MUST NOT delegate, sets [needsVariantSelection];
  /// (c) `qty max == 0` (out of stock) → MUST NOT delegate.
  /// Otherwise builds `LBAddToCartOptions` (goodsId / num=qty /
  /// specificationId=selectedSpecificationId, omitted when no spec) and delegates
  /// the injected requester (route B). On success sets the mini-cart peek AND
  /// increments the cart-CTA count (two state mutations → the host's listeners
  /// fire, coalesced per the existing ChangeNotifier fan-in); on failure sets
  /// [addToCartFailed] WITHOUT touching the count. MUST NOT build HTTP itself.
  ///
  /// live-bid-flutter-template — 搶購場直播中（[isBidMode]）通過全部守門後改走 [_placeBid]（下標，
  /// 不打 addcart）；商品明細 `buyButtonHidden` 時不動作。
  Future<void> addToCart() async {
    _addToCartFailed = false;
    _addToCartNeedsLogin = false;
    _needsVariantSelection = false;
    final detail = productSheet.detail;
    if (detail == null) return; // no open detail — nothing to add.
    if (hostOwnsCart) return; // route A took over — no route-B delegation.
    // live-bid-flutter-template — 有明細、且非 hostOwnsCart 時才重設下標結果（parity iOS / Android / RN）。
    _bidOutcome = null;
    // live-bid-flutter-template — 直播管家搶購場商品沒關鍵字 → 隱藏購買鈕，不呼叫任何 requester。
    if (detail.buyButtonHidden) return;

    // flutter-add-to-cart-login-gate-template：全域「加購前必須登入」政策開啟且未登入 →
    // 本地攔截，完全不委派 requester。刻意排在 hostOwnsCart 之後（host 接管時 SDK 完全不該
    // 做任何事）、選規格 / 售罄守門之前（parity iOS/Android/RN：使用者連自己有沒有資格結帳
    // 都不確定時，跟他談規格/庫存沒有意義）。只有政策開啟時才 await isLoggedIn()（避免預設
    // 關閉時多一次不必要的 method channel 往返）。重用既有 addToCartNeedsLogin 呈現路徑，
    // 不動 addToCartFailed / addToCartInFlight（比照既有 isAddToCartAuthRequired 分支同樣
    // 不碰這兩個旗標）；此類別非 ChangeNotifier（純欄位、無 notify），比照同檔案其他分支寫法。
    final requireLogin = LivebuySDK.requireLoginForAddToCart;
    if (requireLogin) {
      final loggedIn = await LivebuySDK.isLoggedIn();
      if (addToCartRequiresLoginLocally(requireLogin, loggedIn)) {
        _addToCartNeedsLogin = true; // 同步先設好，再做（非阻塞的）token 註冊 + 派發。
        _dispatchProactiveCartAddAuthRequired();
        return;
      }
    }

    // Gate: has spec groups but selection incomplete → 請選規格.
    if (variantPicker.hasGroups && variantPicker.selectedSpec == null) {
      _needsVariantSelection = true;
      return;
    }
    // Gate: out of stock (qty max == 0) → block.
    if (qtyStepper.max == 0) return;
    // live-bid-flutter-template — 搶購場直播中改為下標。
    if (isBidMode) return _placeBid(detail);

    // cart-add-loading-state-flutter: 通過全部 guards → 即將委派 requester。在第一個 `await` 之前
    // 同步設 in-flight true（reference-ui `final f = addToCart()` 回來時可立即讀以顯示 loading）。
    // 純欄位、不 notify（template 非 ChangeNotifier；呈現由 container 驅動）。
    _addToCartInFlight = true;
    final specId = variantPicker.selectedSpecificationId;
    // fix-flutter-addtocart-empty-shopid: no production call site ever invokes
    // [setShopId] (`LivebuyUI.install()` constructs this template before
    // `LivebuySDK.configure()` has even run, so there is no value to read yet —
    // see design.md), so `_shopId` was always `''`, sending `shop_id=''` to
    // `POST /sdk/video/addcart` → backend `ServerError(500, "參數錯誤")` on every
    // add-to-cart through the drop-in player. Fall back to `LivebuySDK.currentShopId`
    // (the same "auto-fallback to the configured shop" idiom already used by
    // `live_buy_player.dart`'s live-now pill) so an un-set `_shopId` still resolves
    // to the real configured shop by the time a host can actually reach this CTA.
    // flutter-add-to-cart-channel-shop-id-template — 取值順序改為：頻道商家 id
    // （[handleChannelShopId]，parity iOS／Android `channel.shop.id`）→ [setShopId] →
    // `LivebuySDK.currentShopId`，每次加購時讀取。皆無時 options 帶空字串：預設 requester
    // 不呼叫 core、歸為失敗；host 注入的 requester 照舊收到 options（不改其行為）。
    final effectiveShopId = resolveAddToCartShopId(
          channelShopId: _channelShopId,
          hostShopId: _shopId,
          configuredShopId: LivebuySDK.currentShopId,
        ) ??
        '';
    final options = LBAddToCartOptions(
      shopId: effectiveShopId,
      goodsId: int.tryParse(detail.productId),
      num: qtyStepper.qty,
      specificationId: specId == null ? null : int.tryParse(specId),
      // cart-add-tier2-unify：帶入當前影片短碼 → core CART_ADD_REQUEST.video_id。
      videoId: _currentVideoId,
    );
    try {
      await _addToCartRequester(options);
      // Success → mini-cart peek + cart-CTA count (D5). Two ChangeNotifier
      // mutations; the host re-reads on each (coalesce is per-notifier).
      miniCart.setPeek(LBMiniCartPeek(
        productId: detail.productId,
        name: detail.name,
        priceShow: detail.priceShow,
        soldOut: detail.soldOut,
      ));
      cartCTA.incrementOnAdd();
      // cart-add-success-close-detail-flutter-template: close the detail (design
      // `confirmAddToCart` / web `addCart()`, same as a placed bid). parity iOS / Android / RN.
      productSheet.clearDetail();
      // cart-add-loading-state-flutter: 成功 → 解除 in-flight。
      _addToCartInFlight = false;
    } catch (e) {
      // Branch the error (cart-add-tier2-unify): a 30s 重複加購 dedupe-hit
      // ([LBErrorCartAddDeduplicated]) → 已加入 UX (refresh mini-cart peek, count
      // UNCHANGED, no failure flag); the core「needs login」signal (LBErrorServer code 401
      // for an empty buy_no) → needs-login (reference-ui login gate); any other error →
      // genuine failure (retry banner). parity iOS/Android/RN.
      if (isAddToCartDeduplicated(e)) {
        // Dedupe-hit「已加入購物車」: refresh the peek but DO NOT increment the CTA
        // count (the original add already bumped it) and DO NOT set the failure flag.
        miniCart.setPeek(LBMiniCartPeek(
          productId: detail.productId,
          name: detail.name,
          priceShow: detail.priceShow,
          soldOut: detail.soldOut,
        ));
      } else if (isAddToCartAuthRequired(e)) {
        _addToCartNeedsLogin = true;
      } else {
        _addToCartFailed = true;
      }
      // cart-add-loading-state-flutter: 任一結果分支完成 → 解除 in-flight。
      _addToCartInFlight = false;
    }
  }

  /// live-bid-flutter-template — 搶購下標（parity iOS / Android / RN）。不打 addcart、不動 mini-cart /
  /// 購物車計數 / [addToCartFailed]。成功 → [LBBidOutcomePlaced] 並關閉商品明細；防重複 → 結果不變；
  /// 401 → [addToCartNeedsLogin]；其他 → [LBBidOutcomeFailed]（帶 `backendErrorCode`）。任何結果都
  /// 結束 [addToCartInFlight]。
  Future<void> _placeBid(LBProductDetailState detail) async {
    _addToCartInFlight = true; // 第一個 await 之前同步設好（同加購路徑）。
    final specId = variantPicker.selectedSpecificationId;
    final request = LBBidRequest(
      goodsId: int.tryParse(detail.productId),
      num: qtyStepper.qty,
      specificationId: specId == null ? null : int.tryParse(specId),
      videoId: _currentVideoId,
    );
    try {
      await _bidRequester(request);
      _bidOutcome = const LBBidOutcomePlaced();
      productSheet.clearDetail();
    } catch (e) {
      _applyBidRejection(classifyBidRejection(e));
    }
    _addToCartInFlight = false;
  }

  void _applyBidRejection(BidRejection rejection) {
    switch (rejection.kind) {
      case BidRejectionKind.deduplicated:
        break; // 同一商品規格的下標仍在進行中 — 結果不變。
      case BidRejectionKind.needsLogin:
        _addToCartNeedsLogin = true;
      case BidRejectionKind.failed:
        _bidOutcome = LBBidOutcomeFailed(rejection.code);
    }
  }

  /// keyword-bid-result-toast-flutter-template — core `BID_PLACE_RESULT` 由 [TemplateAttachment] 轉入。只處理
  /// 聊天關鍵字下標（`is_keyword` 為真）：更新 [bidOutcome] 並經 [keywordBidResult] 通知 reference-ui 顯示提示。
  /// 按鈕下標忽略（其 requester 已設定結果）；事件 `video_id` 不是目前影片（換片後才到）→ 忽略。
  void handleBidPlaceResult(Map<String, Object?> params) {
    final outcome = keywordBidOutcome(params);
    if (outcome == null) return;
    final eventVideo = params['video_id'];
    final current = _currentVideoId;
    if (eventVideo is String && eventVideo.isNotEmpty && current != null && current.isNotEmpty &&
        eventVideo != current) {
      return;
    }
    _bidOutcome = outcome;
    keywordBidResult.record(outcome);
  }

  /// live-bid-flutter-template — core `BID_WON`（`ordered` 或 `failed`）由 [TemplateAttachment] 轉入。
  /// 沒有非空字串 `buying_id` 忽略；同 `buying_id` 不重複。
  void handleBidWon(Map<String, Object?> params) {
    final item = LBBidWonItem.fromParams(params);
    if (item != null) bidWon.record(item);
  }

  /// 「確定」：以全部 `buying_id` 呼叫確認 requester 一次（videoId 取 [currentVideoId]，無則 `''`），
  /// 並清空關閉得標視窗。確認失敗不會讓 items 回來。
  void confirmBidWin() =>
      bidWon.confirm((ids) => _bidConfirmRequester(_currentVideoId ?? '', ids));

  /// 「取消」：清空關閉得標視窗，不確認。
  void dismissBidWon() => bidWon.clear();

  // Layout well-known keys (Task 6.7)

  String get productOverlayPosition =>
      _effectiveConfig.layoutValue('productOverlay_position', 'bottom') as String;

  String get productOverlayStyle =>
      _effectiveConfig.layoutValue('productOverlay_style', 'sheet') as String;
}

/// Visibility cascade for operation panel buttons (Task 6.6).
class DefaultOperationPanel {
  final bool chatVisible;
  final bool productVisible;
  final bool announcementVisible;

  DefaultOperationPanel({
    required SDKConfig sdkConfig,
    LBUIOptions? hostOptions,
  })  : chatVisible = ConfigMerger.effectiveVisibility(
          sdkValue: sdkConfig.visibility?.chat,
          hostValue: hostOptions?.visibility?.chat,
          templateDefault: true,
        ),
        productVisible = ConfigMerger.effectiveVisibility(
          sdkValue: sdkConfig.visibility?.productOverlay,
          hostValue: hostOptions?.visibility?.productOverlay,
          templateDefault: true,
        ),
        // #1 — the 公告 (announcement) button is gated by `videoInfoPanel`, NOT
        // `activityNotification` (Visibility Cascade spec / D1). `activityNotification`
        // controls the ActivityNotification component itself and has no panel button.
        announcementVisible = ConfigMerger.effectiveVisibility(
          sdkValue: sdkConfig.visibility?.videoInfoPanel,
          hostValue: hostOptions?.visibility?.videoInfoPanel,
          templateDefault: true,
        );
}

/// Default Widget template event handler (Task 6.5).
class DefaultWidgetTemplate {
  final SDKConfig sdkConfig;
  final LBUIOptions? hostOptions;

  final WidgetVideoTapRequester _videoTapRequester;

  /// widget-content-template — host-bindable widget content view-model. Mirrors
  /// the core `LivebuyWidget` read surface (`videos` / `mode` / `currentPage` /
  /// `lastPage` / `liveVideo` / `isClosed`-derived `minimized`) + the web-embed
  /// colors (raw passthrough from widget-bridge-color-core) + `productCard`
  /// (raw passthrough from widget-product-card-bridge-flutter, arriving on the
  /// snapshot wire rather than the colors call) + `isInitialLoading` (host-driven
  /// first-page-fetch-in-flight flag, no wire source of its own —
  /// widget-loading-placeholder-flutter). Host binds
  /// [DefaultWidgetContent.current] with `ListenableBuilder` to draw `widgets.jsx`.
  /// The template draws NO cards / rows / floating window / minimized bubble.
  ///
  /// On Flutter the content is HOST-FED off the per-view widget bridge (D7): the
  /// host wires the content snapshot via [handleWidgetSnapshot] and the colors via
  /// [handleWidgetColors] (off `LivebuyWidgetController.onWidgetResponse`), exactly
  /// like it wires the player moment / chrome typed sources. READ surface public;
  /// ingestion `@internal`.
  final DefaultWidgetContent content = DefaultWidgetContent();

  DefaultWidgetTemplate({
    required this.sdkConfig,
    this.hostOptions,
    WidgetVideoTapRequester? videoTapRequester,
  }) : _videoTapRequester = videoTapRequester ?? ((_) {}) {
    // #3 — surface backend widget layout keys this template version doesn't recognise.
    DefaultLayoutKeys.logUnknown('widget', sdkConfig.layout?.widget);
  }

  late final EffectiveConfig _effectiveConfig =
      EffectiveConfig(sdkConfig, hostOptions);

  /// Widget card tap → full-screen open Player intent (parity with
  /// iOS/Android/RN `DefaultWidgetTemplate.handleVideoTap`). Forwards the tapped
  /// card's [videoId] to the host-wired requester so the host navigates/presents
  /// the full-screen Player. Inert no-op when no requester was injected
  /// (headless-safe). MUST NOT render any Player pixels — the full-screen Player
  /// page is drawn by the host.
  void handleVideoTap(String videoId) {
    _videoTapRequester(videoId);
  }

  // widget-content-template — host-fed widget content wiring (D7).

  /// Host feeds the widget content snapshot read from the snake_case widget
  /// bridge wire (`videos` / `current_page` / `last_page` / `mode` /
  /// `is_closed` / `live_video` / `product_card`). Mirrors the core
  /// `LivebuyWidget` state into
  /// [content]; `minimized` is derived from `mode == floating && is_closed`;
  /// `product_card` is raw passthrough (missing → `null`, never defaulted to
  /// `inside`). Diff-then-notify (one real change → one notify). MUST NOT render
  /// pixels.
  void handleWidgetSnapshot(Map<String, Object?> params) =>
      content.handleWidgetSnapshot(params);

  /// Host feeds the web-embed colors off the core
  /// `LivebuyWidgetController.onWidgetResponse` (LBWidgetColors —
  /// widget-bridge-color-core). Raw passthrough; never interpreted. Missing colors
  /// → the host simply never calls this and [content] keeps the core defaults
  /// (`widgetColor = 1` / `widgetBgcolor = null`).
  void handleWidgetColors(LBWidgetColors colors) =>
      content.handleWidgetColors(colors);

  /// Host echoes a floating-widget close / re-expand (`simulateClose` / re-open),
  /// re-deriving `floating` ⇄ `minimized` (D3). No-op when not floating-derived.
  void handleFloatingClosed(bool isClosed) =>
      content.handleFloatingClosed(isClosed);

  /// Host drives the FIRST page fetch-in-flight flag
  /// (widget-loading-placeholder-flutter). Has NO wire source of its own — the
  /// reference-ui call site MUST call this with `true` immediately before
  /// `await fetchWidget(...)` for page 1, and with `false` once that call
  /// settles on EITHER the success or the failure path, or [content] is left
  /// stranded showing a permanent loading placeholder. [handleWidgetSnapshot]
  /// does NOT auto-clear it — the two are orthogonal mutators.
  void handleWidgetInitialLoading(bool loading) =>
      content.handleWidgetInitialLoading(loading);

  // Widget layout well-known keys (Task 6.7)

  String get carouselEffect =>
      _effectiveConfig.widgetLayoutValue('carousel_effect', 'slide') as String;

  bool get carouselAutoPlay =>
      _effectiveConfig.widgetLayoutValue('carousel_autoPlay', false) as bool;

  int get gridColumns =>
      _effectiveConfig.widgetLayoutValue('grid_columns', 2) as int;
}
