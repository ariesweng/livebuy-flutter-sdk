import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'backend_error_code.dart';
import 'event_listener.dart';
import 'language_cache.dart';
import 'lb_event.dart';
import 'models.dart';
import 'sdk_config.dart';

const MethodChannel _channel = MethodChannel('tv.livebuy/sdk');

/// Livebuy SDK entry point.
///
/// Call [configure] once at App launch before any other call. After configure(),
/// install a single [LBEventListener] with [setListener] to receive every SDK
/// event (player events, cart requests, auth gates, etc).
class LivebuySDK {
  LivebuySDK._();

  static LBEventListener? _listener;
  static bool _handlerInstalled = false;

  /// Dart-only backing store for [enableDirectCloseButton]
  /// (`player-direct-close-button`). Deliberately NEVER sent over the
  /// `tv.livebuy/sdk` method channel — see the getter doc for why. Default
  /// `true` (direct close) — a deliberate, breaking UX default change
  /// (`flutter-player-direct-close-button-default-true`).
  static bool _enableDirectCloseButton = true;

  /// Dart-only backing store for [requireLoginForAddToCart]
  /// (`flutter-add-to-cart-login-gate-core`). Deliberately NEVER sent over the
  /// `tv.livebuy/sdk` method channel — mirrors [_enableDirectCloseButton]'s
  /// rationale: this flag only drives whether Flutter's own Dart add-to-cart
  /// logic (`flutter-ui`'s `DefaultPlayerTemplate.addToCart()`, downstream
  /// template change) blocks locally before calling [LivebuySDK.addToCart] —
  /// the native iOS/Android SDK never sees or needs to know about it. Default
  /// `false` (unlike `_enableDirectCloseButton`'s `true`) — unchanged existing
  /// behavior: the SDK does not proactively block a guest's add-to-cart.
  static bool _requireLoginForAddToCart = false;

  /// Dart-only backing store for [currentShopId]
  /// (`flutter-live-now-pill-auto-shopid-turnkey-core`). Unlike
  /// [_enableDirectCloseButton], the underlying `shopId` value IS still sent
  /// over the `tv.livebuy/sdk` method channel — this field is a parallel
  /// Dart-side cache of the same value, not a replacement for the existing
  /// native forward. `null` before [configure] has ever been called.
  static String? _currentShopId;

  /// Dart-side cache of the [LBConfigOptions.vodEndBehavior] last passed to
  /// [configure] (`vod-end-loop-flutter-core`). Unlike
  /// [_enableDirectCloseButton], the value IS also forwarded to native — this
  /// is a parallel echo for synchronous Dart reads (e.g. `flutter-reference-ui`).
  /// Default [LBVodEndBehavior.loop], matching native core.
  static LBVodEndBehavior _vodEndBehavior = LBVodEndBehavior.loop;

  /// Dart-only backing store for [moderationTermsMode]
  /// (`comment-moderation-terms-mode-flutter-core`). Deliberately NEVER sent
  /// over the `tv.livebuy/sdk` method channel and never persisted: the released
  /// native pin has no such `configure` parameter, and the terms dialog is shown
  /// by the Dart view-model layer, not by native. Default
  /// [LBModerationTermsMode.sdkManaged].
  static LBModerationTermsMode _moderationTermsMode = LBModerationTermsMode.sdkManaged;

  /// Provider from the last [configure] (`sdk-access-token-flutter-core`);
  /// `null` in HMAC mode. Native asks for tokens through the reverse
  /// `requestAccessToken` call, served by [_onMethodCall].
  static LBAccessTokenProvider? _accessTokenProvider;

  // MARK: - Configure

  /// Initialize the SDK. Must be called once at App launch.
  ///
  /// Per `sdk-config/spec.md`, the native side awaits `/sdk/config` under a
  /// stale-while-revalidate policy. On HMAC failure the future throws a
  /// [PlatformException] with code `NOT_CONFIGURED`. All other transport
  /// failures emit `SDK_CONFIG_LOAD_FAILED` and resolve successfully with
  /// SDK fallback default.
  static Future<void> configure(LBConfigOptions options) async {
    // player-direct-close-button: pure Dart-side default, captured
    // synchronously (before the network round-trip below) so it is available
    // even if `invokeMethod` throws `NOT_CONFIGURED` on an HMAC failure — it
    // is a host UI preference, not part of "is the SDK configured" state, and
    // is NEVER forwarded to native (see [enableDirectCloseButton] doc).
    _enableDirectCloseButton = options.enableDirectCloseButton;
    // flutter-add-to-cart-login-gate-core: pure Dart-side default, captured
    // synchronously alongside `_enableDirectCloseButton` above — this flag
    // only governs local Dart add-to-cart logic and is NEVER forwarded to
    // native (see [requireLoginForAddToCart] doc).
    _requireLoginForAddToCart = options.requireLoginForAddToCart;
    // flutter-live-now-pill-auto-shopid-turnkey-core: cache the shopId this
    // call was made with, synchronously and unconditionally, before the
    // round-trip below — so a host reading [currentShopId] back sees the
    // value it just attempted to configure with even if the round-trip
    // itself throws `NOT_CONFIGURED` on an HMAC failure. This does NOT
    // change or replace the existing native forward of `shopId` below — it
    // is a parallel Dart-side echo of the same input value (see
    // [currentShopId] doc).
    _currentShopId = options.shopId;
    // vod-end-loop-flutter-core: Dart-side echo captured synchronously before
    // the round-trip (same rationale as `_currentShopId`); the value is ALSO
    // forwarded to native below as `vodEndBehavior`.
    _vodEndBehavior = options.vodEndBehavior;
    // comment-moderation-terms-mode-flutter-core: Dart-only, captured
    // synchronously like the fields above and NEVER forwarded to native (see
    // [moderationTermsMode] doc). Every configure overwrites it.
    _moderationTermsMode = options.moderationTermsMode;
    // sdk-access-token-flutter-core: the provider must be reachable before the
    // native configure starts asking for its first token (the `/sdk/config`
    // fetch), so it is set and the reverse handler installed first. A later
    // HMAC configure clears it.
    _accessTokenProvider = options.accessTokenProvider;
    if (options.usesAccessToken) _ensureMethodCallHandler();
    try {
      await _invokeConfigure(options);
    } finally {
      // i18n-language-source-flutter-core: re-read the native current language
      // once the native configure settles — success OR failure (native language
      // state may already have changed even when configure throws). Fire and
      // forget; failures keep the cached value.
      _refreshLanguageCache();
    }
  }

  static Future<void> _invokeConfigure(LBConfigOptions options) async {
    await _channel.invokeMethod('configure', {
      'apiKey': options.apiKey,
      'secret': options.secret,
      'shopId': options.shopId,
      'lang': options.lang?.code,
      'displayName': options.user?.displayName,
      'avatarUrl': options.user?.avatarUrl,
      'externalUserId': options.user?.externalUserId,
      'autoPipOnIntercept': options.autoPipOnIntercept,
      'apiVersion': options.apiVersion,
      'configFetchTimeoutMs': options.configFetchTimeoutMs,
      'enableConversionAttribution': options.enableConversionAttribution,
      'enablePowerProfileAdaptation': options.enablePowerProfileAdaptation,
      'enableStatReporting': options.enableStatReporting,
      'environment': options.environment.wireName,
      'vodEndBehavior': options.vodEndBehavior.wireName,
      // sdk-access-token-flutter-core: native picks the access-token configure
      // when this is true; apiKey / secret above are then empty.
      'useAccessToken': options.usesAccessToken,
      'memberId': options.memberId,
      'memberName': options.memberName,
    });
  }

  // MARK: - VOD end behavior readback (vod-end-loop-flutter-core)

  /// Read back the [LBConfigOptions.vodEndBehavior] last passed to
  /// [configure] (`vod-end-loop-flutter-core`). A pure, synchronous Dart-side
  /// read (no method-channel round-trip), mirroring [currentShopId]'s
  /// echo-cache pattern: the value itself is forwarded to native
  /// `configure(vodEndBehavior:)` on every [configure] call, and this getter
  /// reflects the caller's last input even if that call threw. Defaults to
  /// [LBVodEndBehavior.loop] before [configure] has ever been called.
  static LBVodEndBehavior get vodEndBehavior => _vodEndBehavior;

  /// Test-only. Resets [vodEndBehavior] back to its [LBVodEndBehavior.loop]
  /// default. Production code never calls this.
  @visibleForTesting
  static void resetVodEndBehaviorForTesting() {
    _vodEndBehavior = LBVodEndBehavior.loop;
  }

  // MARK: - Moderation terms mode (comment-moderation-terms-mode-flutter-core)

  /// The [LBConfigOptions.moderationTermsMode] last passed to [configure]. A
  /// pure, synchronous Dart-side read (no method-channel round-trip); it is
  /// set on every [configure] call, even if the native configure then throws,
  /// and is [LBModerationTermsMode.sdkManaged] before [configure] has ever
  /// been called. Not persisted and not forwarded to native.
  static LBModerationTermsMode get moderationTermsMode => _moderationTermsMode;

  /// Test-only. Resets [moderationTermsMode] to its
  /// [LBModerationTermsMode.sdkManaged] default. Production code never calls this.
  @visibleForTesting
  static void resetModerationTermsModeForTesting() {
    _moderationTermsMode = LBModerationTermsMode.sdkManaged;
  }

  // MARK: - Direct close button (player-direct-close-button, Dart-only)

  /// Current value of [LBConfigOptions.enableDirectCloseButton]
  /// (`player-direct-close-button`). A pure Dart-side read — this does NOT
  /// round-trip through the `tv.livebuy/sdk` method channel, because the
  /// value has no native iOS/Android SDK consumer: it only governs whether
  /// the `flutter-reference-ui` package's `LivebuyPlayer` collapse button
  /// closes directly instead of the two-step collapse → floating card → X
  /// flow. Defaults to `true` before [configure] has ever been called.
  static bool get enableDirectCloseButton => _enableDirectCloseButton;

  /// Test-only. Resets [enableDirectCloseButton] back to its `true` default.
  /// Production code never calls this.
  @visibleForTesting
  static void resetEnableDirectCloseButtonForTesting() {
    _enableDirectCloseButton = true;
  }

  // MARK: - Add-to-cart login gate (flutter-add-to-cart-login-gate-core, Dart-only)

  /// Current value of [LBConfigOptions.requireLoginForAddToCart]
  /// (`flutter-add-to-cart-login-gate-core`). A pure Dart-side read — does NOT
  /// round-trip through the `tv.livebuy/sdk` method channel, because the value
  /// has no native iOS/Android SDK consumer: it only governs whether
  /// `flutter-ui`'s `DefaultPlayerTemplate.addToCart()` (downstream template
  /// change) blocks locally when the viewer is not logged in. Defaults to
  /// `false` before [configure] has ever been called.
  static bool get requireLoginForAddToCart => _requireLoginForAddToCart;

  /// Test-only. Resets [requireLoginForAddToCart] back to its `false` default.
  /// Production code never calls this.
  @visibleForTesting
  static void resetRequireLoginForAddToCartForTesting() {
    _requireLoginForAddToCart = false;
  }

  // MARK: - shopId readback (flutter-live-now-pill-auto-shopid-turnkey-core, Dart-only)

  /// Read back the `shopId` last passed to [configure]
  /// (`flutter-live-now-pill-auto-shopid-turnkey-core`). Mirrors
  /// [enableDirectCloseButton]'s Dart-only-cache pattern — a pure,
  /// synchronous, side-effect-free value captured at [configure] call time,
  /// no method-channel round-trip. `null` before [configure] has ever been
  /// called.
  ///
  /// Unlike [enableDirectCloseButton] (a Dart-only host UI preference that is
  /// NEVER sent to native), the underlying `shopId` value here still IS
  /// forwarded to native on every [configure] call exactly as before — this
  /// getter is a parallel Dart-side echo of that same input, not a
  /// replacement for it. It reflects whatever [configure] was last called
  /// with even if that call subsequently threw `NOT_CONFIGURED` on an HMAC
  /// failure, since the cached value is just an echo of the caller's own
  /// input, not a claim that configuration succeeded.
  ///
  /// Lets a reference-ui drop-in surface (e.g. `LivebuyPlayerConfig`'s
  /// 「現正直播」pill) default to the configured shop instead of requiring
  /// the host to re-supply a value it already gave [configure].
  static String? get currentShopId => _currentShopId;

  /// Test-only. Resets [currentShopId] back to its `null` default.
  /// Production code never calls this.
  @visibleForTesting
  static void resetCurrentShopIdForTesting() {
    _currentShopId = null;
  }

  // MARK: - Conversion attribution (opt-in, conversion-attribution-context)

  /// Capture a Meta-ad deep link so the native SDK can derive `fbc` (the
  /// ad-click id). Pass the launch / app-link URL; the SDK extracts `fbclid`,
  /// formats `fb.1.<ms>.<fbclid>` and persists it. No-op when conversion
  /// attribution is disabled or the URL carries no `fbclid` (an absent `fbclid`
  /// does NOT overwrite an existing `fbc`). The SDK does not intercept deep
  /// links — only the host receives them.
  static Future<void> captureAdClick(String url) {
    return _channel.invokeMethod('captureAdClick', {'url': url});
  }

  /// Feed an already-extracted `fbclid` directly (host parsed the deep link
  /// itself). Persists a formatted `fbc`. No-op when disabled or blank.
  static Future<void> setFbclid(String fbclid) {
    return _channel.invokeMethod('setFbclid', {'fbclid': fbclid});
  }

  /// Set (or clear, with `null`) the `referer` source-page string injected into
  /// requests. In-memory; update per page. No-op when disabled.
  static Future<void> setReferer(String? referer) {
    return _channel.invokeMethod('setReferer', {'referer': referer});
  }

  /// Erase attribution identifiers (`fbc` / `referer` / `fbp`) for a host
  /// privacy / erasure request. A still-enabled subsystem mints a fresh `fbp`
  /// on next need.
  static Future<void> clearAttributionContext() {
    return _channel.invokeMethod('clearAttributionContext');
  }

  // MARK: - Stat reporting (opt-in, sdk-stat-reporting / flutter-stat-reporting-core)

  /// Erase the persisted SDK-native `/stat` state (the `video_people` per-day
  /// dedupe set + in-memory retention) for a host privacy / erasure request,
  /// mirroring [clearAttributionContext]. The `/stat` subsystem lives entirely
  /// natively in the wrapped iOS/Android SDK; this is a thin forwarding call
  /// (native routes to iOS `Livebuy.clearStatContext()` / Android
  /// `LivebuySDK.clearStatContext()`). Dart holds no `/stat` state of its own.
  static Future<void> clearStatContext() {
    return _channel.invokeMethod('clearStatContext');
  }

  /// Read the current `fbc` (Option C: hosts running their own Facebook SDK can
  /// forward it). Resolves `null` when disabled or no ad click captured.
  static Future<String?> currentFbc() {
    return _channel.invokeMethod<String?>('currentFbc');
  }

  /// Read the current `fbp` (Option C). Mints one on first read when enabled.
  /// Resolves `null` when conversion attribution is disabled.
  static Future<String?> currentFbp() {
    return _channel.invokeMethod<String?>('currentFbp');
  }

  // MARK: - Power profile (power-profile-adaptation, Flutter parity 第 6 支)

  /// Read the current thermal power-profile tier (`power-profile-adaptation`).
  /// Late subscribers (e.g. reference-ui animation throttling) can pull the
  /// current tier here; the `POWER_PROFILE_CHANGED` event pushes changes.
  ///
  /// Resolves **non-null**: the native getter returns [LBPowerProfile.full]
  /// (wire `"full"`) when power-profile adaptation is disabled, the subsystem
  /// is dormant, or the platform lacks thermal APIs (Android API<29), and
  /// [LBPowerProfile.fromWireName] maps any null / unknown wire value to
  /// [LBPowerProfile.full] as well. The subsystem lives entirely natively;
  /// this is a thin forwarding query, mirroring [currentFbc].
  static Future<LBPowerProfile> currentPowerProfile() async {
    final wire = await _channel.invokeMethod<String>('currentPowerProfile');
    return LBPowerProfile.fromWireName(wire);
  }

  /// Read-only auth-state query (auth-bind-session-ergonomics). Resolves `true`
  /// when a login session token is present (anchored on the token set by [login]
  /// / [bindSession]), `false` otherwise. [clearUser] flips it back to `false`;
  /// [setUser] / [setGuestNickname] do NOT change it (naming yourself as a guest
  /// is not authenticating). Use this for host re-bridge or login-gate gating
  /// instead of mirroring a host-side flag. The native side always returns a
  /// non-null bool; `?? false` guards only a channel-null edge.
  static Future<bool> isLoggedIn() async {
    return (await _channel.invokeMethod<bool>('isLoggedIn')) ?? false;
  }

  // MARK: - sdk-config (add-sdk-config-transport, task 4.4)

  /// Read the current merchant-configured SDKConfig snapshot. Returns the
  /// in-memory value (cache hit / server response / fallback default).
  ///
  /// Throws [PlatformException] with code `NOT_CONFIGURED` if [configure]
  /// has not yet completed.
  ///
  /// Cache is owned by the native side — Dart receives a read-only snapshot.
  static Future<SDKConfig> getSdkConfig() async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>('getSdkConfig');
    return SDKConfig.fromMap(raw ?? const {});
  }

  /// Force a fresh `/sdk/config` fetch.
  ///
  /// Per `sdk-config/spec.md`:
  /// - Success + value differs → emits `SDK_CONFIG_REFRESHED` (source: `'refresh'`).
  /// - Success + value same → no event.
  /// - Failure → emits `SDK_CONFIG_LOAD_FAILED` (source: `'refresh'`),
  ///   preserves prior value (no fallback downgrade).
  ///
  /// Concurrent calls de-dup with any in-flight cold-start background refresh.
  static Future<void> refreshConfig() async {
    await _channel.invokeMethod('refreshConfig');
  }

  // MARK: - Reverse-notification APIs (Task 5.9 / 5.12)

  /// Notify the SDK that the host App user has logged in or switched accounts.
  /// Does NOT auto-replay any action blocked by `AUTH_REQUIRED`; call [retryPendingAction] explicitly.
  /// Must be called after [configure].
  static Future<void> setUser(LBUser user) {
    return _channel.invokeMethod('setUser', user.toMap());
  }

  /// Notify the SDK that the host App user has logged out.
  /// Reverts to Guest identity and clears any pending `AUTH_REQUIRED` action (native and Dart registries).
  static Future<void> clearUser() {
    _pendingRetries.clear(); // Dart registry cleared alongside native's.
    return _channel.invokeMethod('clearUser');
  }

  /// Call when the host returns to the player after handling an intercepted
  /// `PRODUCT_CLICK` / `AUTH_REQUIRED` / `INFO_CUSTOMER_SERVICE` with
  /// [LBConfigOptions.autoPipOnIntercept] set to `true`. Acts on the player
  /// whose auto-PiP that interception most recently triggered: leaves PiP if it
  /// is running, or resumes playback if the auto-PiP fallback paused it. A
  /// pause the viewer made is never resumed. No-op when no interception
  /// triggered auto-PiP or that player has been released. Forwards to native
  /// iOS `Livebuy.resumeAfterIntercept()` / Android
  /// `LivebuySDK.resumeAfterIntercept()` (core 4.33.0+).
  /// (resume-after-intercept-flutter-core)
  static Future<void> resumeAfterIntercept() {
    return _channel.invokeMethod('resumeAfterIntercept');
  }

  /// Set the GUEST's LIVE-comment display name. Unlike [setUser] this is NOT a
  /// login: identity stays Guest (no `AUTH_REQUIRED` replay, `isGuest` stays
  /// true), it only sets the nickname shown on the user's own LIVE comments.
  /// Use this — not [setUser] — when a guest picks a nickname (設名 ≠ 登入).
  static Future<void> setGuestNickname(String name) {
    return _channel.invokeMethod('setGuestNickname', {'name': name});
  }

  /// Switch the SDK display language at runtime. Overrides [LBConfigOptions.lang]
  /// and the API-returned `lang`. Unsupported values are ignored with a warning.
  ///
  /// `i18n-language-source-flutter-core`: once the native call settles
  /// (success or failure) the Dart cache [currentLanguage] is re-read from
  /// native (no optimistic update — native may reject the value).
  static Future<void> setLanguage(LBLocaleCode lang) async {
    try {
      await _channel.invokeMethod('setLanguage', {'lang': lang.code});
    } finally {
      _refreshLanguageCache();
    }
  }

  // MARK: - Current language (i18n-language-source-flutter-core)

  static LBLanguageCache _languageCache = _newLanguageCache();
  static bool _languageCacheStarted = false;

  static LBLanguageCache _newLanguageCache() =>
      LBLanguageCache(() => _channel.invokeMethod<Object?>('getLanguage'));

  /// First touch of the language API (Dart has no "module load" hook): issue
  /// one native read so [currentLanguage] converges even if neither
  /// [configure] nor [setLanguage] is ever called by this isolate.
  static void _startLanguageCache() {
    if (_languageCacheStarted) return;
    _languageCacheStarted = true;
    _languageCache.refreshSilently();
  }

  /// Backfill after [configure] / [setLanguage]: one native read, which also
  /// counts as the first touch (no second read from [_startLanguageCache]).
  static void _refreshLanguageCache() {
    _languageCacheStarted = true;
    _languageCache.refreshSilently();
  }

  /// Async read of the native core's current language
  /// (`i18n-language-source-flutter-core`): iOS `Livebuy.currentLanguage` /
  /// Android `LivebuySDK.currentLanguage`, via method channel `getLanguage`.
  /// Always one of the 5 supported codes (any other native value completes
  /// with a [FormatException]). Priority (decided natively): `configure(lang)`
  /// / [setLanguage] > device system language (when it maps to a supported
  /// code) > API `lang` > `en`. Safe before [configure]. Also refreshes the
  /// synchronous [currentLanguage] cache, unless a newer `LANGUAGE_CHANGED`
  /// event or a newer read superseded this one — the returned value is still
  /// the native value.
  static Future<LBLocaleCode> getLanguage() {
    _languageCacheStarted = true;
    return _languageCache.refresh();
  }

  /// Synchronous snapshot of the current language
  /// (`i18n-language-source-flutter-core`). [LBLocaleCode.en] (the native
  /// fallback, `i18n-fallback-en-flutter-core`) until the first native read
  /// lands; then kept up to date by native reads (first
  /// touch of [currentLanguage] / [languageChanges], after [configure], after
  /// [setLanguage], every [getLanguage]) and by every `LANGUAGE_CHANGED` event
  /// (`params.to`). Intended for build-time reads by reference-ui string
  /// tables.
  ///
  /// Caveat: language changes that originate natively (API `lang`, Android
  /// runtime system-language change) reach Dart via `LANGUAGE_CHANGED`, which
  /// the native bridge forwards only while a listener is installed
  /// ([setListener], or a drop-in container that calls it); call
  /// [getLanguage] to force a re-read.
  static LBLocaleCode get currentLanguage {
    _startLanguageCache();
    return _languageCache.current;
  }

  /// Broadcast stream of [currentLanguage] changes
  /// (`i18n-language-source-flutter-core`). Emits the new code only when the
  /// cached value actually changes (same value → no emission); does not
  /// replay the current value, so pair it with [currentLanguage], e.g.
  /// `StreamBuilder(stream: LivebuySDK.languageChanges, initialData:
  /// LivebuySDK.currentLanguage, ...)`. Supports any number of subscribers;
  /// cancel the [StreamSubscription] to unsubscribe. Independent of
  /// [setListener] — subscribing never replaces the host's listener.
  static Stream<LBLocaleCode> get languageChanges {
    _startLanguageCache();
    return _languageCache.changes;
  }

  /// Test-only: drop the language cache back to its initial state
  /// (`en`, not started, fresh stream).
  @visibleForTesting
  static void resetLanguageCacheForTesting() {
    _languageCache = _newLanguageCache();
    _languageCacheStarted = false;
  }

  /// Report a completed order to attribute it to an SDK-assisted add-to-cart.
  /// Same [orderId] within 24 h is deduplicated. Empty [sdkTrackCodes] *and*
  /// empty [items] is treated as a `client_misuse` no-op.
  static Future<void> notifyCheckoutCompleted({
    required String orderId,
    required List<String> sdkTrackCodes,
    List<LBCheckoutItem>? items,
  }) {
    return _channel.invokeMethod('notifyCheckoutCompleted', {
      'orderId': orderId,
      'sdkTrackCodes': sdkTrackCodes,
      'items': items?.map((i) => i.toMap()).toList(),
    });
  }

  /// Force-upload all pending offline events immediately, bypassing the backoff
  /// schedule. Returns once flushing completes or 5 seconds have elapsed.
  /// Concurrent callers receive equivalent results — the underlying flush is
  /// shared between them.
  static Future<LBFlushResult> flushPendingEvents() async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>('flushPendingEvents');
    return LBFlushResult.fromMap(raw ?? const {});
  }

  // MARK: - fetchLatestLive

  /// Query whether a live broadcast is currently in progress for widget [id].
  ///
  /// [id] is required; [ty] is OPTIONAL and OMITTED by default — `fetchLatestLive(id)`
  /// sends no `ty` so the backend returns the current `live_status == 1` live. Pass
  /// [ty] only for specific other needs. Returns the live item when one exists, or
  /// `null` when `data.video` is null. Throws [PlatformException] with code
  /// `NOT_CONFIGURED` if [configure] has not yet completed.
  static Future<LBVideoItem?> fetchLatestLive(String id, {String? ty}) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'fetchLatestLive',
      {'id': id, if (ty != null) 'ty': ty},
    );
    if (raw == null) return null;
    return LBVideoItem.fromMap(raw);
  }

  // MARK: - fetchWidget (fetch-widget-content)

  /// Headless one-shot fetch of widget content (`POST /sdk/widget`, carousel /
  /// grid page) for the drop-in widget container — without instantiating the
  /// native widget view. Mirrors the [fetchLatestLive] one-shot precedent.
  ///
  /// [shopId] is required; [page] is the 1-based page number (default `1`).
  /// Resolves with the raw snake_case wire `Map`: `videos` (a list of camelCase
  /// `LBVideoItem` maps), `current_page` / `last_page` (Int), the web-embed
  /// colors `widget_color` (Int) and `widget_bgcolor` (String; ABSENT when the
  /// backend omits it), plus `product_card` (String; the carousel card's
  /// product-card display mode `below` / `inside` / `hidden`).
  ///
  /// `product_card` is ABSENT from the map when the backend did not send it (the
  /// linetv branch does not). The SDK deliberately does NOT substitute the backend
  /// default `"inside"` anywhere along the bridge — "backend did not send it" and
  /// "backend explicitly sent `inside`" are two different facts, so a host reading
  /// `map['product_card']` gets `null` for the former and `"inside"` for the latter.
  /// Applying a default is the UI layer's job (widget-product-card-bridge-flutter).
  ///
  /// Because Flutter's `DefaultWidgetContent.handleWidgetSnapshot`
  /// itself reads the snake_case wire, the returned map can be fed DIRECTLY to
  /// `DefaultWidgetTemplate.handleWidgetSnapshot` (no intermediate decode — unlike
  /// RN's `decodeWidgetSnapshot`). Raw passthrough — the SDK does NOT interpret the
  /// colors. Throws [PlatformException] (`NOT_CONFIGURED`) before [configure].
  static Future<Map<String, Object?>> fetchWidget(String shopId, {int page = 1}) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'fetchWidget',
      {'id': shopId, 'page': page},
    );
    return raw == null ? <String, Object?>{} : Map<String, Object?>.from(raw);
  }

  // MARK: - login (login-session-token-core)

  /// Log in a member to obtain a login session token (login-session-token-core).
  ///
  /// [memberId] is required; [memberName] optional. No token is sent on the
  /// request; the resulting session token is stored natively (Dart never sees
  /// the raw token). Throws a [PlatformException] (native `LB_ERROR`) on a
  /// login failure (inner `code != 200`). [clearUser] clears the token;
  /// [setUser] does NOT.
  static Future<void> login(String memberId, {String? memberName}) {
    return _channel.invokeMethod('login', {
      'memberId': memberId,
      'memberName': memberName,
    });
  }

  // MARK: - bindSession / isLoggedIn (auth-bind-session-ergonomics)

  /// One-line member login (auth-bind-session-ergonomics). The THIRD identity
  /// entry point alongside [login] + [setUser] — it logs in AND sets the member
  /// identity in a single call, so an authenticated member never lingers as
  /// `Guest_XXXX` in chat from a forgotten [setUser]. Identity is set ONLY when
  /// login succeeds; on failure it throws a [PlatformException] (native
  /// `LB_ERROR`) and leaves no identity (no half-bound state). When [memberName]
  /// is omitted the native side falls back to the guest display name (never a
  /// blank name). To switch accounts call [clearUser] first. [memberId] is
  /// required; [memberName] / [avatarUrl] optional. The session token is stored
  /// natively (Dart never sees the raw token); [clearUser] clears it, [setUser]
  /// does NOT.
  static Future<void> bindSession(String memberId,
      {String? memberName, String? avatarUrl}) {
    return _channel.invokeMethod('bindSession', {
      'memberId': memberId,
      'memberName': memberName,
      'avatarUrl': avatarUrl,
    });
  }

  /// Read-only companion to [isLoggedIn] (bind-session-transition-idempotent
  /// -flutter-core): the `externalUserId` currently bound via [login] /
  /// [bindSession], or `null` when unbound / after [clearUser]. `bindSession`'s
  /// idempotent-same-member / auto-switch-account transition semantics are
  /// owned entirely by the native side (iOS `Livebuy.bindSession` / Android
  /// `LivebuySDK.bindSession`) — this is a thin forwarding query, no logic here.
  static Future<String?> boundMemberId() {
    return _channel.invokeMethod<String?>('boundMemberId');
  }

  // MARK: - addToCart (cart-add-tier2-unify, 統一加購流程)

  /// Unified Tier 2 add-to-cart (cart-add-tier2-unify). The native SDK calls
  /// `POST /sdk/video/addcart` and, on success, dispatches `CART_ADD_REQUEST` as a
  /// notification (no reply) carrying `buy_no` / `track` / `sdk_track_code` /
  /// `video_id` so the host adds the item to its own cart and (best-effort) reports
  /// the cart token via [reportCartTrack]. Resolves with the result.
  ///
  /// Error mapping: a 30s 重複加購 dedupe-hit throws [LBErrorCartAddDeduplicated]
  /// (host treats it as「已加入購物車」). An empty-`buy_no` popup-login boundary throws
  /// [LBErrorServer] with `code == 401` (needs-login). Other numeric codes map to
  /// [LBErrorServer]; non-numeric PlatformExceptions are rethrown unchanged.
  ///
  /// backend-error-code-flutter-core: when the native bridge puts
  /// `{'backend_error_code': '<code>'}` in the PlatformException `details`, the
  /// thrown [LBErrorServer.backendErrorCode] carries it (e.g. `spec_required` /
  /// `goods_not_found` / `goods_unavailable` / `out_of_stock` /
  /// `cart_add_failed` / `purchase_limit_exceeded`). The plugin's native bridge
  /// forwards it from `2.12.1` (native core `4.30.0`,
  /// flutter-bridge-forward-backend-error-code-and-replay-raw-core); it is
  /// `null` when the backend response had no `error_code`.
  static Future<LBCartResult> addToCart(LBAddToCartOptions options) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'addToCart',
        options.toMap(),
      );
      return LBCartResult.fromMap(raw ?? const {});
    } on PlatformException catch (e) {
      // cart-add-tier2-unify: a 30s 重複加購 dedupe-hit reports code
      // `cart_add_deduplicated` → typed [LBErrorCartAddDeduplicated] (host treats it
      // as「已加入購物車」). A core serverError reports code = String(innerCode) (e.g.
      // "401" for an empty buy_no) → [LBErrorServer] so the requester can branch
      // needs-login (401) vs a genuine failure. Non-numeric codes (LB_ERROR /
      // NOT_CONFIGURED) keep the raw PlatformException.
      if (e.code == 'cart_add_deduplicated') {
        throw const LBErrorCartAddDeduplicated();
      }
      final code = int.tryParse(e.code);
      if (code != null) {
        throw LBErrorServer(code, e.message ?? '',
            backendErrorCode: backendErrorCodeFromDetails(e.details));
      }
      rethrow;
    }
  }

  // MARK: - Flash-sale bid (live-bid-flutter-core)

  /// Place a flash-sale bid (搶購場下標, live-bid-flutter-core; parity iOS
  /// `Livebuy.placeBid(videoId:goodsId:specificationId:num:)` / Android
  /// `LivebuySDK.placeBid(videoId, goodsId, specificationId, num)`). The native core
  /// calls `POST /sdk/video/bid` and resolves with [LBBidResult]. Pass
  /// [specificationId] only for a product with named specifications (omitted →
  /// no `specification_id` is sent). It does not call addcart, does not use the
  /// 30 s add-to-cart dedupe window and sends no `goods_cart` stat.
  ///
  /// Behaviour (all in the native core; Dart only forwards):
  /// - **Login required.** A guest call sends no request: the native core
  ///   dispatches `AUTH_REQUIRED` (`trigger_action: 'bid_place'`, `video_id`,
  ///   `retry_token`) and this throws [LBErrorServer] with `code == 401`. After
  ///   the viewer logs in, [retryPendingAction] with that token re-places the bid.
  /// - **In-flight dedupe.** While a bid for the same `(videoId, goodsId,
  ///   specificationId)` is still pending, a second call throws
  ///   [LBErrorCartAddDeduplicated] without sending a request.
  /// - Backend failure → [LBErrorServer] whose [LBError.backendErrorCode] carries
  ///   the raw backend `error_code` (e.g. `out_of_stock`,
  ///   `purchase_limit_exceeded`) when the backend sent one. Non-numeric native
  ///   errors (`LB_ERROR`, e.g. not configured) are rethrown as the raw
  ///   [PlatformException].
  ///
  /// Once the request was sent, the native core also dispatches the notification
  /// event [LBEvent.bidPlaceResult] (`BID_PLACE_RESULT`) — for this call and for
  /// the bids the core places itself when a viewer's chat message matches a
  /// product's `saleKeyword` + quantity (e.g. `A紅+2`). Its params reach your
  /// [LBEventListener] unchanged (no typed model, read the raw map):
  ///
  /// | key | type | when |
  /// |---|---|---|
  /// | `status` | String | always: `placed` (success) or `failed` |
  /// | `video_id` | String | always |
  /// | `product_id` | String | always |
  /// | `specification_id` | String | always (`''` when there is no specification) |
  /// | `num` | int | always |
  /// | `is_keyword` | bool | always (`true` for a chat-keyword bid) |
  /// | `buying_id` | String | `placed` only |
  /// | `backend_error_code` | String | `failed`, when the backend sent one |
  /// | `limit_num` / `buying_num` | int | `failed` with `purchase_limit_exceeded` |
  ///
  /// Keys without a value are omitted. No `BID_PLACE_RESULT` is dispatched when no
  /// request was sent (guest, in-flight dedupe, SDK not configured).
  ///
  /// After the shop marks a win, the native Player orders it automatically and
  /// dispatches `CART_ADD_REQUEST` (`cart_origin: 'bid_won'`, see
  /// [LBCartAddRequest.cartOrigin]) followed by [LBEvent.bidWon] (`BID_WON`) —
  /// see [confirmBidWin] for its params.
  static Future<LBBidResult> placeBid({
    required String videoId,
    required int goodsId,
    int? specificationId,
    required int num,
  }) async {
    final args = <String, Object?>{
      'videoId': videoId,
      'goodsId': goodsId,
      'num': num,
    };
    if (specificationId != null) args['specificationId'] = specificationId;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('placeBid', args);
      return LBBidResult.fromMap(raw ?? const {});
    } on PlatformException catch (e) {
      throw _typedBidError(e);
    }
  }

  /// Confirm flash-sale wins after the viewer has seen them (得標確認,
  /// live-bid-flutter-core; parity iOS `Livebuy.confirmBidWin(videoId:buyingIds:)`
  /// / Android `LivebuySDK.confirmBidWin(videoId, buyingIds)`). The native core
  /// calls `POST /sdk/video/bidconfirm`, which only marks the records as read
  /// (the back office then stops the LINE / Telegram unread reminders). It
  /// dispatches no event. Wins with `shop_cart_synced == true` (168money /
  /// 直播管家) are already confirmed by the native core right after ordering
  /// (bid-won-auto-confirm-synced-core); calling it again is harmless (the
  /// backend answers success for confirmed records). For `false` (168+EC) the
  /// host still calls it after the viewer acknowledges the win.
  ///
  /// Call it only after `BID_WON` arrived (the SDK has ordered the win already);
  /// confirming first makes the order step fail for 168+EC shops. `BID_WON`'s
  /// `buying_id` is a String — pass it as is: [buyingIds] accepts `int` and
  /// numeric `String` values (live-bid-parity-align-flutter-core, parity with the
  /// iOS / Android String overloads). Other values, and strings that are not a
  /// plain integer, are skipped; when nothing is left no request is sent and `[]`
  /// is returned.
  ///
  /// Resolves with one [LBBidConfirmItem] per backend item (same order); a
  /// per-item failure (e.g. `bid_not_found`) does not throw. A guest call sends
  /// no request and throws [LBErrorServer] `code == 401` (no `AUTH_REQUIRED`).
  /// A failed request throws [LBErrorServer] (with [LBError.backendErrorCode]
  /// when the backend sent one) or the raw [PlatformException] for non-numeric
  /// native errors.
  ///
  /// `BID_WON` params (notification event, reaches your [LBEventListener]
  /// unchanged; no typed model):
  ///
  /// | key | type | when |
  /// |---|---|---|
  /// | `status` | String | always: `ordered` or `failed` |
  /// | `video_id` / `buying_id` / `product_id` / `name` | String | always |
  /// | `specification_id` | String | always (`''` when there is no specification) |
  /// | `num` | int | always |
  /// | `shop_cart_synced` | bool | `ordered` only |
  /// | `buy_no` | String | `ordered`, when the order number is not empty |
  /// | `backend_error_code` | String | `failed`, when there is one |
  ///
  /// An `ordered` `BID_WON` always follows its `CART_ADD_REQUEST`
  /// (`cart_origin: 'bid_won'`); a `failed` one has no `CART_ADD_REQUEST`. Each
  /// `buying_id` is reported once per video.
  static Future<List<LBBidConfirmItem>> confirmBidWin(
    String videoId,
    List<Object> buyingIds,
  ) async {
    final ids = normalizeBuyingIds(buyingIds);
    if (ids.isEmpty) return const [];
    try {
      final raw = await _channel.invokeListMethod<Object?>('confirmBidWin', {
        'videoId': videoId,
        'buyingIds': ids,
      });
      return (raw ?? const [])
          .whereType<Map>()
          .map((e) => LBBidConfirmItem.fromMap(Map<Object?, Object?>.from(e)))
          .toList();
    } on PlatformException catch (e) {
      throw _typedBidError(e);
    }
  }

  /// `int` values kept; `String` values kept only when they are a plain integer
  /// (`^[+-]?\d+$`); everything else skipped. Order preserved.
  @visibleForTesting
  static List<int> normalizeBuyingIds(List<Object> buyingIds) {
    final out = <int>[];
    for (final id in buyingIds) {
      if (id is int) {
        out.add(id);
      } else if (id is String && RegExp(r'^[+-]?\d+$').hasMatch(id)) {
        final parsed = int.tryParse(id);
        if (parsed != null) out.add(parsed);
      }
    }
    return out;
  }

  /// Same mapping as [addToCart]: `cart_add_deduplicated` →
  /// [LBErrorCartAddDeduplicated]; a numeric code → [LBErrorServer] (with the
  /// `backend_error_code` from `details`); anything else stays the raw
  /// [PlatformException].
  static Object _typedBidError(PlatformException e) {
    if (e.code == 'cart_add_deduplicated') return const LBErrorCartAddDeduplicated();
    final code = int.tryParse(e.code);
    if (code != null) {
      return LBErrorServer(code, e.message ?? '',
          backendErrorCode: backendErrorCodeFromDetails(e.details));
    }
    return e;
  }

  // MARK: - Comment moderation (sdk-comment-moderation-flutter-core)

  /// Report a chat comment (檢舉留言, sdk-comment-moderation-flutter-core; parity
  /// iOS `Livebuy.reportComment(videoId:commentId:reason:note:)` / Android
  /// `LivebuySDK.reportComment`). The native core calls
  /// `POST /sdk/video/comment/report`; Dart only forwards.
  ///
  /// [commentId] is the comment's id as a `String` ([LBComment.id]). [reason]
  /// is one of [LBModerationReportReason.id] (1..5) — Dart does **not** check
  /// the range: the native core is the single source and fails locally with
  /// [LBErrorServer] `code == 400` (no request sent) when it is out of range.
  /// [note] is optional; when `null` the key is not sent (the core truncates
  /// to 200 chars and drops an empty one).
  ///
  /// Errors reuse the existing mapping, no new error type: a numeric native
  /// code → [LBErrorServer] whose [LBError.backendErrorCode] carries the raw
  /// backend `error_code` (`comment_not_found` / `report_not_allowed`). A rate
  /// limit (`backendErrorCode == 'rate_limited'`) and a missing `configure()`
  /// stay the raw [PlatformException] (code `LB_ERROR` / `NOT_CONFIGURED`; read
  /// `details['backend_error_code']`). Guests may call it (the core sends
  /// `guest_id`).
  static Future<void> reportComment({
    required String videoId,
    required String commentId,
    required int reason,
    String? note,
  }) async {
    final args = <String, Object?>{
      'videoId': videoId,
      'commentId': commentId,
      'reason': reason,
    };
    if (note != null) args['note'] = note;
    try {
      await _channel.invokeMethod<void>('reportComment', args);
    } on PlatformException catch (e) {
      throw _typedModerationError(e);
    }
  }

  /// Block the author of a comment (封鎖留言作者, parity iOS
  /// `Livebuy.blockUser(videoId:commentId:)` / Android `LivebuySDK.blockUser`;
  /// `POST /sdk/user/block`). Only affects the viewer's own screen; the author
  /// is resolved by the server from the comment. Resolves with [LBBlockResult]
  /// (hide comments whose [LBComment.author] is in `authors`). Errors as
  /// [reportComment] (`block_not_allowed` / `comment_not_found`).
  static Future<LBBlockResult> blockUser({
    required String videoId,
    required String commentId,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'blockUser',
        {'videoId': videoId, 'commentId': commentId},
      );
      return LBBlockResult.fromMap(raw ?? const {});
    } on PlatformException catch (e) {
      throw _typedModerationError(e);
    }
  }

  /// Undo a block (解除封鎖, parity iOS `Livebuy.unblockUser(blockId:)` /
  /// Android `LivebuySDK.unblockUser`; `POST /sdk/user/unblock`). [blockId] is
  /// [LBBlockResult.blockId] / [LBBlockedUser.blockId]. A missing, already
  /// undone or someone else's block → [LBErrorServer] with
  /// `backendErrorCode == 'block_not_found'`.
  static Future<void> unblockUser(String blockId) async {
    try {
      await _channel.invokeMethod<void>('unblockUser', {'blockId': blockId});
    } on PlatformException catch (e) {
      throw _typedModerationError(e);
    }
  }

  /// The viewer's block list for a shop (封鎖名單, parity iOS
  /// `Livebuy.fetchBlockedUsers(shopId:)` / Android
  /// `LivebuySDK.fetchBlockedUsers`; `POST /sdk/user/blocks`, newest first, up
  /// to 500). An empty list resolves `[]`; a malformed entry is skipped.
  static Future<List<LBBlockedUser>> fetchBlockedUsers(String shopId) async {
    try {
      final raw = await _channel.invokeMethod<List<Object?>>(
        'fetchBlockedUsers',
        {'shopId': shopId},
      );
      return lbBlockedUsersFromList(raw);
    } on PlatformException catch (e) {
      throw _typedModerationError(e);
    }
  }

  // MARK: - Moderation terms acceptance (moderation-terms-persistence-flutter-core)

  /// Whether the viewer already accepted the comment report / block terms
  /// (條款同意, device-level, parity iOS `UserDefaultsModerationTermsStore` /
  /// Android `SharedPrefsModerationTermsStore`; same storage key
  /// `lb_moderation_terms_accepted`, so Flutter and the native view-models read
  /// the same value). The value lives only on the device (no backend call).
  ///
  /// Device preference: does **not** require [configure] (never fails with
  /// `NOT_CONFIGURED`) and [clearUser] does **not** clear it. Resolves `true`
  /// only when the native side answers exactly `true`; anything else (`false`,
  /// `null`, a non-bool) resolves `false`.
  static Future<bool> getModerationTermsAccepted() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('getModerationTermsAccepted');
      return raw == true;
    } on PlatformException catch (e) {
      throw _typedModerationError(e);
    }
  }

  /// Persist the terms acceptance on the device (see
  /// [getModerationTermsAccepted]). Pass `false` to clear it (tests / privacy
  /// reset). Rejects (same mapping as the moderation calls) if the native
  /// store could not be written.
  static Future<void> setModerationTermsAccepted(bool accepted) async {
    try {
      await _channel.invokeMethod<void>(
          'setModerationTermsAccepted', {'accepted': accepted});
    } on PlatformException catch (e) {
      throw _typedModerationError(e);
    }
  }

  // MARK: - Own author key query (comment-own-author-key-flutter-core)

  /// Whether [author] (a comment's `author` key) belongs to the viewer, i.e. was
  /// recorded by the native core when this process posted a comment successfully
  /// (parity iOS `Livebuy.isOwnAuthorKey(_:)` / Android
  /// `LivebuySDK.isOwnAuthorKey`; RN `LivebuySDK.isOwnAuthorKey`). The native core
  /// keeps the keys in memory only and [clearUser] empties them; Dart stores nothing.
  ///
  /// `null` / empty / whitespace-only resolves `false` without crossing the
  /// channel; any other string is forwarded as-is (the native side trims).
  /// Resolves `true` only when the native side answers exactly `true`. This is a
  /// per-row UI query, so it never throws: a missing native method
  /// ([MissingPluginException], older native plugin), [PlatformException], any
  /// other error or a non-bool reply resolves `false` (same as before the
  /// feature). Does not require [configure].
  static Future<bool> isOwnAuthorKey(String? author) async {
    if (author == null || author.trim().isEmpty) return false;
    try {
      final raw = await _channel.invokeMethod<Object?>('isOwnAuthorKey', {'author': author});
      return raw == true;
    } catch (_) {
      return false;
    }
  }

  /// Shared error mapping of the four moderation calls (no new error type): a
  /// numeric native code → [LBErrorServer] (with the `backend_error_code` from
  /// `details`); anything else (`LB_ERROR` incl. rate limit, `NOT_CONFIGURED`)
  /// stays the raw [PlatformException].
  static Object _typedModerationError(PlatformException e) {
    final code = int.tryParse(e.code);
    if (code != null) {
      return LBErrorServer(code, e.message ?? '',
          backendErrorCode: backendErrorCodeFromDetails(e.details));
    }
    return e;
  }

  /// Report a cart token for a `track.mode == 'token'` platform (addcart-track ④,
  /// `POST /sdk/video/addcart/track`). Call BEFORE checkout when an
  /// [LBCartResult.track] (or CART_ADD_REQUEST `track`) carries `mode == 'token'`;
  /// `trackId` is the host's own cart token, `buyNo` the prior add-to-cart result's
  /// buy_no. Conditional token (logged in → injected; guest → omitted). Delegates to
  /// native `reportCartTrack` (no Dart-built HTTP).
  static Future<void> reportCartTrack(
    String shopId,
    String buyNo,
    String trackId,
  ) {
    return _channel.invokeMethod('reportCartTrack', {
      'shopId': shopId,
      'buyNo': buyNo,
      'trackId': trackId,
    });
  }

  // MARK: - pending retry (flutter-auth-required-pending-action-retry-core,
  //         flutter-dispatch-auth-required-dart-pending-retry-core)

  /// Dart-side pending-retry registry. Holds Dart closures registered via
  /// [registerPendingRetry]; native tokens (from a natively dispatched
  /// `AUTH_REQUIRED`) never live here — Dart cannot register native closures.
  static final Map<String, void Function()> _pendingRetries = {};
  static int _pendingRetrySeq = 0;

  /// Build an opaque Dart-side retry token. Prefix `dart-` guarantees no
  /// collision with native tokens. Pure — exposed for tests.
  @visibleForTesting
  static String buildDartRetryToken(int seq, int nonce) =>
      'dart-$seq-${nonce.toRadixString(36)}';

  /// Register a Dart [action] to be re-run by [retryPendingAction] after the
  /// user logs in. Returns an opaque `dart-` token to fold into
  /// [dispatchAuthRequired]'s `retryToken`. One-shot; cleared by [clearUser];
  /// never auto-replayed by [setUser]. Serves only Dart closures (Flutter-side
  /// template / host) — native tokens cannot be registered from Dart.
  static String registerPendingRetry(void Function() action) {
    final token = buildDartRetryToken(
      ++_pendingRetrySeq,
      DateTime.now().microsecondsSinceEpoch,
    );
    _pendingRetries[token] = action;
    return token;
  }

  /// Test-only: empty the Dart registry and reset the counter.
  @visibleForTesting
  static void resetPendingRetriesForTesting() {
    _pendingRetries.clear();
    _pendingRetrySeq = 0;
  }

  /// Dispatch an `AUTH_REQUIRED` event through the native event pipeline
  /// (`dispatchAuthRequired`). Returns whether the host listener intercepted
  /// it. Only non-null fields are sent (a missing value omits the key).
  static Future<bool> dispatchAuthRequired(
    String triggerAction, {
    String? videoId,
    String? productId,
    String? retryToken,
    double? position,
  }) async {
    final ok = await _channel.invokeMethod<bool>('dispatchAuthRequired', {
      'triggerAction': triggerAction,
      if (videoId != null) 'videoId': videoId,
      if (productId != null) 'productId': productId,
      if (retryToken != null) 'retryToken': retryToken,
      if (position != null) 'position': position,
    });
    return ok ?? false;
  }

  /// Re-run the action parked under [token] (the `retry_token` param of an
  /// `AUTH_REQUIRED` event) — call after the user has logged in. One-shot;
  /// returns `false` for an unknown / already-consumed / discarded token. A
  /// token in the Dart registry runs its Dart closure (exceptions swallowed,
  /// still returns `true`) without touching native; otherwise the call falls
  /// through to native.
  static Future<bool> retryPendingAction(String token) async {
    final action = _pendingRetries.remove(token);
    if (action != null) {
      try {
        action();
      } catch (e) {
        debugPrint('[LivebuySDK] pending retry action threw: $e');
      }
      return true;
    }
    final ok = await _channel.invokeMethod<bool>('retryPendingAction', {
      'token': token,
    });
    return ok ?? false;
  }

  /// Drop the action parked under [token] without running it (user gave up
  /// logging in). A Dart-registry token is removed without native call;
  /// otherwise forwarded to native. Unknown token is a safe no-op.
  static Future<void> discardPendingAction(String token) async {
    if (_pendingRetries.remove(token) != null) return;
    await _channel.invokeMethod('discardPendingAction', {'token': token});
  }

  // MARK: - goods tracking (goods-await-notice-endpoints-core)

  /// Toggle restock-arrival tracking for a product (goods-await-notice §5.2,
  /// `POST /sdk/goods/await`). Login-required; [enabled] `true` tracks, `false`
  /// cancels. On success the native side dispatches `AWAIT_GOODS_CHANGED`.
  /// Independent of [setNoticeGoods] (separate backend row — not mutually
  /// exclusive). Throws `serverError(401)` when not logged in.
  static Future<void> setAwaitGoods(String goodsGpn, bool enabled) {
    return _channel.invokeMethod('setAwaitGoods', {
      'goodsGpn': goodsGpn,
      'enabled': enabled,
    });
  }

  /// Toggle restock-notice for a product (goods-await-notice §5.2,
  /// `POST /sdk/goods/notice`). Same wire/login contract as [setAwaitGoods];
  /// on success dispatches `NOTICE_GOODS_CHANGED`. Independent of [setAwaitGoods].
  static Future<void> setNoticeGoods(String goodsGpn, bool enabled) {
    return _channel.invokeMethod('setNoticeGoods', {
      'goodsGpn': goodsGpn,
      'enabled': enabled,
    });
  }

  // MARK: - setListener (Task 5.3)

  /// Install a single listener for every SDK event.
  ///
  /// Calling [setListener] a second time replaces the prior listener
  /// (matches iOS / Android native behaviour).
  static void setListener(LBEventListener? handler) {
    _listener = handler;
    _ensureMethodCallHandler();
    // Tell native to start dispatching (or stop).
    _channel.invokeMethod(handler != null ? 'registerListener' : 'unregisterListener');
  }

  // MARK: - Internal — native → Dart event dispatch

  static void _ensureMethodCallHandler() {
    if (_handlerInstalled) return;
    _channel.setMethodCallHandler(_onMethodCall);
    _handlerInstalled = true;
  }

  static Future<Object?> _onMethodCall(MethodCall call) async {
    if (call.method == 'requestAccessToken') {
      return serveAccessTokenRequest(_accessTokenProvider, call.arguments);
    }
    if (call.method != 'onSdkEvent') return null;
    final raw = call.arguments;
    final args = raw is Map ? raw.cast<Object?, Object?>() : null;
    // i18n-language-source-flutter-core: the language cache observes the event
    // in-line (before, and independently of, the host listener). It is NOT a
    // second listener — the host listener still receives the event exactly
    // once below, and its reply is unaffected.
    _observeLanguageChanged(args);

    final handler = _listener;
    if (handler == null) return LBEventReply.passthrough.toMap();
    if (args == null) return LBEventReply.passthrough.toMap();

    final eventName = args['eventName'] as String? ?? '';
    final params = ((args['params'] as Map?) ?? const {}).cast<String, Object?>();
    final shareMap = (args['shareContext'] as Map?)?.cast<Object?, Object?>();
    final share = shareMap == null
        ? null
        : LBShareContext(
            shareUrl: shareMap['defaultUrl'] as String? ?? '',
            title: shareMap['defaultTitle'] as String? ?? '',
          );

    try {
      final reply = await handler(LBSdkEvent(
        eventName: eventName, params: params, shareContext: share,
      ));
      final out = Map<String, Object?>.from(reply.toMap());
      // Round-trip share overrides back to native.
      if (share != null) {
        out['shareUrl'] = share.shareUrl;
        out['shareTitle'] = share.title;
      }
      return out;
    } catch (_) {
      // Listener exceptions are sandboxed: report passthrough so the SDK falls back to default UI.
      return LBEventReply.passthrough.toMap();
    }
  }

  /// Serve one native `requestAccessToken` call (`sdk-access-token-flutter-core`):
  /// decode the request, ask [provider], return the `{token, expiresAt}` map.
  /// Failures surface to native as a [PlatformException] (the native side turns
  /// it into a failed SDK call; it never falls back to HMAC).
  @visibleForTesting
  static Future<Map<String, Object?>> serveAccessTokenRequest(
    LBAccessTokenProvider? provider,
    Object? arguments,
  ) async {
    if (provider == null) {
      throw PlatformException(
        code: 'NO_ACCESS_TOKEN_PROVIDER',
        message: 'configure was not called with LBConfigOptions.accessToken',
      );
    }
    final map = arguments is Map ? arguments.cast<Object?, Object?>() : const <Object?, Object?>{};
    try {
      final token = await provider(LBAccessTokenRequest.fromMap(map));
      return token.toMap();
    } on PlatformException {
      rethrow;
    } catch (e) {
      throw PlatformException(code: 'ACCESS_TOKEN_PROVIDER_FAILED', message: e.toString());
    }
  }

  static void _observeLanguageChanged(Map<Object?, Object?>? args) {
    if (args == null || args['eventName'] != LBEvent.languageChanged) return;
    final params = args['params'];
    if (params is! Map) return;
    _languageCache.applyEvent(params['to']);
  }
}
