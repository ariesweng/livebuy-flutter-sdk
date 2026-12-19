package tv.livebuy.flutter

import android.app.Activity
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.Result
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import tv.livebuy.sdk.LivebuySDK
import tv.livebuy.sdk.core.LBEnvironment
import tv.livebuy.sdk.core.config.SDKConfig
import tv.livebuy.sdk.events.LBCartResultCallback
import tv.livebuy.sdk.events.LBEvent
import tv.livebuy.sdk.events.LBShareContext
import tv.livebuy.sdk.events.LivebuyEventListener
import tv.livebuy.sdk.models.LBCheckoutItem
import tv.livebuy.sdk.models.LBError
import tv.livebuy.sdk.models.LBFeaturedGood
import tv.livebuy.sdk.models.LBUser
import tv.livebuy.sdk.models.LBVideoItem

class LivebuyPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {

    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var appContext: Context
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pluginScope = CoroutineScope(Dispatchers.IO)

    // sdk-access-token-flutter-core: native → Dart token requests over `tv.livebuy/sdk`,
    // invoked on the main thread as Flutter requires.
    private val accessTokenRelay = AccessTokenRelay { method, arguments, reply ->
        mainHandler.post { methodChannel.invokeMethod(method, arguments, reply) }
    }

    // flutter-android-auto-pip-entry — the host Activity, needed so the player view can arm OS
    // auto-PiP + call PiPHelper.enterPiP. Unlike RN's ReactApplicationContext.currentActivity, a
    // Flutter FlutterPlugin does not natively hold an Activity; we track it via ActivityAware.
    // The player view factory reads it through the `{ currentActivity }` provider at view-create
    // time (a closure, not a snapshot) so a config-change-recreated Activity is always current.
    private var currentActivity: Activity? = null

    private companion object {
        private val SYNC_INTERCEPTOR_EVENTS = setOf(
            LBEvent.AUTH_REQUIRED,
            LBEvent.PRODUCT_CLICK,
            LBEvent.INFO_CUSTOMER_SERVICE,
            LBEvent.VIDEO_SHARE_REQUEST,
            // flutter-sync-interceptor-events-parity: mirror the native EventTypeRegistry (9 events).
            LBEvent.DISMISS_REQUEST,
            LBEvent.SERVICE_LINK_REQUEST,
            LBEvent.GUEST_NAME_EDIT_REQUEST,
            LBEvent.EVENT_JOIN_INTENT,
            LBEvent.AWARD_CLAIM_INTENT,
        )
    }

    // SDK → MethodChannel listener (installed on registerListener).
    private val sdkListener = object : LivebuyEventListener {
        override fun onEventTriggered(
            eventName: String,
            params: Map<String, Any>,
            cartCallback: LBCartResultCallback?,
            shareContext: LBShareContext?
        ): Boolean {
            val payload = mutableMapOf<String, Any?>(
                "eventName" to eventName,
                "params" to params,
            )
            if (shareContext != null) {
                payload["shareContext"] = mapOf(
                    "defaultUrl" to shareContext.shareUrl,
                    "defaultTitle" to shareContext.title,
                )
            }

            // MethodChannel.invokeMethod must run on the main thread.
            mainHandler.post {
                methodChannel.invokeMethod("onSdkEvent", payload, object : Result {
                    override fun success(result: Any?) {
                        val map = (result as? Map<*, *>) ?: return
                        handleListenerReply(eventName, map, cartCallback)
                    }

                    override fun error(code: String, message: String?, details: Any?) {
                        // Listener crashed in Dart — treat as no-op; SDK falls back to default UI.
                    }

                    override fun notImplemented() {
                        // Dart side has not installed onSdkEvent handler yet.
                    }
                })
            }

            // Cart return value is unused (SDK waits on cartCallback). Notifications ignore the return.
            // Sync interceptors: assume Dart handles since listener is registered. Cf. the same trade-off in the RN bridge.
            return SYNC_INTERCEPTOR_EVENTS.contains(eventName)
        }
    }

    private fun handleListenerReply(
        eventName: String,
        reply: Map<*, *>,
        cartCallback: LBCartResultCallback?
    ) {
        if (cartCallback != null) {
            val status = reply["status"] as? String
            when (status) {
                "success" -> {
                    val code = reply["appTrackCode"] as? String ?: ""
                    cartCallback.onSuccess(code)
                }
                "failure" -> {
                    val code = reply["errorCode"] as? String ?: "unknown"
                    val msg = reply["msg"] as? String ?: ""
                    cartCallback.onFailure(code, msg)
                }
                // else: leave to SDK's 5s timeout to fire expire()
            }
        }
        // Share-context override: writes back to the underlying shareContext for SDK to read.
        // (No-op on Android for now — the share sheet uses the values it captured at dispatch time.)
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext

        methodChannel = MethodChannel(binding.binaryMessenger, "tv.livebuy/sdk")
        methodChannel.setMethodCallHandler(this)

        eventChannel = EventChannel(binding.binaryMessenger, "tv.livebuy/player_events")
        eventChannel.setStreamHandler(LivebuyEventHandler)

        binding.platformViewRegistry.registerViewFactory(
            "LivebuyPlayerView",
            // flutter-android-auto-pip-entry — pass a live provider of the host Activity so each
            // LivebuyFlutterPlayerView can wire built-in OS auto-PiP entry (arm + consume
            // PIP_STATE_CHANGE). The closure reads `currentActivity` at view-create time.
            LivebuyPlayerViewFactory(binding.binaryMessenger, appContext) { currentActivity }
        )
        // Widget / FloatingWidget (expand-simulate-bridge-parity Tier 2)
        binding.platformViewRegistry.registerViewFactory(
            "LivebuyWidgetView",
            LivebuyWidgetViewFactory(binding.binaryMessenger)
        )
        binding.platformViewRegistry.registerViewFactory(
            "LivebuyFloatingWidgetView",
            LivebuyFloatingWidgetViewFactory(binding.binaryMessenger)
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        LivebuySDK.setEventListener(null)
    }

    // MARK: - ActivityAware (flutter-android-auto-pip-entry)
    //
    // Track the host Activity so the player view can arm OS auto-PiP and call PiPHelper.enterPiP.
    // Set on attach / reattach; cleared on detach (a null Activity → the view safely skips arming,
    // no crash). PiP wiring itself lives per-view in LivebuyFlutterPlayerView.

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        currentActivity = binding.activity
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        currentActivity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        currentActivity = null
    }

    override fun onDetachedFromActivity() {
        currentActivity = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "configure" -> {
                val apiKey: String = call.argument("apiKey") ?: ""
                val secret: String = call.argument("secret") ?: ""
                val shopId: String = call.argument("shopId")
                    ?: return result.error("BAD_ARG", "shopId required", null)
                val lang: String? = call.argument("lang")
                val displayName: String? = call.argument("displayName")
                val avatarUrl: String? = call.argument("avatarUrl")
                val externalUserId: String? = call.argument("externalUserId")
                // resume-after-intercept-flutter-core: missing → false, matching the Dart default.
                val autoPipOnIntercept: Boolean = call.argument("autoPipOnIntercept") ?: false
                val apiVersion: Int = (call.argument<Number?>("apiVersion"))?.toInt() ?: 1
                val configFetchTimeoutMs: Int = (call.argument<Number?>("configFetchTimeoutMs"))?.toInt() ?: 5000
                val enableConversionAttribution: Boolean = call.argument("enableConversionAttribution") ?: false
                // power-profile-adaptation (Flutter parity 第 6 支): opt-OUT, default true.
                val enablePowerProfileAdaptation: Boolean = call.argument("enablePowerProfileAdaptation") ?: true
                // sdk-stat-reporting (stat-reporting-default-on-core): opt-OUT, default true.
                val enableStatReporting: Boolean = call.argument("enableStatReporting") ?: true
                // sdk-stat-endpoint-environment-selection-core + android-data-api-environment-selection-core:
                // SDK-wide environment selector forwarded as a wire string; unknown / missing → PRODUCTION.
                // Native selects BOTH the data API base URL and the /stat endpoint; Dart resolves no URL.
                val environment: LBEnvironment =
                    if (call.argument<String?>("environment") == "develop") LBEnvironment.DEVELOP
                    else LBEnvironment.PRODUCTION
                // vod-end-loop-flutter-core: wire string "advance" → ADVANCE; anything else /
                // missing → LOOP (core 4.28.0 default). Native core does the end-of-playback branching.
                val vodEndBehavior = VodEndBehaviorBridge.fromWire(call.argument<String?>("vodEndBehavior"))
                val user = if (displayName != null || avatarUrl != null || externalUserId != null)
                    LBUser(displayName = displayName ?: "", avatarUrl = avatarUrl, externalUserId = externalUserId)
                else null
                // sdk-access-token-flutter-core: Dart sends `useAccessToken: true` for
                // `LBConfigOptions.accessToken`; tokens then come from Dart through the relay.
                // Every configure ends the previous configure's waiting token requests.
                val useAccessToken: Boolean = call.argument("useAccessToken") ?: false
                val memberId: String? = call.argument("memberId")
                val memberName: String? = call.argument("memberName")
                accessTokenRelay.reset()
                pluginScope.launch {
                    try {
                        if (useAccessToken) {
                            LivebuySDK.configure(
                                context = appContext,
                                accessTokenProvider = accessTokenRelay.makeProvider(),
                                shopId = shopId,
                                memberId = memberId,
                                memberName = memberName,
                                apiVersion = apiVersion,
                                lang = lang,
                                user = user,
                                autoPipOnIntercept = autoPipOnIntercept,
                                configFetchTimeoutMs = configFetchTimeoutMs,
                                enableConversionAttribution = enableConversionAttribution,
                                enablePowerProfileAdaptation = enablePowerProfileAdaptation,
                                enableStatReporting = enableStatReporting,
                                environment = environment,
                                vodEndBehavior = vodEndBehavior,
                            )
                        } else {
                            LivebuySDK.configure(
                                context = appContext,
                                apiKey = apiKey,
                                secret = secret,
                                shopId = shopId,
                                apiVersion = apiVersion,
                                lang = lang,
                                user = user,
                                autoPipOnIntercept = autoPipOnIntercept,
                                configFetchTimeoutMs = configFetchTimeoutMs,
                                enableConversionAttribution = enableConversionAttribution,
                                enablePowerProfileAdaptation = enablePowerProfileAdaptation,
                                enableStatReporting = enableStatReporting,
                                environment = environment,
                                vodEndBehavior = vodEndBehavior,
                            )
                        }
                        mainHandler.post { result.success(null) }
                    } catch (e: LBError.NotConfigured) {
                        mainHandler.post {
                            result.error("NOT_CONFIGURED", "HMAC / apiKey rejected", null)
                        }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post {
                            result.error("CONFIGURE_ERROR", t.message ?: "configure failed", details)
                        }
                    }
                }
            }

            "getSdkConfig" -> {
                try {
                    result.success(serializeSdkConfig(LivebuySDK.sdkConfig))
                } catch (e: LBError.NotConfigured) {
                    result.error("NOT_CONFIGURED", "configure() not called", null)
                }
            }

            "refreshConfig" -> {
                pluginScope.launch {
                    try {
                        LivebuySDK.refreshConfig()
                        mainHandler.post { result.success(null) }
                    } catch (e: LBError.NotConfigured) {
                        mainHandler.post {
                            result.error("NOT_CONFIGURED", "configure() not called", null)
                        }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post {
                            result.error("REFRESH_ERROR", t.message ?: "refresh failed", details)
                        }
                    }
                }
            }

            "registerListener" -> {
                LivebuySDK.setEventListener(sdkListener)
                result.success(null)
            }
            "unregisterListener" -> {
                LivebuySDK.setEventListener(null)
                result.success(null)
            }

            "setUser" -> {
                val displayName: String = call.argument("displayName")
                    ?: return result.error("BAD_ARG", "displayName required", null)
                val avatarUrl: String? = call.argument("avatarUrl")
                val externalUserId: String? = call.argument("externalUserId")
                LivebuySDK.setUser(LBUser(displayName, avatarUrl, externalUserId))
                result.success(null)
            }
            "clearUser" -> {
                LivebuySDK.clearUser()
                result.success(null)
            }
            // resume-after-intercept-flutter-core: global restore after an intercepted navigation.
            "resumeAfterIntercept" -> {
                LivebuySDK.resumeAfterIntercept()
                result.success(null)
            }

            // MARK: - Conversion attribution bridge (conversion-attribution-context-flutter)

            "captureAdClick" -> {
                val url: String? = call.argument("url")
                if (url != null) LivebuySDK.captureAdClick(url)
                result.success(null)
            }
            "setFbclid" -> {
                val fbclid: String? = call.argument("fbclid")
                if (fbclid != null) LivebuySDK.setFbclid(fbclid)
                result.success(null)
            }
            "setReferer" -> {
                LivebuySDK.setReferer(call.argument("referer"))
                result.success(null)
            }
            "clearAttributionContext" -> {
                LivebuySDK.clearAttributionContext()
                result.success(null)
            }

            // MARK: - Stat reporting bridge (sdk-stat-reporting / flutter-stat-reporting-core)

            "clearStatContext" -> {
                LivebuySDK.clearStatContext()
                result.success(null)
            }
            "currentFbc" -> {
                result.success(LivebuySDK.currentFbc())
            }
            "currentFbp" -> {
                result.success(LivebuySDK.currentFbp())
            }

            // MARK: - Power profile (power-profile-adaptation, Flutter parity 第 6 支)

            "currentPowerProfile" -> {
                // Send the stable wireName; Dart parses it back to LBPowerProfile.
                // Non-null: native getter returns FULL when dormant / opt-out / API<29.
                result.success(LivebuySDK.currentPowerProfile().wireName)
            }

            "isLoggedIn" -> {
                result.success(LivebuySDK.isLoggedIn)
            }

            "setGuestNickname" -> {
                val name: String = call.argument("name")
                    ?: return result.error("BAD_ARG", "name required", null)
                LivebuySDK.setGuestNickname(name)
                result.success(null)
            }
            "setLanguage" -> {
                val lang: String = call.argument("lang")
                    ?: return result.error("BAD_ARG", "lang required", null)
                LivebuySDK.setLanguage(lang)
                result.success(null)
            }
            "getLanguage" -> {
                // i18n-language-source-flutter-core: native current language
                // (always one of zh-TW / zh-CN / en / ms-MY / id-ID / th-TH; safe before
                // configure). Requires an Android core that ships
                // `LivebuySDK.currentLanguage` (android-v4.29.0+; the bridge pins
                // tv.livebuy:livebuy 4.29.0, bridge-native-pin-4-29-0-core).
                result.success(LivebuySDK.currentLanguage)
            }
            "notifyCheckoutCompleted" -> {
                val orderId: String = call.argument("orderId")
                    ?: return result.error("BAD_ARG", "orderId required", null)
                val codes: List<String> = call.argument("sdkTrackCodes") ?: emptyList()
                val itemsRaw: List<Map<String, Any?>>? = call.argument("items")
                val items = itemsRaw?.map { m ->
                    LBCheckoutItem(
                        productId = m["productId"] as? String ?: "",
                        goodsGpn = m["goodsGpn"] as? String ?: "",
                        quantity = (m["quantity"] as? Number)?.toInt() ?: 1,
                        price = (m["price"] as? Number)?.toDouble() ?: 0.0,
                        sdkTrackCode = m["sdkTrackCode"] as? String ?: "",
                    )
                }
                LivebuySDK.notifyCheckoutCompleted(orderId, codes, items)
                result.success(null)
            }
            "flushPendingEvents" -> {
                pluginScope.launch {
                    try {
                        val flush = LivebuySDK.flushPendingEvents()
                        mainHandler.post {
                            result.success(mapOf(
                                "status" to flush.status,
                                "uploadedCount" to flush.uploadedCount,
                                "remainingCount" to flush.remainingCount,
                                "elapsedMs" to flush.elapsedMs,
                            ))
                        }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post {
                            result.error("FLUSH_ERROR", t.message, details)
                        }
                    }
                }
            }

            "fetchLatestLive" -> {
                // id required; ty OPTIONAL and omitted by default (null → core sends no ty).
                val id: String = call.argument("id") ?: ""
                val ty: String? = call.argument("ty")
                pluginScope.launch {
                    try {
                        val item: LBVideoItem? = LivebuySDK.fetchLatestLive(id, ty)
                        mainHandler.post {
                            if (item != null) {
                                result.success(serializeVideoItem(item))
                            } else {
                                result.success(null)
                            }
                        }
                    } catch (e: IllegalStateException) {
                        mainHandler.post { result.error("NOT_CONFIGURED", "configure() not called", null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("FETCH_LATEST_LIVE_ERROR", t.message, details) }
                    }
                }
            }

            "fetchWidget" -> {
                // fetch-widget-content: id required, page optional (1). Calls the core
                // one-shot LivebuySDK.fetchWidget and flattens to the snake_case wire
                // map (camelCase video maps) that DefaultWidgetTemplate.handleWidgetSnapshot reads.
                val id: String = call.argument("id") ?: ""
                val page: Int = (call.argument<Number?>("page"))?.toInt() ?: 1
                pluginScope.launch {
                    try {
                        val response = LivebuySDK.fetchWidget(id, page)
                        val map = mutableMapOf<String, Any?>(
                            "videos" to response.videos.data.map { serializeVideoItem(it) },
                            "current_page" to response.videos.currentPage,
                            "last_page" to response.videos.lastPage,
                            "widget_color" to response.widgetColor,
                        )
                        // widget_bgcolor: omit the key when null (bridge convention).
                        response.widgetBgcolor?.let { map["widget_bgcolor"] = it }
                        // product_card (widget-product-card-bridge-flutter): raw passthrough of the
                        // carousel card's product-card display mode (below / inside / hidden). null →
                        // omit the whole key, same convention as widget_bgcolor above. NEVER substitute
                        // the backend default "inside" here — "backend did not send it" (linetv branch)
                        // and "backend explicitly sent inside" are two different facts, and flattening
                        // them here would leave the Dart host unable to tell them apart. Applying a
                        // default is the UI layer's job.
                        response.productCard?.let { map["product_card"] = it }
                        mainHandler.post { result.success(map) }
                    } catch (e: IllegalStateException) {
                        mainHandler.post { result.error("NOT_CONFIGURED", "configure() not called", null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("FETCH_WIDGET_ERROR", t.message, details) }
                    }
                }
            }

            "login" -> {
                val memberId: String = call.argument("memberId")
                    ?: return result.error("BAD_ARG", "memberId required", null)
                val memberName: String? = call.argument("memberName")
                pluginScope.launch {
                    try {
                        LivebuySDK.login(memberId, memberName)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("LB_ERROR", t.message ?: "login failed", details) }
                    }
                }
            }

            // MARK: - bindSession / isLoggedIn (auth-bind-session-ergonomics)

            "bindSession" -> {
                val memberId: String = call.argument("memberId")
                    ?: return result.error("BAD_ARG", "memberId required", null)
                val memberName: String? = call.argument("memberName")
                val avatarUrl: String? = call.argument("avatarUrl")
                pluginScope.launch {
                    try {
                        LivebuySDK.bindSession(memberId, memberName, avatarUrl)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("LB_ERROR", t.message ?: "bindSession failed", details) }
                    }
                }
            }

            "boundMemberId" -> {
                result.success(LivebuySDK.boundMemberId)
            }

            "addToCart" -> {
                val shopId: String = call.argument("shopId")
                    ?: return result.error("LB_ERROR", "addToCart requires shopId", null)
                val goodsId: Int? = (call.argument<Number?>("goodsId"))?.toInt()
                val num: Int? = (call.argument<Number?>("num"))?.toInt()
                val specificationId: Int? = (call.argument<Number?>("specificationId"))?.toInt()
                val ids: List<Int>? = (call.argument<List<Number>?>("ids"))?.map { it.toInt() }
                val live: Int? = (call.argument<Number?>("live"))?.toInt()
                val isLive: Int? = (call.argument<Number?>("isLive"))?.toInt()
                val isWidget: Int? = (call.argument<Number?>("isWidget"))?.toInt()
                val inDomain: Int? = (call.argument<Number?>("inDomain"))?.toInt()
                val userid: String? = call.argument("userid")
                val thirdpartyUserId: String? = call.argument("thirdpartyUserId")
                val buyingId: Int? = (call.argument<Number?>("buyingId"))?.toInt()
                val eventId: Int? = (call.argument<Number?>("eventId"))?.toInt()
                val guestName: String? = call.argument("guestName")
                val dbsc: String? = call.argument("dbsc")
                val videoId: String? = call.argument("videoId")
                pluginScope.launch {
                    try {
                        val cart = LivebuySDK.addToCart(
                            shopId = shopId,
                            goodsId = goodsId,
                            num = num,
                            specificationId = specificationId,
                            ids = ids,
                            live = live,
                            isLive = isLive,
                            isWidget = isWidget,
                            inDomain = inDomain,
                            userid = userid,
                            thirdpartyUserId = thirdpartyUserId,
                            buyingId = buyingId,
                            eventId = eventId,
                            guestName = guestName,
                            dbsc = dbsc,
                            videoId = videoId,
                        )
                        mainHandler.post {
                            val out = mutableMapOf<String, Any?>(
                                "goodsNo" to cart.goodsNo,
                                "specificationNo" to cart.specificationNo,
                                "buyNo" to cart.buyNo,
                            )
                            // addcart-track ④ — 回應含 track 時附帶（{mode, level?, fields:[{key,value}]}）；
                            // 缺 track → 維持三欄向後相容。鏡像 RN / 核心 CART_ADD_RESULT 序列化。
                            cart.track?.let { track ->
                                val trackMap = mutableMapOf<String, Any?>(
                                    "mode" to track.mode.rawValue,
                                    "fields" to track.fields.map {
                                        mapOf("key" to it.key, "value" to it.value)
                                    },
                                )
                                track.level?.let { trackMap["level"] = it }
                                out["track"] = trackMap
                            }
                            result.success(out)
                        }
                    } catch (e: LBError.CartAddDeduplicated) {
                        // cart-add-tier2-unify: a 30s 重複加購 dedupe-hit → error code
                        // `cart_add_deduplicated` so Dart maps the typed LBErrorCartAddDeduplicated
                        // (host treats it as「已加入購物車」, not a failure).
                        mainHandler.post { result.error("cart_add_deduplicated", "Add-to-cart deduplicated (already added within 30 s).", null) }
                    } catch (e: LBError.ServerError) {
                        // Convey the inner serverError code (e.g. 401 raised for an empty buy_no) as the
                        // error code so the Dart `LivebuySDK.addToCart` can surface the typed LBErrorServer
                        // and branch needs-login (401) vs failure (cart-needs-login-vs-failure).
                        // flutter-bridge-forward-backend-error-code-and-replay-raw-core: the raw backend
                        // `error_code` (e.g. `out_of_stock`) rides in `details`, read before posting;
                        // Dart surfaces it as LBErrorServer.backendErrorCode.
                        val details = BackendErrorCodeBridge.detailsFor(e)
                        mainHandler.post { result.error(e.code.toString(), e.message ?: "addToCart failed", details) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("LB_ERROR", t.message ?: "addToCart failed", details) }
                    }
                }
            }

            // live-bid-flutter-core — flash-sale bid, thin forwarding to the native core
            // (`LivebuySDK.placeBid` / `LivebuySDK.confirmBidWin`, live-bid-android-core). Error wire
            // is the same as addToCart: in-flight dedupe → `cart_add_deduplicated`; ServerError →
            // code.toString() (+ `backend_error_code` details); anything else → `LB_ERROR`.
            // NOTE: not compile-verified in this repo — needs a native pin that ships live-bid.
            "placeBid" -> {
                val videoId: String = call.argument("videoId")
                    ?: return result.error("LB_ERROR", "placeBid requires videoId", null)
                val goodsId: Int = (call.argument<Number?>("goodsId"))?.toInt()
                    ?: return result.error("LB_ERROR", "placeBid requires goodsId", null)
                val num: Int = (call.argument<Number?>("num"))?.toInt()
                    ?: return result.error("LB_ERROR", "placeBid requires num", null)
                val specificationId: Int? = (call.argument<Number?>("specificationId"))?.toInt()
                pluginScope.launch {
                    try {
                        val bid = LivebuySDK.placeBid(
                            videoId = videoId,
                            goodsId = goodsId,
                            specificationId = specificationId,
                            num = num,
                        )
                        val out = mapOf(
                            "buyingId" to bid.buyingId,
                            "goodsId" to bid.goodsId,
                            "specificationId" to bid.specificationId,
                            "num" to bid.num,
                        )
                        mainHandler.post { result.success(out) }
                    } catch (t: Throwable) {
                        postBidError(result, t, "placeBid failed")
                    }
                }
            }

            "confirmBidWin" -> {
                val videoId: String = call.argument("videoId")
                    ?: return result.error("LB_ERROR", "confirmBidWin requires videoId", null)
                // live-bid-parity-align-flutter-core: 64-bit ids (backend bigint) — toLong, not toInt.
                val buyingIds: List<Long> =
                    (call.argument<List<Number>?>("buyingIds"))?.map { it.toLong() } ?: emptyList()
                pluginScope.launch {
                    try {
                        val items = LivebuySDK.confirmBidWin(videoId = videoId, buyingIds = buyingIds)
                        val out = items.map { item ->
                            val m = mutableMapOf<String, Any?>("buyingId" to item.buyingId)
                            // errorCode omitted on success (Dart reads it as null).
                            item.errorCode?.let { m["errorCode"] = it }
                            m
                        }
                        mainHandler.post { result.success(out) }
                    } catch (t: Throwable) {
                        postBidError(result, t, "confirmBidWin failed")
                    }
                }
            }

            // addcart-track ④ — token 平台結帳前回報 cart token (POST /sdk/video/addcart/track).
            "reportCartTrack" -> {
                val shopId: String = call.argument("shopId")
                    ?: return result.error("BAD_ARG", "shopId required", null)
                val buyNo: String = call.argument("buyNo")
                    ?: return result.error("BAD_ARG", "buyNo required", null)
                val trackId: String = call.argument("trackId")
                    ?: return result.error("BAD_ARG", "trackId required", null)
                pluginScope.launch {
                    try {
                        LivebuySDK.reportCartTrack(shopId = shopId, buyNo = buyNo, trackId = trackId)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("LB_ERROR", t.message ?: "reportCartTrack failed", details) }
                    }
                }
            }

            // auth-required-pending-action-retry — 登入後明確重試 / 放棄（token 來自 AUTH_REQUIRED 的 retry_token）
            "retryPendingAction" -> {
                val token: String = call.argument("token")
                    ?: return result.error("BAD_ARG", "token required", null)
                result.success(LivebuySDK.retryPendingAction(token))
            }

            // flutter-dispatch-auth-required-dart-pending-retry-core — 經原生事件管線派發 AUTH_REQUIRED，回傳 host 是否攔截
            "dispatchAuthRequired" -> {
                val triggerAction: String = call.argument("triggerAction")
                    ?: return result.error("BAD_ARG", "triggerAction required", null)
                val videoId: String? = call.argument("videoId")
                val productId: String? = call.argument("productId")
                val retryToken: String? = call.argument("retryToken")
                val position: Double? = call.argument<Number>("position")?.toDouble()
                result.success(
                    LivebuySDK.dispatchAuthRequired(
                        triggerAction = triggerAction,
                        videoId = videoId,
                        productId = productId,
                        position = position,
                        retryToken = retryToken,
                    )
                )
            }

            "discardPendingAction" -> {
                val token: String = call.argument("token")
                    ?: return result.error("BAD_ARG", "token required", null)
                LivebuySDK.discardPendingAction(token)
                result.success(null)
            }

            "setAwaitGoods" -> {
                val goodsGpn: String = call.argument("goodsGpn")
                    ?: return result.error("BAD_ARG", "goodsGpn required", null)
                val enabled: Boolean = call.argument("enabled") ?: false
                pluginScope.launch {
                    try {
                        LivebuySDK.setAwaitGoods(goodsGpn, enabled)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("LB_ERROR", t.message ?: "setAwaitGoods failed", details) }
                    }
                }
            }

            "setNoticeGoods" -> {
                val goodsGpn: String = call.argument("goodsGpn")
                    ?: return result.error("BAD_ARG", "goodsGpn required", null)
                val enabled: Boolean = call.argument("enabled") ?: false
                pluginScope.launch {
                    try {
                        LivebuySDK.setNoticeGoods(goodsGpn, enabled)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        val details = BackendErrorCodeBridge.detailsFor(t)
                        mainHandler.post { result.error("LB_ERROR", t.message ?: "setNoticeGoods failed", details) }
                    }
                }
            }

            // sdk-comment-moderation-flutter-core — comment report / block, thin forwarding to the
            // native core (`LivebuySDK.reportComment` / `blockUser` / `unblockUser` /
            // `fetchBlockedUsers`, sdk-comment-moderation-android-core). `reason` range, `note`
            // truncation and id→Int conversion all live in the core. Error wire: ServerError →
            // code.toString() (+ `backend_error_code` details); NotConfigured → `NOT_CONFIGURED`;
            // anything else (incl. the chat rate limit, `rate_limited`) → `LB_ERROR`.
            // NOTE: not compile-verified in this repo — needs a native pin that ships comment moderation.
            "reportComment" -> {
                val videoId: String = call.argument("videoId")
                    ?: return result.error("LB_ERROR", "reportComment requires videoId", null)
                val commentId: String = call.argument("commentId")
                    ?: return result.error("LB_ERROR", "reportComment requires commentId", null)
                val reason: Int = (call.argument<Number?>("reason"))?.toInt()
                    ?: return result.error("LB_ERROR", "reportComment requires reason", null)
                val note: String? = call.argument("note")
                pluginScope.launch {
                    try {
                        LivebuySDK.reportComment(videoId = videoId, commentId = commentId, reason = reason, note = note)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        postModerationError(result, t, "reportComment failed")
                    }
                }
            }

            "blockUser" -> {
                val videoId: String = call.argument("videoId")
                    ?: return result.error("LB_ERROR", "blockUser requires videoId", null)
                val commentId: String = call.argument("commentId")
                    ?: return result.error("LB_ERROR", "blockUser requires commentId", null)
                pluginScope.launch {
                    try {
                        val block = LivebuySDK.blockUser(videoId = videoId, commentId = commentId)
                        val out = mapOf("blockId" to block.blockId, "authors" to block.authors)
                        mainHandler.post { result.success(out) }
                    } catch (t: Throwable) {
                        postModerationError(result, t, "blockUser failed")
                    }
                }
            }

            "unblockUser" -> {
                val blockId: String = call.argument("blockId")
                    ?: return result.error("LB_ERROR", "unblockUser requires blockId", null)
                pluginScope.launch {
                    try {
                        LivebuySDK.unblockUser(blockId = blockId)
                        mainHandler.post { result.success(null) }
                    } catch (t: Throwable) {
                        postModerationError(result, t, "unblockUser failed")
                    }
                }
            }

            "fetchBlockedUsers" -> {
                val shopId: String = call.argument("shopId")
                    ?: return result.error("LB_ERROR", "fetchBlockedUsers requires shopId", null)
                pluginScope.launch {
                    try {
                        val users = LivebuySDK.fetchBlockedUsers(shopId = shopId)
                        val out = users.map { u ->
                            mapOf("blockId" to u.blockId, "name" to u.name, "time" to u.time)
                        }
                        mainHandler.post { result.success(out) }
                    } catch (t: Throwable) {
                        postModerationError(result, t, "fetchBlockedUsers failed")
                    }
                }
            }

            // moderation-terms-persistence-flutter-core — device-level terms acceptance, same storage as
            // the native view-model (`SharedPrefsModerationTermsStore`). Never touches `LivebuySDK` and
            // never checks configure; `clearUser` does not clear it. Logic lives in [ModerationTermsPrefs].
            "getModerationTermsAccepted" -> {
                result.success(ModerationTermsPrefs.read(moderationTermsStore()))
            }

            "setModerationTermsAccepted" -> {
                val accepted: Boolean = call.argument("accepted")
                    ?: return result.error("LB_ERROR", "setModerationTermsAccepted requires accepted", null)
                if (ModerationTermsPrefs.write(moderationTermsStore(), accepted)) {
                    result.success(null)
                } else {
                    result.error("LB_ERROR", "setModerationTermsAccepted failed", null)
                }
            }

            // comment-own-author-key-flutter-core — read-only query of the native core's in-memory own
            // author keys (recorded when this process posted a comment). Missing author → false.
            "isOwnAuthorKey" -> {
                val author: String? = call.argument("author")
                result.success(LivebuySDK.isOwnAuthorKey(author))
            }

            else -> result.notImplemented()
        }
    }

    /** moderation-terms-persistence-flutter-core — wraps the shared `lb_sdk_prefs` file as a [ModerationTermsPrefs.Store]. */
    private fun moderationTermsStore(): ModerationTermsPrefs.Store {
        val prefs = appContext.getSharedPreferences(ModerationTermsPrefs.PREFS_NAME, Context.MODE_PRIVATE)
        return object : ModerationTermsPrefs.Store {
            override fun getBoolean(key: String, default: Boolean): Boolean = prefs.getBoolean(key, default)
            override fun putBoolean(key: String, value: Boolean): Boolean =
                prefs.edit().putBoolean(key, value).commit()
        }
    }

    /**
     * sdk-comment-moderation-flutter-core — error wire shared by the four moderation calls. The
     * backend code is read here, before posting (the core's `object` error subtypes are singletons
     * whose code reflects the latest response).
     */
    private fun postModerationError(result: Result, t: Throwable, fallback: String) {
        val details = BackendErrorCodeBridge.detailsFor(t)
        when (t) {
            is LBError.NotConfigured -> mainHandler.post {
                result.error("NOT_CONFIGURED", "configure() not called", null)
            }
            is LBError.ServerError -> mainHandler.post {
                result.error(t.code.toString(), t.message, details)
            }
            else -> mainHandler.post { result.error("LB_ERROR", t.message ?: fallback, details) }
        }
    }

    /**
     * live-bid-flutter-core — error wire shared by `placeBid` / `confirmBidWin` (same mapping as
     * `addToCart`). The backend code is read here, before posting (the core's `object` error
     * subtypes are singletons whose code reflects the latest response).
     */
    private fun postBidError(result: Result, t: Throwable, fallback: String) {
        val details = BackendErrorCodeBridge.detailsFor(t)
        when (t) {
            is LBError.CartAddDeduplicated -> mainHandler.post {
                result.error("cart_add_deduplicated", "Bid already in flight for this product.", null)
            }
            is LBError.ServerError -> mainHandler.post {
                result.error(t.code.toString(), t.message, details)
            }
            else -> mainHandler.post { result.error("LB_ERROR", t.message ?: fallback, details) }
        }
    }

    private fun serializeVideoItem(item: LBVideoItem): Map<String, Any?> {
        val map = mutableMapOf<String, Any?>(
            "id" to item.id,
            "type" to item.type,
            "title" to item.title,
            "sessionName" to item.sessionName,
            "cover" to item.cover,
            "preview" to item.preview,
            "duration" to item.duration,
            "publishAt" to item.publishAt,
            "watchNum" to item.watchNum,
            "pvNum" to item.pvNum,
            "liveStatus" to item.liveStatus,
            "pin" to item.pin,
            "showPvNum" to item.showPvNum,
            "liveurl" to item.liveurl,
            "playbackurl" to item.playbackurl,
            "previewTime" to item.previewTime,
            "showStock" to item.showStock,
        )
        // video-linked-goods-core-flutter: omit the key entirely when null (mirrors the iOS
        // `sessionName` / `goods` convention), never emit an explicit null entry for it.
        item.goods?.let { map["goods"] = serializeFeaturedGood(it) }
        return map
    }

    /// Serialize an `LBFeaturedGood` into the camelCase Flutter wire map
    /// (video-linked-goods-core-flutter).
    private fun serializeFeaturedGood(goods: LBFeaturedGood): Map<String, Any?> = mapOf(
        "name" to goods.name,
        "pic" to goods.pic,
        "price" to goods.price,
        "originalPrice" to goods.originalPrice,
        "soldOut" to goods.soldOut,
        "stock" to goods.stock,
        "status" to goods.status,
    )

    private fun serializeSdkConfig(config: SDKConfig): Map<String, Any?> {
        val out = mutableMapOf<String, Any?>("schemaVersion" to config.schemaVersion)
        out["visibility"] = config.visibility?.let { v ->
            mapOf(
                "chat" to v.chat,
                "productOverlay" to v.productOverlay,
                "activityNotification" to v.activityNotification,
                "endScreen" to v.endScreen,
                "videoInfoPanel" to v.videoInfoPanel,
            )
        }
        out["theme"] = config.theme?.let { t ->
            mapOf(
                "primaryColor" to t.primaryColor,
                "fontScale" to t.fontScale?.toDouble(),
            )
        }
        out["behavior"] = config.behavior?.let { emptyMap<String, Any?>() }
        out["layout"] = config.layout?.let { l ->
            mapOf("player" to l.player, "widget" to l.widget)
        }
        out["extensions"] = config.extensions
        return out
    }
}

// MARK: - Event sink for player callbacks

// object (singleton) because EventChannel.setStreamHandler is called once; all player views share this sink.
object LivebuyEventHandler : EventChannel.StreamHandler {
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    // flutter-android-poll-received-main-thread-fix: `EventSink.success` is `@UiThread` —
    // most per-view closures (onStateChange / onProductTap / ...) already fire on the main
    // thread, but `PollManager.loop()` (native `android/livebuy`) runs on a background
    // `Dispatchers.IO` coroutine BY DESIGN (keeps the 5 s network poll off the UI thread), and
    // its `onPollReceived` closure called this method directly from that background thread —
    // throwing `RuntimeException: Methods marked with @UiThread must be executed on the main
    // thread`, silently swallowed by `PollManager.loop()`'s own catch block. That exception
    // also aborted `routePollResponse()` at its first line, so the SAME bug additionally broke
    // the unrelated `EventDispatcher.dispatch(LBEvent.POLL_RECEIVED, ...)` call later in that
    // function — the unified SDK event path `LivebuyUI`/`TemplateAttachment` consumes. Fixed at
    // this single shared choke point (every per-view closure funnels through `emit`) rather than
    // patching only the one known-broken call site, so any future closure the native SDK moves
    // off-main-thread is covered for free. Already-main-thread callers stay byte-identical
    // (direct synchronous call, no added latency).
    fun emit(payload: Map<String, Any?>) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            eventSink?.success(payload)
        } else {
            mainHandler.post { eventSink?.success(payload) }
        }
    }
}
