import Flutter
import UIKit
import LivebuySDK

public final class LivebuyPlugin: NSObject, FlutterPlugin {

    private static var methodChannel: FlutterMethodChannel?
    private static var bridgeListener: BridgeListener?
    /// sdk-access-token-flutter-core: native → Dart token requests; created at register.
    private static var accessTokenRelay: AccessTokenRelay?

    public static func register(with registrar: FlutterPluginRegistrar) {
        // Method channel — SDK-level calls (configure / setUser / setLanguage / etc.)
        let methodChannel = FlutterMethodChannel(
            name: "tv.livebuy/sdk",
            binaryMessenger: registrar.messenger()
        )
        let instance = LivebuyPlugin()
        registrar.addMethodCallDelegate(instance, channel: methodChannel)
        Self.methodChannel = methodChannel
        Self.accessTokenRelay = AccessTokenRelay(channel: methodChannel)

        // Event channel — player events (state / product / poll / error)
        let eventChannel = FlutterEventChannel(
            name: "tv.livebuy/player_events",
            binaryMessenger: registrar.messenger()
        )
        eventChannel.setStreamHandler(LivebuyEventHandler.shared)

        // Native view factories
        registrar.register(
            LivebuyPlayerViewFactory(messenger: registrar.messenger()),
            withId: "LivebuyPlayerView"
        )
        // Widget / FloatingWidget (expand-simulate-bridge-parity Tier 2)
        registrar.register(
            LivebuyWidgetViewFactory(messenger: registrar.messenger()),
            withId: "LivebuyWidgetView"
        )
        registrar.register(
            LivebuyFloatingWidgetViewFactory(messenger: registrar.messenger()),
            withId: "LivebuyFloatingWidgetView"
        )
    }

    /// vod-end-loop-flutter-core — pure wire-string → `LBVodEndBehavior` mapping for `configure`'s
    /// `vodEndBehavior` argument. Only the exact string `"advance"` selects `.advance`; anything else
    /// (including missing / nil) falls back to `.loop`, the native core default (iOS core 4.28.0+).
    /// Mirrors the Android bridge's `VodEndBehaviorBridge.fromWire` (identical logic).
    static func vodEndBehavior(fromWire wire: String?) -> LBVodEndBehavior {
        wire == "advance" ? .advance : .loop
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "configure":
            let apiKey = args?["apiKey"] as? String ?? ""
            let secret = args?["secret"] as? String ?? ""
            guard let shopId = args?["shopId"] as? String, !shopId.isEmpty else {
                return result(FlutterError(code: "BAD_ARG", message: "shopId required", details: nil))
            }
            let lang = args?["lang"] as? String
            let displayName = args?["displayName"] as? String
            let avatarUrl = args?["avatarUrl"] as? String
            let externalUserId = args?["externalUserId"] as? String
            // resume-after-intercept-flutter-core: missing → false, matching the Dart default.
            let autoPip = args?["autoPipOnIntercept"] as? Bool ?? false
            let apiVersion = args?["apiVersion"] as? Int ?? 1
            let configFetchTimeoutMs = args?["configFetchTimeoutMs"] as? Int ?? 5000
            let enableConversionAttribution = args?["enableConversionAttribution"] as? Bool ?? false
            // power-profile-adaptation (Flutter parity 第 6 支): opt-OUT, default true.
            let enablePowerProfileAdaptation = args?["enablePowerProfileAdaptation"] as? Bool ?? true
            // sdk-stat-reporting (stat-reporting-default-on-core): opt-OUT, default true.
            let enableStatReporting = args?["enableStatReporting"] as? Bool ?? true
            // sdk-stat-endpoint-environment-selection-core + sdk-data-api-environment-selection-core:
            // SDK-wide environment selector forwarded as a wire string; unknown / missing → .production.
            // Native selects BOTH the data API base URL and the /stat endpoint; Dart resolves no URL.
            let environment: LBEnvironment = (args?["environment"] as? String) == "develop" ? .develop : .production
            // vod-end-loop-flutter-core: wire string "advance" → .advance; anything else / missing → .loop
            // (core 4.28.0 default). Native core does the end-of-playback branching.
            let vodEndBehavior = LivebuyPlugin.vodEndBehavior(fromWire: args?["vodEndBehavior"] as? String)
            let user: LBUser? = (displayName != nil || avatarUrl != nil || externalUserId != nil)
                ? LBUser(displayName: displayName ?? "", avatarUrl: avatarUrl, externalUserId: externalUserId)
                : nil
            // sdk-access-token-flutter-core: Dart sends `useAccessToken: true` for
            // `LBConfigOptions.accessToken`; tokens then come from Dart through the relay.
            // Every configure ends the previous configure's waiting token requests.
            let useAccessToken = args?["useAccessToken"] as? Bool ?? false
            let memberId = args?["memberId"] as? String
            let memberName = args?["memberName"] as? String
            Self.accessTokenRelay?.reset()
            let tokenProvider = useAccessToken ? Self.accessTokenRelay?.makeProvider() : nil
            Task {
                do {
                    if let tokenProvider = tokenProvider {
                        try await Livebuy.configure(
                            accessTokenProvider: tokenProvider, shopId: shopId,
                            memberId: memberId, memberName: memberName, lang: lang, user: user,
                            autoPipOnIntercept: autoPip, apiVersion: apiVersion,
                            configFetchTimeoutMs: configFetchTimeoutMs,
                            enableConversionAttribution: enableConversionAttribution,
                            enablePowerProfileAdaptation: enablePowerProfileAdaptation,
                            enableStatReporting: enableStatReporting,
                            environment: environment,
                            vodEndBehavior: vodEndBehavior
                        )
                    } else {
                        try await Livebuy.configure(
                            apiKey: apiKey, secret: secret, shopId: shopId, lang: lang, user: user,
                            autoPipOnIntercept: autoPip, apiVersion: apiVersion,
                            configFetchTimeoutMs: configFetchTimeoutMs,
                            enableConversionAttribution: enableConversionAttribution,
                            enablePowerProfileAdaptation: enablePowerProfileAdaptation,
                            enableStatReporting: enableStatReporting,
                            environment: environment,
                            vodEndBehavior: vodEndBehavior
                        )
                    }
                    DispatchQueue.main.async { result(nil) }
                } catch LBSDKError.notConfigured {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "NOT_CONFIGURED", message: "HMAC / apiKey rejected", details: nil))
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "CONFIGURE_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        // MARK: - sdk-config bridge (add-sdk-config-transport, task 4.2)

        case "getSdkConfig":
            do {
                let config = try Livebuy.sdkConfig()
                result(config.toEventDict())
            } catch LBSDKError.notConfigured {
                result(FlutterError(code: "NOT_CONFIGURED", message: "configure() not called", details: nil))
            } catch {
                result(FlutterError(code: "GET_CONFIG_ERROR", message: error.localizedDescription, details: nil))
            }

        case "refreshConfig":
            Task {
                do {
                    try await Livebuy.refreshConfig()
                    DispatchQueue.main.async { result(nil) }
                } catch LBSDKError.notConfigured {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "NOT_CONFIGURED", message: "configure() not called", details: nil))
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "REFRESH_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        case "registerListener":
            let listener = BridgeListener()
            Self.bridgeListener = listener
            Livebuy.setEventListener(listener)
            result(nil)
        case "unregisterListener":
            Livebuy.setEventListener(nil)
            Self.bridgeListener = nil
            result(nil)

        case "setUser":
            guard let displayName = args?["displayName"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "displayName required", details: nil))
            }
            let avatarUrl = args?["avatarUrl"] as? String
            let externalUserId = args?["externalUserId"] as? String
            Livebuy.setUser(LBUser(displayName: displayName, avatarUrl: avatarUrl, externalUserId: externalUserId))
            result(nil)

        case "clearUser":
            Livebuy.clearUser()
            result(nil)

        // resume-after-intercept-flutter-core: global restore after an intercepted navigation.
        case "resumeAfterIntercept":
            Livebuy.resumeAfterIntercept()
            result(nil)

        // MARK: - Conversion attribution bridge (conversion-attribution-context-flutter)

        case "captureAdClick":
            if let urlString = args?["url"] as? String, let url = URL(string: urlString) {
                Livebuy.captureAdClick(url: url)
            }
            result(nil)

        case "setFbclid":
            if let fbclid = args?["fbclid"] as? String {
                Livebuy.setFbclid(fbclid)
            }
            result(nil)

        case "setReferer":
            Livebuy.setReferer(args?["referer"] as? String)
            result(nil)

        case "clearAttributionContext":
            Livebuy.clearAttributionContext()
            result(nil)

        // MARK: - Stat reporting bridge (sdk-stat-reporting / flutter-stat-reporting-core)

        case "clearStatContext":
            Livebuy.clearStatContext()
            result(nil)

        case "currentFbc":
            result(Livebuy.currentFbc())

        case "currentFbp":
            result(Livebuy.currentFbp())

        // MARK: - Power profile (power-profile-adaptation, Flutter parity 第 6 支)

        case "currentPowerProfile":
            // Send the stable wireName; Dart parses it back to LBPowerProfile.
            // Non-null: native getter returns .full when dormant / opt-out.
            result(Livebuy.currentPowerProfile.wireName)

        case "setGuestNickname":
            guard let name = args?["name"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "name required", details: nil))
            }
            Livebuy.setGuestNickname(name)
            result(nil)

        case "setLanguage":
            guard let lang = args?["lang"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "lang required", details: nil))
            }
            Livebuy.setLanguage(lang)
            result(nil)

        case "getLanguage":
            // i18n-language-source-flutter-core: native current language
            // (always one of zh-TW / zh-CN / en / ms-MY / id-ID / th-TH; safe before
            // configure). Requires an iOS core that ships
            // `Livebuy.currentLanguage` (iOS v4.29.0+; the bridge's podspec /
            // Package.swift floor is 4.29.0, bridge-native-pin-4-29-0-core).
            result(Livebuy.currentLanguage)

        case "notifyCheckoutCompleted":
            guard let orderId = args?["orderId"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "orderId required", details: nil))
            }
            let codes = args?["sdkTrackCodes"] as? [String] ?? []
            let itemsRaw = args?["items"] as? [[String: Any]]
            let items: [LBCheckoutItem]? = itemsRaw?.compactMap { dict in
                guard let pid = dict["productId"] as? String else { return nil }
                let qty = (dict["quantity"] as? Int) ?? 1
                let priceNumber: NSDecimalNumber? = (dict["price"] as? NSNumber).map {
                    NSDecimalNumber(decimal: $0.decimalValue)
                }
                let currency = dict["currency"] as? String
                return LBCheckoutItem(productId: pid, quantity: qty, price: priceNumber, currency: currency)
            }
            Livebuy.notifyCheckoutCompleted(orderId: orderId, sdkTrackCodes: codes, items: items)
            result(nil)

        case "flushPendingEvents":
            Task {
                do {
                    let flush = try await Livebuy.flushPendingEvents()
                    DispatchQueue.main.async {
                        result([
                            "status": flush.status,
                            "uploadedCount": flush.uploadedCount,
                            "remainingCount": flush.remainingCount,
                            "elapsedMs": flush.elapsedMs,
                        ])
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "FLUSH_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        case "fetchLatestLive":
            // id required; ty OPTIONAL and omitted by default (nil → core sends no ty).
            let id = args?["id"] as? String ?? ""
            let ty = args?["ty"] as? String
            Task {
                do {
                    if let item = try await Livebuy.fetchLatestLive(id: id, ty: ty) {
                        let map = flutterSerializeVideoItem(item)
                        DispatchQueue.main.async { result(map) }
                    } else {
                        DispatchQueue.main.async { result(nil) }
                    }
                } catch LBSDKError.notConfigured {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "NOT_CONFIGURED", message: "configure() not called", details: nil))
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "FETCH_LATEST_LIVE_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        case "fetchWidget":
            // fetch-widget-content: id required, page optional (1). Calls the core
            // one-shot Livebuy.fetchWidget and flattens to the snake_case wire map
            // (camelCase video maps) that DefaultWidgetTemplate.handleWidgetSnapshot reads.
            let id = args?["id"] as? String ?? ""
            let page = (args?["page"] as? Int) ?? 1
            Task {
                do {
                    let response = try await Livebuy.fetchWidget(id: id, page: page)
                    var map: [String: Any] = [
                        "videos": response.videos.data.map { flutterSerializeVideoItem($0) },
                        "current_page": response.videos.currentPage,
                        "last_page": response.videos.lastPage,
                        "widget_color": response.widgetColor,
                    ]
                    if let bgcolor = response.widgetBgcolor { map["widget_bgcolor"] = bgcolor }
                    // product_card (widget-product-card-bridge-flutter): raw passthrough of the
                    // carousel card's product-card display mode (below / inside / hidden). nil →
                    // omit the whole key, same convention as widget_bgcolor above. NEVER substitute
                    // the backend default "inside" here — "backend did not send it" (linetv branch)
                    // and "backend explicitly sent inside" are two different facts, and flattening
                    // them here would leave the Dart host unable to tell them apart. Applying a
                    // default is the UI layer's job.
                    if let productCard = response.productCard { map["product_card"] = productCard }
                    DispatchQueue.main.async { result(map) }
                } catch LBSDKError.notConfigured {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "NOT_CONFIGURED", message: "configure() not called", details: nil))
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "FETCH_WIDGET_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        // MARK: - login (login-session-token-core)

        case "login":
            guard let memberId = args?["memberId"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "memberId required", details: nil))
            }
            let memberName = args?["memberName"] as? String
            Task {
                do {
                    try await Livebuy.login(memberId: memberId, memberName: memberName)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        // MARK: - bindSession / isLoggedIn (auth-bind-session-ergonomics)

        case "bindSession":
            guard let memberId = args?["memberId"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "memberId required", details: nil))
            }
            let memberName = args?["memberName"] as? String
            let avatarUrl = args?["avatarUrl"] as? String
            Task {
                do {
                    try await Livebuy.bindSession(memberId: memberId, memberName: memberName, avatarUrl: avatarUrl)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        case "isLoggedIn":
            result(Livebuy.isLoggedIn)

        case "boundMemberId":
            result(Livebuy.boundMemberId)

        // MARK: - addToCart (video-addcart-endpoint-core, 路線 B)

        case "addToCart":
            guard let shopId = args?["shopId"] as? String else {
                return result(FlutterError(code: "LB_ERROR", message: "addToCart requires shopId", details: nil))
            }
            let goodsId = args?["goodsId"] as? Int
            let num = args?["num"] as? Int
            let specificationId = args?["specificationId"] as? Int
            let ids = args?["ids"] as? [Int]
            let live = args?["live"] as? Int
            let isLive = args?["isLive"] as? Int
            let isWidget = args?["isWidget"] as? Int
            let inDomain = args?["inDomain"] as? Int
            let userid = args?["userid"] as? String
            let thirdpartyUserId = args?["thirdpartyUserId"] as? String
            let buyingId = args?["buyingId"] as? Int
            let eventId = args?["eventId"] as? Int
            let guestName = args?["guestName"] as? String
            let dbsc = args?["dbsc"] as? String
            let videoId = args?["videoId"] as? String
            Task {
                do {
                    let cart = try await Livebuy.addToCart(
                        shopId: shopId, goodsId: goodsId, num: num,
                        specificationId: specificationId, ids: ids,
                        live: live, isLive: isLive, isWidget: isWidget,
                        inDomain: inDomain, userid: userid,
                        thirdpartyUserId: thirdpartyUserId, buyingId: buyingId,
                        eventId: eventId, guestName: guestName, dbsc: dbsc,
                        videoId: videoId)
                    DispatchQueue.main.async {
                        var out: [String: Any] = [
                            "goodsNo": cart.goodsNo,
                            "specificationNo": cart.specificationNo,
                            "buyNo": cart.buyNo,
                        ]
                        // addcart-track ④ — 回應含 track 時附帶（{mode, level?, fields:[{key,value}]}）；
                        // 缺 track → 維持三欄向後相容。鏡像 RN / 核心 CART_ADD_RESULT 序列化。
                        if let track = cart.track {
                            var trackDict: [String: Any] = [
                                "mode": track.mode.rawValue,
                                "fields": track.fields.map { ["key": $0.key, "value": $0.value] },
                            ]
                            if let level = track.level { trackDict["level"] = level }
                            out["track"] = trackDict
                        }
                        result(out)
                    }
                } catch let lbError as LBError {
                    // flutter-bridge-forward-backend-error-code-and-replay-raw-core: the raw backend
                    // `error_code` (e.g. `out_of_stock`) rides in `details`, read before the main-queue
                    // hop; Dart surfaces it as LBErrorServer.backendErrorCode.
                    let details = flutterBackendErrorDetails(for: lbError)
                    // cart-add-tier2-unify: a 30s 重複加購 dedupe-hit → FlutterError code
                    // `cart_add_deduplicated` so Dart maps the typed LBErrorCartAddDeduplicated
                    // (host treats it as「已加入購物車」). serverError code (e.g. 401 for an empty
                    // buy_no) → that code so Dart branches needs-login (401) vs failure.
                    DispatchQueue.main.async {
                        if case .cartAddDeduplicated = lbError {
                            result(FlutterError(code: "cart_add_deduplicated", message: "Add-to-cart deduplicated (already added within 30 s).", details: nil))
                        } else if case .serverError(let code, let message) = lbError {
                            result(FlutterError(code: String(code), message: message, details: details))
                        } else {
                            result(FlutterError(code: "LB_ERROR", message: lbError.localizedDescription, details: details))
                        }
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        // MARK: - Flash-sale bid (live-bid-flutter-core)
        //
        // Thin forwarding to the native core (`Livebuy.placeBid` / `Livebuy.confirmBidWin`,
        // iOS live-bid-ios-core). Error wire is the same as addToCart: in-flight dedupe →
        // `cart_add_deduplicated`; serverError → String(code) (+ `backend_error_code` details);
        // anything else → `LB_ERROR`.
        // NOTE: not compile-verified in this repo — needs a native pin that ships live-bid.

        case "placeBid":
            guard let videoId = args?["videoId"] as? String,
                  let goodsId = args?["goodsId"] as? Int,
                  let num = args?["num"] as? Int else {
                return result(FlutterError(code: "LB_ERROR", message: "placeBid requires videoId, goodsId, num", details: nil))
            }
            let specificationId = args?["specificationId"] as? Int
            Task {
                do {
                    let bid = try await Livebuy.placeBid(
                        videoId: videoId, goodsId: goodsId,
                        specificationId: specificationId, num: num)
                    DispatchQueue.main.async {
                        result(flutterBidResultBody(bid))
                    }
                } catch {
                    let flutterError = flutterBidFlutterError(error)
                    DispatchQueue.main.async { result(flutterError) }
                }
            }

        case "confirmBidWin":
            guard let videoId = args?["videoId"] as? String else {
                return result(FlutterError(code: "LB_ERROR", message: "confirmBidWin requires videoId", details: nil))
            }
            let buyingIds: [Int] = args?["buyingIds"] as? [Int] ?? []
            Task {
                do {
                    let items = try await Livebuy.confirmBidWin(videoId: videoId, buyingIds: buyingIds)
                    DispatchQueue.main.async {
                        result(items.map(flutterBidConfirmItemBody))
                    }
                } catch {
                    let flutterError = flutterBidFlutterError(error)
                    DispatchQueue.main.async { result(flutterError) }
                }
            }

        // MARK: - Comment moderation (sdk-comment-moderation-flutter-core)
        //
        // Thin forwarding to the native core (`Livebuy.reportComment` / `blockUser` / `unblockUser` /
        // `fetchBlockedUsers`, sdk-comment-moderation-ios-core). `reason` range, `note` truncation and
        // id→Int conversion all live in the core. Error wire: serverError → String(code)
        // (+ `backend_error_code` details); not configured → `NOT_CONFIGURED`; anything else
        // (incl. the chat rate limit, `backend_error_code == "rate_limited"`) → `LB_ERROR`.
        // NOTE: not compile-verified in this repo — needs a native pin that ships comment moderation.

        case "reportComment":
            guard let videoId = args?["videoId"] as? String,
                  let commentId = args?["commentId"] as? String,
                  let reason = (args?["reason"] as? NSNumber)?.intValue else {
                return result(FlutterError(code: "LB_ERROR", message: "reportComment requires videoId, commentId, reason", details: nil))
            }
            let note = args?["note"] as? String
            Task {
                do {
                    try await Livebuy.reportComment(videoId: videoId, commentId: commentId, reason: reason, note: note)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let flutterError = flutterModerationFlutterError(error)
                    DispatchQueue.main.async { result(flutterError) }
                }
            }

        case "blockUser":
            guard let videoId = args?["videoId"] as? String,
                  let commentId = args?["commentId"] as? String else {
                return result(FlutterError(code: "LB_ERROR", message: "blockUser requires videoId, commentId", details: nil))
            }
            Task {
                do {
                    let block = try await Livebuy.blockUser(videoId: videoId, commentId: commentId)
                    DispatchQueue.main.async { result(flutterBlockResultBody(block)) }
                } catch {
                    let flutterError = flutterModerationFlutterError(error)
                    DispatchQueue.main.async { result(flutterError) }
                }
            }

        case "unblockUser":
            guard let blockId = args?["blockId"] as? String else {
                return result(FlutterError(code: "LB_ERROR", message: "unblockUser requires blockId", details: nil))
            }
            Task {
                do {
                    try await Livebuy.unblockUser(blockId: blockId)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let flutterError = flutterModerationFlutterError(error)
                    DispatchQueue.main.async { result(flutterError) }
                }
            }

        case "fetchBlockedUsers":
            guard let shopId = args?["shopId"] as? String else {
                return result(FlutterError(code: "LB_ERROR", message: "fetchBlockedUsers requires shopId", details: nil))
            }
            Task {
                do {
                    let users = try await Livebuy.fetchBlockedUsers(shopId: shopId)
                    DispatchQueue.main.async { result(users.map(flutterBlockedUserBody)) }
                } catch {
                    let flutterError = flutterModerationFlutterError(error)
                    DispatchQueue.main.async { result(flutterError) }
                }
            }

        // MARK: - Moderation terms acceptance (moderation-terms-persistence-flutter-core)
        //
        // Device-level preference, same storage as the native view-model
        // (`UserDefaultsModerationTermsStore`: `UserDefaults.standard`, key below). Never touches
        // `Livebuy.` and never checks configure; `clearUser` does not clear it.
        // NOTE: the module as a whole is gated by the native pin (see sdk-comment-moderation-flutter-core);
        // these two cases themselves only use UserDefaults.

        case "getModerationTermsAccepted":
            result(UserDefaults.standard.bool(forKey: "lb_moderation_terms_accepted"))

        case "setModerationTermsAccepted":
            guard let accepted = args?["accepted"] as? Bool else {
                return result(FlutterError(code: "LB_ERROR", message: "setModerationTermsAccepted requires accepted", details: nil))
            }
            UserDefaults.standard.set(accepted, forKey: "lb_moderation_terms_accepted")
            result(nil)

        // comment-own-author-key-flutter-core — read-only query of the native core's in-memory own author
        // keys (recorded when this process posted a comment). Missing / non-string author → false.
        case "isOwnAuthorKey":
            let author = args?["author"] as? String
            result(Livebuy.isOwnAuthorKey(author))

        // addcart-track ④ — token 平台結帳前回報 cart token (POST /sdk/video/addcart/track).
        case "reportCartTrack":
            guard let shopId = args?["shopId"] as? String,
                  let buyNo = args?["buyNo"] as? String,
                  let trackId = args?["trackId"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "reportCartTrack requires shopId/buyNo/trackId", details: nil))
            }
            Task {
                do {
                    try await Livebuy.reportCartTrack(shopId: shopId, buyNo: buyNo, trackId: trackId)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        // auth-required-pending-action-retry — 登入後明確重試 / 放棄（token 來自 AUTH_REQUIRED 的 retry_token）
        case "retryPendingAction":
            guard let token = args?["token"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "retryPendingAction requires token", details: nil))
            }
            result(Livebuy.retryPendingAction(token: token))

        // flutter-dispatch-auth-required-dart-pending-retry-core — 經原生事件管線派發 AUTH_REQUIRED，回傳 host 是否攔截
        case "dispatchAuthRequired":
            guard let triggerAction = args?["triggerAction"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "dispatchAuthRequired requires triggerAction", details: nil))
            }
            result(Livebuy.dispatchAuthRequired(
                triggerAction: triggerAction,
                videoId: args?["videoId"] as? String,
                productId: args?["productId"] as? String,
                retryToken: args?["retryToken"] as? String,
                position: (args?["position"] as? NSNumber)?.doubleValue
            ))

        case "discardPendingAction":
            guard let token = args?["token"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "discardPendingAction requires token", details: nil))
            }
            Livebuy.discardPendingAction(token: token)
            result(nil)

        // MARK: - goods tracking (goods-await-notice-endpoints-core)

        case "setAwaitGoods":
            guard let goodsGpn = args?["goodsGpn"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "goodsGpn required", details: nil))
            }
            let awaitEnabled = args?["enabled"] as? Bool ?? false
            Task {
                do {
                    try await Livebuy.setAwaitGoods(goodsGpn: goodsGpn, enabled: awaitEnabled)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        case "setNoticeGoods":
            guard let goodsGpn = args?["goodsGpn"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "goodsGpn required", details: nil))
            }
            let noticeEnabled = args?["enabled"] as? Bool ?? false
            Task {
                do {
                    try await Livebuy.setNoticeGoods(goodsGpn: goodsGpn, enabled: noticeEnabled)
                    DispatchQueue.main.async { result(nil) }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details))
                    }
                }
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Internal — accessible to BridgeListener so it can invoke onSdkEvent.
    fileprivate static func dispatchToDart(
        eventName: String,
        params: [String: Any],
        shareContext: LBShareContext?,
        cartCallback: LBCartResultCallback?
    ) {
        guard let channel = methodChannel else { return }

        var payload: [String: Any] = [
            "eventName": eventName,
            "params": params,
        ]
        if let share = shareContext {
            payload["shareContext"] = [
                "defaultUrl": share.shareUrl,
                "defaultTitle": share.title,
            ]
        }

        DispatchQueue.main.async {
            channel.invokeMethod("onSdkEvent", arguments: payload) { reply in
                guard let cartCallback = cartCallback,
                      let map = reply as? [String: Any] else { return }
                let status = map["status"] as? String
                switch status {
                case "success":
                    let code = map["appTrackCode"] as? String ?? ""
                    cartCallback.onSuccess(appTrackCode: code)
                case "failure":
                    let code = map["errorCode"] as? String ?? "unknown"
                    let msg = map["msg"] as? String ?? ""
                    cartCallback.onFailure(errorCode: code, message: msg)
                default:
                    break  // SDK's 5s timer handles timeout
                }
            }
        }
    }
}

// MARK: - BridgeListener

/// Implements LivebuyEventListener and forwards every event to Dart via the SDK MethodChannel.
private final class BridgeListener: NSObject, LivebuyEventListener {
    private static let syncInterceptorEvents: Set<String> = [
        LBEvent.authRequired,
        LBEvent.productClick,
        LBEvent.infoCustomerService,
        LBEvent.videoShareRequest,
        // flutter-sync-interceptor-events-parity: mirror the native EventTypeRegistry (9 events).
        LBEvent.dismissRequest,
        LBEvent.serviceLinkRequest,
        LBEvent.guestNameEditRequest,
        LBEvent.eventJoinIntent,
        LBEvent.awardClaimIntent,
    ]

    func onEventTriggered(
        eventName: String,
        params: [String: Any],
        cartCallback: LBCartResultCallback?,
        shareContext: LBShareContext?
    ) -> Bool {
        LivebuyPlugin.dispatchToDart(
            eventName: eventName, params: params,
            shareContext: shareContext, cartCallback: cartCallback,
        )
        // Cart return value is unused (SDK waits on cartCallback). Notifications ignore the return.
        // Sync interceptors: assume Dart handles since listener is registered — same trade-off as the RN bridge.
        return BridgeListener.syncInterceptorEvents.contains(eventName)
    }
}

// MARK: - Event sink for player callbacks

final class LivebuyEventHandler: NSObject, FlutterStreamHandler {
    // Singleton because setStreamHandler is called once at registration; all views must share this one sink.
    static let shared = LivebuyEventHandler()
    private var eventSink: FlutterEventSink?

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    func emit(_ payload: [String: Any]) {
        // FlutterEventSink must be called on the main thread; native callbacks may arrive on background threads.
        DispatchQueue.main.async { self.eventSink?(payload) }
    }
}

// MARK: - Native view factory

final class LivebuyPlayerViewFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
    }

    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        return LivebuyFlutterPlayerView(frame: frame, viewId: viewId, messenger: messenger, args: args)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
}

// player-channel-chrome-bridge-core-flutter: the 19-field channel-chrome projection
// (channel-type-bridge-core-flutter added the 10th, `type`; product-list-bridge-core-flutter
// added the 11th, `goods`; channel-shop-intro-bridge-core-flutter added the 12th,
// `shopIntro`; guest-comment-channel-bridge-core-flutter added the 13th,
// `guestComment`; channel-diversion-bridge-core-flutter added the 14th, `diversion`;
// rb-flutter-other-goods-channel-bridge-core added the 15th, `otherGoods`;
// channel-flash-sale-flag-core-flutter added the 16th, `isFlashSale`;
// channel-notice-bridge-core-flutter added the 17th/18th, `notice`/`sysNotice`;
// flash-sale-goods-fields-flutter-core added the 19th, `saleKeywordRequired`;
// channel-shop-id-bridge-core-flutter added the 20th, `shopId`)
// compared as ONE value by the dedupe check below (not a single channel id — see
// the piggyback block in `onStateChange` for why). Mirrors
// `react-native/ios/LivebuyRNBridge.swift`'s `ChannelInfoSnapshot` shape (fields here,
// no subtitle fields; those stay in the separate `subtitleChange` piggyback
// below, which has its own independent dedupe state).
private struct ChannelChromeSnapshot: Equatable {
    let publishAt: String
    let cover: String
    let start: String
    let liveStatus: Int
    let title: String
    let serviceLink: String
    let shopName: String
    let shopLogo: String
    let shareUrl: String
    let type: Int
    let shopIntro: String
    // channel-shop-id-bridge-core-flutter: the channel's merchant id
    // (`channel.shop.id`, `LBShop.id` is a `String`). Part of the dedupe value so a
    // shopId-only change re-emits `channelChange`.
    let shopId: String
    // guest-comment-channel-bridge-core-flutter: raw `channel.guestComment`
    // permission flag. Fail-open default `1` is applied on the Dart side
    // (`_asGuestComment`) — this native struct just carries the native SDK's
    // own value through unmodified (no fail-open logic needed here; the
    // native `LBChannel.guestComment` decode already applies its own
    // fail-open default upstream of this bridge).
    let guestComment: Int
    // product-list-bridge-core-flutter: `LBProduct` (core SDK model) does not conform
    // to `Equatable` (out of this Flutter-only change's scope to add there — it would
    // touch `ios/Sources/LivebuySDK/`), so a raw `[LBProduct]` cannot be dropped into
    // this auto-synthesized `Equatable` struct. `GoodsFingerprint` is a local,
    // dedupe-only projection of the scalar fields most likely to change between two
    // `ingestChannel` snapshots; the actual emitted wire payload is built separately
    // from `ch.goods` via the existing `lbProductToBody(_:)` helper (see the emit
    // block below), NOT from this fingerprint.
    let goods: [GoodsFingerprint]
    // channel-diversion-bridge-core-flutter: raw `channel.diversion` passthrough. The Flutter
    // reference-ui container's default `onProductTap` needs this to call
    // `DefaultPlayerTemplate.handleProductTap(product:diversion:)` correctly — without it every
    // product tap fell through the dead `simulateProductTap` native round-trip (no Dart listener
    // ever consumed the resulting `productTap` event), so the product-detail / add-to-cart /
    // restock-notify sheets never opened for a `diversion == 0` channel, and a `diversion == 1`
    // channel's purchase-page URL never opened either.
    let diversion: Int
    // rb-flutter-other-goods-channel-bridge-core: cross-video recommended products
    // (`channel.other_goods`), a DIFFERENT list from `goods` above (which is the currently
    // loaded channel's OWN sellable products). Reuses the SAME `GoodsFingerprint` dedupe
    // projection `goods` uses — no new fingerprint type needed. The actual emitted wire
    // payload is built separately from `ch.otherGoods` via the existing `lbProductToBody(_:)`
    // helper (see the emit block below), NOT from this fingerprint.
    let otherGoods: [GoodsFingerprint]
    // channel-flash-sale-flag-core-flutter: raw `channel.isFlashSale` passthrough — a
    // TOP-LEVEL `LBChannel` field (NOT nested under `channel.shop`, unlike `shopIntro`/
    // `serviceLink`/`shopName`/`shopLogo` above). `true` iff the upstream `sale_type == 2`;
    // always present on the wire, independent of `type`/`liveStatus`.
    let isFlashSale: Bool
    // flash-sale-goods-fields-flutter-core: raw top-level `channel.saleKeywordRequired`
    // passthrough (same shape as `isFlashSale`). Part of the dedupe value so a flip alone
    // re-emits `channelChange`.
    let saleKeywordRequired: Bool
    // channel-notice-bridge-core-flutter: raw `channel.notice` / `channel.sysNotice`
    // free-text announcement passthrough — TOP-LEVEL `LBChannel` fields (same shape as
    // `isFlashSale` above, NOT nested under `channel.shop`). Populated at channel-load
    // time (independent of playback state), UNLIKE the pre-existing `POLL_RECEIVED`-relayed
    // `notice`/`sys_notice` which only reaches Flutter once the player reaches `.playing`.
    let notice: String
    let sysNotice: String

    init(_ channel: LBChannel) {
        publishAt = channel.publishAt
        cover = channel.cover
        start = channel.start
        liveStatus = channel.liveStatus
        title = channel.title
        serviceLink = channel.shop.serviceLink
        shopName = channel.shop.name
        shopLogo = channel.shop.logo
        shareUrl = channel.shareUrl
        type = channel.type
        goods = channel.goods.map(GoodsFingerprint.init)
        shopIntro = channel.shop.intro
        shopId = channel.shop.id
        guestComment = channel.guestComment
        diversion = channel.diversion
        otherGoods = channel.otherGoods.map(GoodsFingerprint.init)
        isFlashSale = channel.isFlashSale
        saleKeywordRequired = channel.saleKeywordRequired
        notice = channel.notice
        sysNotice = channel.sysNotice
    }
}

/// Lightweight `Equatable` fingerprint of an `LBProduct`'s dedupe-relevant scalar
/// fields, used ONLY for `ChannelChromeSnapshot`'s whole-value dedupe comparison
/// (product-list-bridge-core-flutter). Covers `id`/`name`/`price`/`stock`/`soldOut`/
/// `narrateStatus`/`beginTime`/`endTime` (plus, since flash-sale-goods-fields-flutter-core,
/// `buyingNum`/`totalBuyingNum`/`limitNum` and their spec-level counterparts) — the fields most likely to change between
/// two channel-load snapshots (a mid-stream re-fetch adding/removing/updating
/// products) — NOT a full field-by-field mirror of `LBProduct` (nested
/// `specifications`/`specOptions`/`photos` are intentionally excluded; see design.md
/// D2 risk note).
private struct GoodsFingerprint: Equatable {
    let id: String
    let name: String
    let price: Double
    let stock: Int
    let soldOut: Int
    let narrateStatus: Int
    let beginTime: Int?
    let endTime: Int?
    // flash-sale-goods-fields-flutter-core: flash-sale counts change mid-live (a viewer's
    // bid lands, the session total grows) while every field above stays the same, so they
    // are part of the dedupe value — otherwise `channelChange` / `momentStateChange` would
    // swallow the update. Spec-level counts ride along in `specCounts` (the rest of
    // `specifications` stays excluded, see above).
    let buyingNum: Int
    let totalBuyingNum: Int
    let limitNum: Int
    let specCounts: [SpecCountsFingerprint]

    init(_ product: LBProduct) {
        id = product.id
        name = product.name
        price = product.price
        stock = product.stock
        soldOut = product.soldOut
        narrateStatus = product.narrateStatus
        beginTime = product.beginTime
        endTime = product.endTime
        buyingNum = product.buyingNum
        totalBuyingNum = product.totalBuyingNum
        limitNum = product.limitNum
        specCounts = product.specifications.map(SpecCountsFingerprint.init)
    }
}

/// flash-sale-goods-fields-flutter-core: spec-level flash-sale counts, used ONLY inside
/// `GoodsFingerprint` for dedupe (`LBSpec` is not `Equatable`).
private struct SpecCountsFingerprint: Equatable {
    let id: String
    let buyingNum: Int
    let totalBuyingNum: Int
    let limitNum: Int

    init(_ spec: LBSpec) {
        id = spec.id
        buyingNum = spec.buyingNum
        totalBuyingNum = spec.totalBuyingNum
        limitNum = spec.limitNum
    }
}

// player-moment-fields-bridge-core-flutter: lightweight `Equatable` fingerprints of
// `LBNavItem`/`LBHotItem` (neither native struct conforms to `Equatable`), used ONLY for
// `MomentFieldsSnapshot`'s whole-value dedupe comparison below — mirrors `GoodsFingerprint`'s
// role for `ChannelChromeSnapshot`. The actual emitted wire payload is built separately via
// `lbNavItemToBody(_:)`/`lbHotItemToBody(_:)`, NOT from these fingerprints.
private struct NavItemFingerprint: Equatable {
    let id: String
    let cover: String
    let title: String?
    let duration: Int
    let shopName: String
    let preview: String

    init(_ item: LBNavItem) {
        id = item.id
        cover = item.cover
        title = item.title
        duration = item.duration
        shopName = item.shopName
        preview = item.preview
    }
}

private struct HotItemFingerprint: Equatable {
    let id: String
    let cover: String
    let title: String
    let duration: String
    let preview: String

    init(_ item: LBHotItem) {
        id = item.id
        cover = item.cover
        title = item.title
        duration = item.duration
        preview = item.preview
    }
}

/// player-moment-fields-bridge-core-flutter: originally the 6-field moment-state projection
/// (`viewerCount` / `isSubscribed` / `autoNextCountdownActive` / `autoNextRemainingSeconds` /
/// `nextItem` / `hotItems`) compared as ONE value by the dedupe check in
/// `LivebuyFlutterPlayerView.init`'s `onMomentStateChange` closure. Deliberately narrower than
/// native `LBPlayerMomentState`'s full 18 fields — see design.md D2's field-by-field table for
/// why only these 6 (now 8, see below) have a currently-starved Dart-side consumer. Independent
/// dedupe state from `lastChannelChromeSnapshot`/`lastSubtitleChannelId` — none of these three
/// mechanisms gate or suppress either of the others (design.md D4).
///
/// flutter-ios-moment-products-bridge-core: extended with `products`/`narratingProduct` —
/// `channelChange`'s `goods` field is a channel-LOAD-TIME-ONLY snapshot (see
/// `forwardChannelChangeToTemplate`'s doc comment in `flutter-reference-ui`), never updated as
/// `narrate_status` changes mid-stream, so it was NOT an "already established" derivation path
/// for these two fields despite this struct's original 6-field scoping assumption. Mirrors the
/// Android bridge's `MomentFieldsBridge.Snapshot` (`flutter-android-moment-products-bridge-core`,
/// archived 2026-09-10) field-for-field on the wire, via an independent (non-shared)
/// implementation. Reuses the existing `GoodsFingerprint` dedupe-projection type (already used
/// by `ChannelChromeSnapshot.goods`/`.otherGoods` below) rather than a new fingerprint type —
/// `LBProduct` itself is not `Equatable`.
private struct MomentFieldsSnapshot: Equatable {
    let viewerCount: Int
    let isSubscribed: Bool
    let autoNextCountdownActive: Bool
    let autoNextRemainingSeconds: Int
    let nextItem: NavItemFingerprint?
    let hotItems: [HotItemFingerprint]
    let products: [GoodsFingerprint]
    let narratingProduct: GoodsFingerprint?
    // rb-flutter-endscreen-live-duration — mirrors native `LBPlayerMomentState
    // .liveDurationSeconds` (added by `endscreen-live-duration-ios-core`): the raw second
    // count of this live's currently-known playback duration, sourced from
    // `StatContextStore.liveTime(videoId:)`. `nil` means no value has been obtained yet (a
    // VOD, a Player instance that has not yet received a goods-poll response, or
    // `enableStatReporting == false`) — raw second count, NOT a pre-formatted string;
    // formatting is a reference-ui concern. `Int?` is already `Equatable` for free.
    let liveDurationSeconds: Int?

    init(_ state: LBPlayerMomentState) {
        viewerCount = state.viewerCount
        isSubscribed = state.isSubscribed
        autoNextCountdownActive = state.autoNextCountdownActive
        autoNextRemainingSeconds = state.autoNextRemainingSeconds
        nextItem = state.nextItem.map(NavItemFingerprint.init)
        hotItems = state.hotItems.map(HotItemFingerprint.init)
        products = state.products.map(GoodsFingerprint.init)
        narratingProduct = state.narratingProduct.map(GoodsFingerprint.init)
        liveDurationSeconds = state.liveDurationSeconds
    }
}

// MARK: - FlutterPlatformView wrapping LivebuyPlayerViewController

final class LivebuyFlutterPlayerView: NSObject, FlutterPlatformView {
    private let playerVC: LivebuyPlayerViewController
    private let container: UIView
    private let methodChannel: FlutterMethodChannel

    // rb-flutter-subtitle-channel-bridge-core: last channel id we emitted a
    // `subtitleChange` payload for, so a same-channel state-machine tick
    // (loading→buffering→playing, …) does not re-emit. Reset naturally on a
    // real channel switch (see `flutterSubtitleShouldEmit`); no explicit
    // reset needed at unload/dispose.
    private var lastSubtitleChannelId: String?

    // player-channel-chrome-bridge-core-flutter: last channel-chrome snapshot we
    // emitted a `channelChange` payload for (ALL 20 projected fields, not just
    // channel id — an upcoming→live `liveStatus` flip keeps the same id but IS a
    // real change this event must still carry). Independent of
    // `lastSubtitleChannelId` above — the two piggybacks do not share dedupe state.
    private var lastChannelChromeSnapshot: ChannelChromeSnapshot?

    // player-moment-fields-bridge-core-flutter: last moment-fields snapshot we emitted a
    // `momentStateChange` payload for (ALL 6 projected fields). Independent dedupe state from
    // `lastChannelChromeSnapshot`/`lastSubtitleChannelId` above (design.md D4) — none of these
    // three mechanisms gate or suppress either of the others.
    private var lastMomentFieldsSnapshot: MomentFieldsSnapshot?

    // flutter-ios-auto-pip-entry: app-lifecycle observers that arm the EXISTING native
    // `requestAutoPiP()` on background — see this change's proposal.md. Mirrors the pairing
    // native `LivebuyReferenceUI.LivebuyPlayer.armAutoPiP(for:)` uses (`didEnterBackground` /
    // `willEnterForeground`), reduced in scope: this bridge does NOT replicate that
    // container's `ForegroundResumeController` / aux `PIP_STATE_CHANGE` listener (the "user
    // paused INSIDE the PiP window" deferred-resume edge case) — see design.md Decision 2 for
    // why that reduction is an explicit, documented scope call, not an oversight.
    private var bgObserver: NSObjectProtocol?
    private var fgObserver: NSObjectProtocol?
    /// Captured in `appDidEnterBackground` BEFORE `requestAutoPiP()` runs — its fallback path
    /// (`activeEngine.pause()`, when PiP isn't possible) would otherwise make `playerState`
    /// unusable as the resume signal by the time `willEnterForeground` fires.
    private var wasPlayingBeforeBackground = false

    init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger, args: Any?) {
        playerVC = LivebuyPlayerViewController()
        container = UIView(frame: frame)

        // Channel is registered here in init (not in factory) because viewId is only available at view creation time.
        methodChannel = FlutterMethodChannel(
            name: "tv.livebuy/player_\(viewId)",
            binaryMessenger: messenger
        )

        super.init()

        playerVC.onStateChange = { [weak self] state in
            let raw: String
            switch state {
            case .loading:   raw = "loading"
            case .buffering: raw = "buffering"
            case .playing:   raw = "playing"
            case .paused:    raw = "paused"
            case .ended:     raw = "ended"
            case .error:     raw = "error"
            // MARK: - decouple-ui-from-logic sub-states
            case .awaitingLive:       raw = "awaitingLive"
            case .startScreenPlaying: raw = "startScreenPlaying"
            case .endScreenShown:     raw = "endScreenShown"
            }
            LivebuyEventHandler.shared.emit(["event": "stateChange", "state": raw])

            // player-channel-chrome-bridge-core-flutter: piggyback on this
            // ALREADY-EXISTING hook to read the ALREADY-PUBLIC `channel` property (no
            // new native hook added, no ios/Sources/LivebuySDK/ change), independent of
            // the subtitle piggyback below (own dedupe state — see
            // `lastChannelChromeSnapshot`). MUST stay positioned BEFORE the subtitle
            // block's `guard ... else { return }`: that guard exits this ENTIRE closure
            // once the subtitle dedupe says "don't emit" (i.e. every tick after a
            // channel's first), which would otherwise silently skip this block on every
            // later tick — including a same-channel-id `liveStatus` flip (upcoming→live)
            // this event must still carry. Using a non-escaping `if let` (no `return`)
            // so this block's own outcome likewise never affects the subtitle block.
            if let self, let ch = self.playerVC.channel {
                let snapshot = ChannelChromeSnapshot(ch)
                if snapshot != self.lastChannelChromeSnapshot {
                    self.lastChannelChromeSnapshot = snapshot
                    LivebuyEventHandler.shared.emit([
                        "event": "channelChange",
                        "publishAt": ch.publishAt,
                        "cover": ch.cover,
                        "start": ch.start,
                        "liveStatus": ch.liveStatus,
                        "title": ch.title,
                        "serviceLink": ch.shop.serviceLink,
                        "shopName": ch.shop.name,
                        "shopLogo": ch.shop.logo,
                        "shareUrl": ch.shareUrl,
                        "type": ch.type,
                        // product-list-bridge-core-flutter: reuses the existing
                        // `lbProductToBody(_:)` helper `productTap`/`playbackProgress`
                        // already serialize `LBProduct` with — no new wire shape.
                        "goods": ch.goods.map { Self.lbProductToBody($0) },
                        // channel-shop-intro-bridge-core-flutter: shop introduction
                        // text. May legitimately be "" (merchant left it blank).
                        "shopIntro": ch.shop.intro,
                        // channel-shop-id-bridge-core-flutter: the channel's merchant
                        // id (`LBShop.id`, String). Lets the Flutter drop-in use the
                        // playing video's shop as add-to-cart `shopId` (parity with
                        // iOS `DefaultPlayerTemplate` `player?.channel?.shop.id`)
                        // instead of the `configure` shop id.
                        "shopId": ch.shop.id,
                        // guest-comment-channel-bridge-core-flutter: raw permission
                        // flag passthrough — does NOT compute `chatEnabled` here.
                        "guestComment": ch.guestComment,
                        // channel-diversion-bridge-core-flutter: raw passthrough, see
                        // `ChannelChromeSnapshot.diversion`'s own doc comment.
                        "diversion": ch.diversion,
                        // rb-flutter-other-goods-channel-bridge-core: cross-video
                        // recommended products — `other_goods[]` items are already
                        // full `LBProduct` values, so this reuses the SAME
                        // `lbProductToBody(_:)` helper `goods` above uses, no extra
                        // API call needed.
                        "otherGoods": ch.otherGoods.map { Self.lbProductToBody($0) },
                        // channel-flash-sale-flag-core-flutter: raw top-level
                        // `channel.isFlashSale` passthrough (NOT `ch.shop.isFlashSale`).
                        "isFlashSale": ch.isFlashSale,
                        // flash-sale-goods-fields-flutter-core: raw top-level
                        // `channel.saleKeywordRequired` passthrough.
                        "saleKeywordRequired": ch.saleKeywordRequired,
                        // channel-notice-bridge-core-flutter: raw top-level
                        // `channel.notice` / `channel.sysNotice` passthrough (NOT
                        // `ch.shop.notice` / `ch.shop.sysNotice`).
                        "notice": ch.notice,
                        "sysNotice": ch.sysNotice,
                    ])
                }
            }

            // rb-flutter-subtitle-channel-bridge-core: piggyback on this ALREADY-EXISTING
            // hook to read the ALREADY-PUBLIC `channel` property (no new native hook added,
            // no ios/Sources/LivebuySDK/ change). `channel` is set synchronously before
            // `configureFromChannel` runs, so it is fresh by the time any state after the
            // very first cold-start `.loading` tick fires; a still-nil channel is simply
            // skipped (self-corrects on the next tick).
            guard let self, let ch = self.playerVC.channel,
                  flutterSubtitleShouldEmit(channelId: ch.id, lastEmittedId: self.lastSubtitleChannelId)
            else { return }
            self.lastSubtitleChannelId = ch.id
            LivebuyEventHandler.shared.emit(
                flutterSubtitlePayload(isSubtitle: ch.isSubtitle, subtitleUrl: ch.subtitleUrl))
        }

        playerVC.onProductTap = { product in
            // product-bridge-data-core: emit the full field set (camelCase
            // keys per design D1) incl. nested specifications / specOptions.
            var payload = Self.lbProductToBody(product)
            payload["event"] = "productTap"
            LivebuyEventHandler.shared.emit(payload)
        }

        playerVC.onPollReceived = { resp in
            // core-flutter-poll-params：序列化完整統一 POLL_RECEIVED params（last/push（帶 kind/reply/
            // reply_color）/user/rush/win/live_end?/top?）供 flutter-ui template 路由合流 feed 與
            // chat-message-taxonomy（narrate→browse、主播/回覆/AI 角色、置頂）。保留 `liveEnd`(camel)
            // 供 flutter/lib deprecated host callback `LBPollResponse.fromMap` 相容。
            var payload: [String: Any] = ["event": "pollReceived"]
            payload.merge(LivebuyPlayerViewController.pollReceivedEventParams(resp)) { _, new in new }
            if let liveEnd = resp.liveEnd { payload["liveEnd"] = liveEnd }
            LivebuyEventHandler.shared.emit(payload)
        }

        playerVC.onError = { error in
            var payload: [String: Any] = ["event": "error"]
            switch error {
            case .restricted:       payload["type"] = "restricted"
            case .videoNotFound:    payload["type"] = "videoNotFound"
            case .invalidSignature: payload["type"] = "invalidSignature"
            case .chatRateLimited:  payload["type"] = "chatRateLimited"
            // commentsub-checkname-contract-core §8.2: chat business errors.
            case .guestNameTaken:    payload["type"] = "guestNameTaken"
            case .chatRequiresLogin: payload["type"] = "chatRequiresLogin"
            case .notLive:           payload["type"] = "notLive"
            case .sdkVersionUnsupported:
                payload["type"] = "sdk_version_unsupported"
            case .networkError(let u):
                payload["type"] = "networkError"
                payload["message"] = u.localizedDescription
            case .serverError(let code, let msg):
                payload["type"] = "serverError"
                payload["code"] = code
                payload["message"] = msg
            case .loginFailed(let code, let msg):
                // login() surfaces failures via the method-channel error path; this
                // event mapping is a fallback. No dedicated Dart union member — map
                // to serverError.
                payload["type"] = "serverError"
                payload["code"] = code
                payload["message"] = msg
            case .sdkConfigFetchFailed(let underlying):
                // Only carried inside SDK_CONFIG_LOAD_FAILED payloads; fallback for
                // switch exhaustiveness.
                payload["type"] = "networkError"
                payload["message"] = underlying?.localizedDescription ?? "config fetch failed"
            @unknown default:
                // core LBError is a non-frozen public enum — future-proof.
                payload["type"] = "serverError"
                payload["code"] = -1
                payload["message"] = "unknown error"
            }
            // flutter-bridge-forward-backend-error-code-and-replay-raw-core: raw backend
            // `error_code` (omitted when empty; Dart keeps it only for backend-originated types).
            flutterPutBackendErrorCode(flutterBackendErrorCode(of: error), into: &payload)
            LivebuyEventHandler.shared.emit(payload)
        }

        // flutter-vod-playback-progress-core — VOD-1 playback-progress forward.
        // `LivebuyPlayerViewController.onPlaybackProgressChange` already exists
        // natively (2026-06-08-vod-playback-progress-core), so this is a real
        // hook (unrelated to the onStateChange-piggybacked channelChange/subtitleChange
        // emits above, which read `channel` from the existing state-change hook instead
        // of needing a dedicated one).
        // vod-narrating-products-core-flutter: additive `products` wire key — the
        // raw, unfiltered `channel.goods` snapshot (same source core's own
        // `vodActiveProducts(products:position:)` reads), serialized via the same
        // `lbProductToBody(_:)` helper `onProductTap` uses. Dart independently
        // filters by `[beginTime, endTime)` + `position` (component-contracts
        // `Player（Flutter）VOD playback-progress 頻道與控制出口 — core bridge
        // parity`). `[weak self]` added (this closure did not previously capture
        // self) to read `self.playerVC.channel`, mirroring `onStateChange`'s
        // existing `[weak self]` capture for the same `channel` property.
        playerVC.onPlaybackProgressChange = { [weak self] progress in
            LivebuyEventHandler.shared.emit([
                "event": "playbackProgress",
                "position": progress.position,
                "duration": progress.duration,
                "isPlaying": progress.isPlaying,
                "isReplay": progress.isReplay,
                "products": (self?.playerVC.channel?.goods ?? []).map { Self.lbProductToBody($0) },
            ])
        }

        // player-moment-fields-bridge-core-flutter — a genuinely NEW, dedicated native hook
        // assignment (design D1), not a piggyback: `onMomentStateChange` is itself the
        // purpose-built hook, already firing on every real moment-state publish on iOS.
        // Originally scoped to exactly 6 fields with a currently-starved Dart-side `flutter-ui`
        // consumer (design D2) — the other 12 `LBPlayerMomentState` fields each already have an
        // established, independent Flutter derivation path and are deliberately NOT bridged
        // here. Whole-snapshot dedupe (design D4) so the high-frequency native publish (fires on
        // subtitle toggles, chat-visibility flips, product-overlay refreshes — none of which are
        // in our baseline fields) does not spam the EventChannel; a per-second countdown tick
        // DOES re-emit because `autoNextRemainingSeconds` is itself part of the snapshot.
        //
        // flutter-ios-moment-products-bridge-core — `products`/`narratingProduct` now ALSO
        // bridged (extending the snapshot from 6 to 8 fields): that "already established"
        // assumption did NOT hold for them — Flutter's only other product data source is
        // `channelChange`'s `goods`, a channel-LOAD-TIME-ONLY snapshot, never updated as
        // `narrate_status` changes mid-stream, unlike the moment-state `narratingProduct`
        // reference-ui actually needs for the LIVE 介紹中商品卡. `products` reuses the SAME
        // `Self.lbProductToBody(_:)` helper `onPlaybackProgressChange`/`onProductTap` already
        // use (always present, even empty); `narratingProduct` mirrors the `nextItem`
        // omit-when-nil convention. Mirrors the Android bridge's equivalent extension
        // (`flutter-android-moment-products-bridge-core`, archived 2026-09-10) field-for-field
        // on the wire, via an independent (non-shared) implementation.
        playerVC.onMomentStateChange = { [weak self] state in
            guard let self else { return }
            let snapshot = MomentFieldsSnapshot(state)
            guard snapshot != self.lastMomentFieldsSnapshot else { return }
            self.lastMomentFieldsSnapshot = snapshot
            var payload: [String: Any] = [
                "event": "momentStateChange",
                "viewerCount": state.viewerCount,
                "isSubscribed": state.isSubscribed,
                "autoNextCountdownActive": state.autoNextCountdownActive,
                "autoNextRemainingSeconds": state.autoNextRemainingSeconds,
                "hotItems": state.hotItems.map { Self.lbHotItemToBody($0) },
                "products": state.products.map { Self.lbProductToBody($0) },
            ]
            // `nextItem`/`narratingProduct` omitted entirely when nil (mirrors `lbProductToBody`'s
            // optional-field omission convention — no explicit-null key, design D6).
            if let next = state.nextItem {
                payload["nextItem"] = Self.lbNavItemToBody(next)
            }
            if let narrating = state.narratingProduct {
                payload["narratingProduct"] = Self.lbProductToBody(narrating)
            }
            // rb-flutter-endscreen-live-duration — omit-when-nil, mirrors nextItem/narratingProduct.
            if let liveDurationSeconds = state.liveDurationSeconds {
                payload["liveDurationSeconds"] = liveDurationSeconds
            }
            LivebuyEventHandler.shared.emit(payload)
        }

        // replay-chat-revealed-seam-core-flutter — direct closure subscription to the
        // already-existing native seam `Player.onReplayChatRevealed` (no new native SDK
        // hook, no `ios/Sources/LivebuySDK/` change). Mirrors `onPlaybackProgressChange`
        // above (NOT the `onStateChange` piggyback pattern used for
        // channelChange/subtitleChange) because this seam's fire timing (progressive
        // reveal / seek shrink / reset-to-[]) is driven by the native replay-timeline
        // scheduler on its own event-driven schedule, independent of player-state ticks.
        // Every native emit (including `[]` cleanup emits) is forwarded 1:1 — no
        // re-derived timing logic, no new dedupe state on this side (design D1/D6).
        playerVC.onReplayChatRevealed = { comments in
            LivebuyEventHandler.shared.emit([
                "event": "replayChatRevealed",
                // flutter-bridge-forward-backend-error-code-and-replay-raw-core: raw chat keys +
                // composed sentences in the current SDK language (same as CHAT_HISTORY_LOADED).
                "comments": comments.map { Self.lbCommentToBody($0) },
            ])
        }

        // flutter-ios-auto-pip-entry: thread the DECLARED-but-previously-unwired `enablePiP`
        // creation param (`flutter/lib/src/livebuy_player.dart`'s `LivebuyPlayerCore
        // .enablePiP`, always sent in `creationParams`) into the native flag it was always
        // meant to drive. `LivebuyPlayerViewController.enablePiP` already defaults to `true`,
        // so an absent/non-Bool key (older Dart caller, or a nil `args`) is a no-op — behavior
        // is unchanged for every existing call site.
        if let params = args as? [String: Any], let enablePiP = params["enablePiP"] as? Bool {
            playerVC.enablePiP = enablePiP
        }

        // flutter-ios-auto-pip-entry: arm the existing native `requestAutoPiP()` on a real
        // backgrounding — see this change's proposal.md for the full root-cause chain (this
        // bridge previously had NO code path that ever called `requestAutoPiP()`, so a Flutter
        // host backgrounding the app never entered PiP regardless of `enablePiP`). Paired with
        // `willEnterForeground` so a fallback pause (`requestAutoPiP()`'s own behavior when PiP
        // isn't possible) doesn't leave the video frozen on return — `wasPlayingBeforeBackground`
        // is captured BEFORE `requestAutoPiP()` runs, exactly like native `armAutoPiP`'s own
        // ordering comment explains, since that fallback may itself flip `playerState`.
        bgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.wasPlayingBeforeBackground = Self.shouldResumeOnForeground(
                playerState: self.playerVC.playerState)
            self.playerVC.requestAutoPiP()
        }
        fgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, self.wasPlayingBeforeBackground else { return }
            self.playerVC.play()
        }

        container.addSubview(playerVC.view)
        playerVC.view.frame = container.bounds
        playerVC.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        methodChannel.setMethodCallHandler { [weak self] call, result in
            self?.handle(call, result: result)
        }

        if let params = args as? [String: Any], let videoId = params["videoId"] as? String {
            playerVC.load(videoId: videoId)
        }
    }

    func view() -> UIView { container }

    /// flutter-ios-auto-pip-entry: remove both lifecycle observers. Idempotent (safe to call
    /// from BOTH the `"release"` method-channel case AND `deinit`) — each token is niled after
    /// removal so a second call is a no-op, mirroring native `armAutoPiP`'s own
    /// `teardownLifecycleObservers()` precedent (`ios/Sources/LivebuyReferenceUI/Container/
    /// LivebuyPlayer.swift`).
    private func teardownLifecycleObservers() {
        if let bgObserver {
            NotificationCenter.default.removeObserver(bgObserver)
            self.bgObserver = nil
        }
        if let fgObserver {
            NotificationCenter.default.removeObserver(fgObserver)
            self.fgObserver = nil
        }
    }

    deinit {
        teardownLifecycleObservers()
    }

    /// flutter-ios-auto-pip-entry: pure resume-gate decision for the `willEnterForeground`
    /// handler above — resume ONLY if the player was ACTUALLY playing (not merely non-paused,
    /// e.g. `.buffering`/`.awaitingLive`) the instant before backgrounding, mirroring native
    /// `ForegroundResumeController`'s own `isPlaying: { player?.playerState == .playing }` gate.
    /// Zero UIKit/Flutter dependency — callable from a plain XCTest given only an `LBPlayerState`
    /// (this package currently has no test target to host one; see this change's proposal.md
    /// Testability note).
    static func shouldResumeOnForeground(playerState: LBPlayerState) -> Bool {
        playerState == .playing
    }

    /// Serialize a full `LBProduct` to the Flutter bridge wire dict (camelCase keys per design D1,
    /// incl. nested specifications / specOptions). Extracted from the former inline body of
    /// `onProductTap` (vod-narrating-products-core-flutter DRY refactor, mirroring the RN iOS
    /// bridge's `lbProductToBody(_:)` precedent) so the new `products` wire key on
    /// `onPlaybackProgressChange` (above) reuses the EXACT SAME wire shape as `productTap`, instead
    /// of drifting — no behavior change to the existing `productTap` event. `price` /
    /// `originalPrice` carried as the core Double value; `originalPrice == 0` → omit (no original
    /// price). `beginTime`/`endTime`/`videoId` nil → omit. Aligned field-by-field with core
    /// `LBProduct` (23 fields). Does NOT set an `"event"` key — callers add their own.
    private static func lbProductToBody(_ product: LBProduct) -> [String: Any] {
        var body: [String: Any] = [
            "id": product.id,
            "goodsNo": product.goodsNo,
            "name": product.name,
            "price": product.price,
            "priceShow": product.priceShow,
            "originalPriceShow": product.originalPriceShow,
            "stock": product.stock,
            "pic": product.pic,
            "photos": product.photos,
            "brief": product.brief,
            // add-product-description-core-flutter: camelCase key, always present
            // (possibly ""), parallel to `brief`.
            "description": product.description,
            "goodsGpn": product.goodsGpn,
            "soldOut": product.soldOut,
            "isHot": product.isHot,
            "isOutSoon": product.isOutSoon,
            "narrateStatus": product.narrateStatus,
            // Goods conclusion fields (goods-conclusion-fields spec; native
            // LBProduct has these as defaulted props, a9d13a7).
            "canView": product.canView,
            "canBuy": product.canBuy,
            "isNarrating": product.isNarrating,
            "needLabel": product.needLabel,
            "label": product.label,
            "isAwait": product.isAwait,
            "isAwaitNotice": product.isAwaitNotice,
            "diversionUrl": product.diversionUrl,
            // live-bid-flutter-core: flash-sale keyword (camelCase, always present, possibly "").
            "saleKeyword": product.saleKeyword,
            // flash-sale-goods-fields-flutter-core: flash-sale counts (camelCase, always
            // present, 0 when none).
            "buyingNum": product.buyingNum,
            "totalBuyingNum": product.totalBuyingNum,
            "limitNum": product.limitNum,
            "specifications": product.specifications.map { spec in
                [
                    "id": spec.id,
                    "name": spec.name,
                    "specificationNo": spec.specificationNo,
                    "price": spec.price,
                    "priceShow": spec.priceShow,
                    "originalPrice": spec.originalPrice as Any,
                    "originalPriceShow": spec.originalPriceShow,
                    "stock": spec.stock,
                    "photos": spec.photos,
                    // live-bid-flutter-core: spec-level flash-sale keyword ("" when none).
                    "saleKeyword": spec.saleKeyword,
                    // flash-sale-goods-fields-flutter-core: spec-level counts (0 when none).
                    "buyingNum": spec.buyingNum,
                    "totalBuyingNum": spec.totalBuyingNum,
                    "limitNum": spec.limitNum,
                ]
            },
            "specOptions": product.specOptions.map { opt in
                ["name": opt.name, "child": opt.child]
            },
        ]
        if let op = product.originalPrice, op != 0 { body["originalPrice"] = op }
        if let bt = product.beginTime { body["beginTime"] = bt }
        if let et = product.endTime { body["endTime"] = et }
        // add-product-video-id-core-flutter: cross-video product reference
        // (other_goods[] only). nil (goods[] items) → key omitted, camelCase
        // per design D1, same "if let" omit-when-nil convention as
        // originalPrice/beginTime/endTime above.
        if let videoId = product.videoId { body["videoId"] = videoId }
        return body
    }

    /// Serialize an `LBNavItem` to the Flutter bridge wire dict (player-moment-fields-bridge-core-flutter).
    /// `id`/`cover`/`duration`/`shopName`/`preview` always present; `title` included via
    /// `if let` only when non-nil (mirrors `lbProductToBody`'s omit-when-nil convention — no
    /// explicit-null key). Does NOT set an `"event"` key — the caller adds its own.
    private static func lbNavItemToBody(_ item: LBNavItem) -> [String: Any] {
        var body: [String: Any] = [
            "id": item.id,
            "cover": item.cover,
            "duration": item.duration,
            "shopName": item.shopName,
            "preview": item.preview,
        ]
        if let title = item.title { body["title"] = title }
        return body
    }

    /// Serialize an `LBHotItem` to the Flutter bridge wire dict (player-moment-fields-bridge-core-flutter).
    /// All 5 keys always present (no optional fields on this native struct). `duration` is the
    /// pre-formatted display string (e.g. `"38:36"`), NOT a second count — raw passthrough, no
    /// interpretation (design D6). Does NOT set an `"event"` key — the caller adds its own.
    private static func lbHotItemToBody(_ item: LBHotItem) -> [String: Any] {
        [
            "id": item.id,
            "cover": item.cover,
            "title": item.title,
            "duration": item.duration,
            "preview": item.preview,
        ]
    }

    /// Serialize an `LBComment` to the Flutter bridge wire dict for the
    /// `replayChatRevealed` event (replay-chat-revealed-seam-core-flutter). Keys: `text` /
    /// `name` / `color` / `reply` / `reply_color` / `time` + `kind` (fix-flutter-comment-kind-
    /// wire-priority-core; the native SDK's already-resolved `LBMessageKind.rawValue`) + the raw
    /// chat keys and composed sentences (flutter-bridge-forward-backend-error-code-and-replay-
    /// raw-core), composed in the current SDK language at emit time. `isTop` stays omitted.
    /// Does NOT set an `"event"` key — the caller adds its own. Body: the pure file-level
    /// `flutterReplayCommentBody(_:lang:)`.
    private static func lbCommentToBody(_ c: LBComment) -> [String: Any] {
        flutterReplayCommentBody(c, lang: Livebuy.currentLanguage)
    }

    /// Serialize an `LBActiveEvent` to the Flutter bridge wire dict — EQUIVALENT to the SDK's
    /// internal `LivebuyPlayerViewController.activeEventParams(_:)` (that helper is `internal`,
    /// so it is unreachable from this separate plugin module). Mirrors the RN iOS bridge's
    /// `activeEventBody` (active-event-accessor-flutter-core). `keyword` is OMITTED when nil or
    /// empty (「無可參加 keyword」); `stayTime` is EXCLUDED (turnkey internal dwell gate, not host
    /// UI info). `award` reuses the `{type,name,code}` winner-award structure.
    private static func activeEventBody(_ event: LBActiveEvent) -> [String: Any] {
        var body: [String: Any] = [
            "id": event.id,
            "title": event.title,
            "duration": event.duration,
            "surplus": event.surplus,
            "award": event.award.map { ["type": $0.type, "name": $0.name, "code": $0.code] },
        ]
        if let keyword = event.keyword, !keyword.isEmpty { body["keyword"] = keyword }
        return body
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "load":
            // player-load-initial-seek (Flutter parity): `startAt` is an
            // optional one-shot initial-seek intent, forwarded as-is to the
            // existing `playerVC.load(videoId:startAt:)`, which owns all
            // business semantics (intro-aware consumption, live-video
            // silent-drop, one-shot apply). Pure forwarding — no logic here.
            if let videoId = args?["videoId"] as? String {
                let startAt = args?["startAt"] as? Double
                playerVC.load(videoId: videoId, startAt: startAt)
            }
            result(nil)
        // Legacy method name preserved as alias for backward compat.
        case "release":
            teardownLifecycleObservers()
            playerVC.unload()
            playerVC.view.removeFromSuperview()
            result(nil)
        case "unload":
            playerVC.unload()
            result(nil)
        case "play":
            playerVC.play()
            result(nil)
        case "pause":
            playerVC.pause()
            result(nil)
        case "setMuted":
            if let muted = args?["muted"] as? Bool { playerVC.setMuted(muted) }
            result(nil)
        // mute-preference-persist-across-session-flutter-core — read-only query
        // exit forwarding the already-public core getter `playerVC.isMuted`
        // (mirrors `LivebuyPlayerView.isMuted` on Android). Pure passthrough,
        // no new state on this side.
        case "isMuted":
            result(playerVC.isMuted)
        case "seek":
            if let s = args?["seconds"] as? Double { playerVC.seek(seconds: s) }
            result(nil)
        // flutter-vod-playback-progress-core — VOD-1 control exits. Both forward
        // directly to native methods that already exist on
        // LivebuyPlayerViewController (2026-06-08-vod-playback-progress-core);
        // the gate (`vodScrubAllowed`) is enforced natively inside `seekBy(_:)`.
        case "togglePlayPause":
            playerVC.togglePlayPause()
            result(nil)
        case "seekBy":
            if let s = args?["seconds"] as? Double { playerVC.seekBy(s) }
            result(nil)
        case "sendChat":
            if let msg = args?["message"] as? String {
                let eventId = args?["eventId"] as? Int
                Task {
                    try? await playerVC.sendChat(message: msg, eventId: eventId)
                }
            }
            result(nil)

        // MARK: - New methods per spec §Player Public methods

        case "skipStart":
            playerVC.skipStart()
            result(nil)
        case "cancelAutoNext":
            playerVC.cancelAutoNext()
            result(nil)
        case "requestEventJoin":
            if let eid = args?["eid"] as? Int, let keyword = args?["keyword"] as? String {
                playerVC.requestEventJoin(eid: eid, keyword: keyword)
            }
            result(nil)
        case "requestViewCart":
            // view-cart-event-flutter-core: 查看購物車 CTA → core seam (emit VIEW_CART).
            playerVC.requestViewCart(productId: args?["productId"] as? String)
            result(nil)
        case "reportEventStay":
            // 直播抽獎停留補登（fire-and-forget；native 自行背景送出）。
            if let eventId = args?["eventId"] as? Int {
                playerVC.reportEventStay(eventId: eventId, stayTime: args?["stayTime"] as? Int)
            }
            result(nil)
        case "activeEvents":
            // active-event-accessor-flutter-core: 直播抽獎「進行中活動」唯讀快照 accessor.
            // playerVC.activeEvents() is public ([LBActiveEvent]); serialize each to the
            // Flutter bridge wire dict. The SDK's internal
            // `LivebuyPlayerViewController.activeEventParams(_:)` is NOT public (unreachable
            // from this separate plugin module), so do the equivalent serialization here
            // (mirrors the RN iOS bridge `activeEventBody`): id / title / duration / surplus /
            // award:[{type,name,code}], keyword only when non-empty, stayTime EXCLUDED
            // (turnkey internal dwell gate). No active events → empty array.
            result(playerVC.activeEvents().map { LivebuyFlutterPlayerView.activeEventBody($0) })
        case "requestAwardClaim":
            if let winnerMap = args?["winner"] as? [String: Any],
               let winner = flutterLBWinnerFromArgs(winnerMap) {
                let email = (args?["contact"] as? [String: Any])?["email"] as? String
                let input = email.map { LBAwardClaimInput(email: $0) }
                playerVC.requestAwardClaim(winner: winner, contact: input)
            }
            result(nil)

        // guest-nickname-checkname-on-set-flutter: player-scoped 已驗證暱稱設定. checkName 成功才
        // commit（持久化 + 廣播）；結果分類經 FlutterError code 表達，Dart 端表現為 PlatformException.
        //
        // guest-nickname-verified-fails-loudly-flutter: core 不再對「沒提交暱稱」的路徑靜默返回
        // （guest-nickname-verified-fails-loudly-core），所以這裡要把 PRE-FLIGHT 失敗與 checkName
        // ROUND-TRIP 失敗分開表達 — 它們是三個不同的類別，壓成一個 code 會讓 host 對「重試」做出
        // 錯誤判斷：
        //   • NICKNAME_SET_PRECONDITION_FAILED — 請求根本沒送出（名稱 trim 後為空 / 尚未 load 任何
        //     影片）。重試同樣會失敗；host 要改的是呼叫的參數或時機。
        //   • NOT_CONFIGURED — SDK 尚未 configure(...) 成功返回。初始化缺漏，同樣沒送出任何請求。
        //   • CHECKNAME_FAILED — 請求送出了、結果未定（網路 / server error）。這一類才是可重試的。
        //
        // 兩個新 catch MUST 排在泛 catch 之前 — Swift 先寫先匹配，放在後面會被 CHECKNAME_FAILED
        // 整個吞掉（且編譯器不會提醒）。
        //
        // 型別歸屬注意（lead design.md 決策 A）：`notConfigured` 屬**獨立**的 `LBSDKError`，不是
        // `LBError` 的 case，故需要第二個 catch 子句。這是 iOS core 的既有結構（Android 的
        // NotConfigured 則住在 LBError sealed class 內）；兩端型別歸屬不同、但 wire code 必須一致，
        // MUST NOT 為了讓語法對齊而新造或搬移 error 型別。
        case "setGuestNicknameVerified":
            guard let name = args?["name"] as? String else {
                return result(FlutterError(code: "BAD_ARG", message: "name required", details: nil))
            }
            Task {
                do {
                    try await playerVC.setGuestNicknameVerified(name)
                    DispatchQueue.main.async { result(nil) }
                } catch LBError.nicknameSetPreconditionFailed {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "NICKNAME_SET_PRECONDITION_FAILED",
                                            message: "nickname set precondition failed (blank name, or no video loaded) — checkName was never sent",
                                            details: nil))
                    }
                } catch LBSDKError.notConfigured {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "NOT_CONFIGURED",
                                            message: "LivebuySDK.configure(...) has not returned successfully yet",
                                            details: nil))
                    }
                } catch LBError.guestNameTaken {
                    // The pattern catch binds no value; `guestNameTaken` has no payload, so the
                    // code recorded for that value is the one this failure produced.
                    let details = flutterBackendErrorDetails(for: LBError.guestNameTaken)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "GUEST_NAME_TAKEN", message: "nickname already taken", details: details))
                    }
                } catch {
                    let details = flutterBackendErrorDetails(for: error)
                    DispatchQueue.main.async {
                        result(FlutterError(code: "CHECKNAME_FAILED", message: error.localizedDescription, details: details))
                    }
                }
            }
        case "minimize":
            playerVC.minimize()
            result(nil)
        case "expand":
            playerVC.expand()
            result(nil)

        // MARK: - Sub-component simulate* (expand-simulate-bridge-parity)

        // These forward to the SDK's public `perform*` API (the concrete
        // sub-component views are internal — expand-simulate-bridge-parity).

        // ChatView
        case "chatView_simulateSendTap":
            if let text = args?["text"] as? String {
                let eventId = args?["eventId"] as? Int
                playerVC.performSendChat(text: text, eventId: eventId)
            }
            result(nil)
        case "chatView_simulateLoadHistoryTap":
            playerVC.performLoadChatHistory()
            result(nil)
        case "chatView_simulateEventJoinTap":
            if let eid = args?["eid"] as? Int, let keyword = args?["keyword"] as? String {
                playerVC.performJoinEvent(eid: eid, keyword: keyword)
            }
            result(nil)

        // ProductOverlayView
        case "productOverlay_simulateProductTap":
            if let map = args as? [String: Any], let p = flutterLBProductFromArgs(map) {
                playerVC.performProductTap(p)
            }
            result(nil)
        case "productOverlay_simulatePushCardDismiss":
            playerVC.performDismissPushCard()
            result(nil)
        case "productOverlay_simulatePanelToggle":
            playerVC.performToggleProductPanel()
            result(nil)

        // ProductListPanel
        case "productListPanel_simulateProductTap":
            if let map = args as? [String: Any], let p = flutterLBProductFromArgs(map) {
                playerVC.performListProductTap(p)
            }
            result(nil)
        case "productListPanel_simulateAddCart":
            if let map = args as? [String: Any],
               let pMap = map["product"] as? [String: Any],
               let p = flutterLBProductFromArgs(pMap) {
                let spec = (map["spec"] as? [String: Any]).flatMap { flutterLBSpecFromArgs($0) }
                playerVC.performAddToCart(p, selectedSpec: spec)
            }
            result(nil)
        case "productListPanel_simulateRestockNotice":
            if let map = args as? [String: Any], let p = flutterLBProductFromArgs(map) {
                playerVC.performListRestockNotice(p)
            }
            result(nil)

        // OperationPanelView
        case "operationPanel_simulateGoodsTap":          playerVC.performGoodsTap(); result(nil)
        case "operationPanel_simulateChatToggleTap":     playerVC.performChatToggle(); result(nil)
        case "operationPanel_simulateLikeTap":           playerVC.performLike(); result(nil)
        case "operationPanel_simulateShareTap":          result(playerVC.performShare())
        case "operationPanel_simulateSubtitleToggleTap": playerVC.performSubtitleToggle(); result(nil)
        case "operationPanel_simulateServiceLinkTap":    result(playerVC.performServiceLink())
        case "operationPanel_simulateMoreTap":           playerVC.performMore(); result(nil)
        case "operationPanel_simulateGuestNameEditTap":  playerVC.performGuestNameEdit(); result(nil)
        case "operationPanel_simulateSkipStartTap":      playerVC.performSkipStart(); result(nil)
        case "operationPanel_simulateBackToLiveTap":     playerVC.performBackToLive(); result(nil)

        // VideoInfoPanel
        case "videoInfoPanel_simulateSubscribeTap":      playerVC.performInfoPanelSubscribe(); result(nil)
        case "videoInfoPanel_simulateServiceLinkTap":    result(playerVC.performInfoPanelServiceLink())
        case "videoInfoPanel_simulateShopTap":           playerVC.performInfoPanelShop(); result(nil)
        case "videoInfoPanel_simulateDismiss":           playerVC.performInfoPanelDismiss(); result(nil)
        case "videoInfoPanel_simulateTabChange":
            playerVC.performInfoPanelTabChange(tab: args?["tab"] as? String ?? "info")
            result(nil)

        // EndScreenView
        case "endScreen_simulateCancelTap":
            playerVC.performEndScreenCancel()
            result(nil)
        case "endScreen_simulateHotItemTap":
            if let map = args as? [String: Any], let item = flutterLBHotItemFromArgs(map) {
                playerVC.performEndScreenHotItemTap(item)
            }
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }
}

// MARK: - Flutter bridge deserializers (expand-simulate-bridge-parity)

// product-bridge-data-core: read 0/1 flags tolerating both Bool (Dart
// `_productToMap` round-trip) and Int (raw native emit re-fed by host).
private func flutterIntFlag(_ value: Any?) -> Int {
    if let b = value as? Bool { return b ? 1 : 0 }
    if let i = value as? Int { return i }
    if let n = value as? NSNumber { return n.intValue }
    return 0
}

/// Bool — tolerate Bool, Int 0/1; absent → `fallback` (native LBProduct default,
/// goods-conclusion-fields spec).
private func flutterBoolOr(_ value: Any?, _ fallback: Bool) -> Bool {
    if let b = value as? Bool { return b }
    if let n = value as? NSNumber { return n.intValue != 0 }
    return fallback
}

private func flutterDoubleOrNil(_ value: Any?) -> Double? {
    if let d = value as? Double { return d }
    if let n = value as? NSNumber { return n.doubleValue }
    return nil
}

// `originalPrice`: absent/0 → nil ("no original price").
private func flutterOriginalPrice(_ value: Any?) -> Double? {
    guard let d = flutterDoubleOrNil(value), d != 0 else { return nil }
    return d
}

// MARK: - Subtitle-channel bridge (rb-flutter-subtitle-channel-bridge-core)
//
// Pure helpers for the `subtitleChange` EventChannel emit — zero UIKit / Flutter
// dependency so they're a thin, easily-inspected call site from the
// `onStateChange` closure. (No XCTest target exists for this SPM package today —
// see design.md Risks; kept free-function-shaped for future testability, mirroring
// the Android bridge's `SubtitleChannelBridge` JVM-tested pure object.)

/// Dedupe gate: should we (re-)emit `subtitleChange` for `channelId`, given the
/// last id we emitted for (nil on the very first emit → always true)? Re-emits
/// exactly once per distinct loaded channel id.
func flutterSubtitleShouldEmit(channelId: String, lastEmittedId: String?) -> Bool {
    channelId != lastEmittedId
}

/// Builds the `subtitleChange` EventChannel payload. `isSubtitle` is the raw
/// native Int flag (0/1); `available` on the wire is the Bool it decodes to.
func flutterSubtitlePayload(isSubtitle: Int, subtitleUrl: String) -> [String: Any] {
    ["event": "subtitleChange", "available": isSubtitle == 1, "url": subtitleUrl]
}

// MARK: - flutter-bridge-forward-backend-error-code-and-replay-raw-core
//
// Pure wire helpers (mirror the Android bridge's JVM-tested `BackendErrorCodeBridge`; this
// plugin has no iOS native unit-test target). Dart already decodes `backend_error_code` from
// player error maps and `PlatformException.details`, and the replay comment raw / composed keys
// from `replayChatRevealed`; these helpers make the plugin send them.

/// Wire key shared with the core event payloads and the Dart decoders.
let flutterBackendErrorCodeKey = "backend_error_code"

/// The non-empty backend `error_code` of `error` (`LBError.backendErrorCode`, iOS v4.30.0+), or
/// nil. Call it inside the `catch` (before hopping to the main queue): the core remembers the
/// code per error value and a later response with an equal value would overwrite it.
func flutterBackendErrorCode(of error: Error) -> String? {
    guard let code = (error as? LBError)?.backendErrorCode, !code.isEmpty else { return nil }
    return code
}

/// `FlutterError.details`: `["backend_error_code": code]` when `code` is non-empty, else nil
/// (so the details stay nil exactly as before when there is no code).
func flutterBackendErrorDetails(code: String?) -> [String: Any]? {
    guard let code = code, !code.isEmpty else { return nil }
    return [flutterBackendErrorCodeKey: code]
}

/// Same as `flutterBackendErrorDetails(code:)` for a caught error.
func flutterBackendErrorDetails(for error: Error) -> [String: Any]? {
    flutterBackendErrorDetails(code: flutterBackendErrorCode(of: error))
}

/// Adds `backend_error_code` to an error event `payload` only when `code` is non-empty.
func flutterPutBackendErrorCode(_ code: String?, into payload: inout [String: Any]) {
    guard let code = code, !code.isEmpty else { return }
    payload[flutterBackendErrorCodeKey] = code
}

// MARK: - live-bid-flutter-core — bid wire helpers

/// `placeBid` reply dict (`{buyingId, goodsId, specificationId, num}`), decoded by Dart
/// `LBBidResult.fromMap`.
func flutterBidResultBody(_ bid: LBBidResult) -> [String: Any] {
    ["buyingId": bid.buyingId, "goodsId": bid.goodsId,
     "specificationId": bid.specificationId, "num": bid.num]
}

/// One `confirmBidWin` reply item; `errorCode` omitted on success (Dart reads it as null).
func flutterBidConfirmItemBody(_ item: LBBidConfirmItem) -> [String: Any] {
    var body: [String: Any] = ["buyingId": item.buyingId]
    if let code = item.errorCode { body["errorCode"] = code }
    return body
}

/// Error wire shared by `placeBid` / `confirmBidWin` (same mapping as `addToCart`). Build it
/// inside the `catch`, before the main-queue hop (see `flutterBackendErrorCode(of:)`).
func flutterBidFlutterError(_ error: Error) -> FlutterError {
    let details = flutterBackendErrorDetails(for: error)
    if let lbError = error as? LBError {
        if case .cartAddDeduplicated = lbError {
            return FlutterError(code: "cart_add_deduplicated",
                                message: "Bid already in flight for this product.", details: nil)
        }
        if case .serverError(let code, let message) = lbError {
            return FlutterError(code: String(code), message: message, details: details)
        }
        return FlutterError(code: "LB_ERROR", message: lbError.localizedDescription, details: details)
    }
    return FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details)
}

// MARK: - sdk-comment-moderation-flutter-core — moderation wire helpers

/// `blockUser` reply dict (`{blockId, authors}`), decoded by Dart `LBBlockResult.fromMap`.
func flutterBlockResultBody(_ block: LBBlockResult) -> [String: Any] {
    ["blockId": block.blockId, "authors": block.authors]
}

/// One `fetchBlockedUsers` reply item (`{blockId, name, time}`), decoded by Dart `LBBlockedUser`.
func flutterBlockedUserBody(_ user: LBBlockedUser) -> [String: Any] {
    ["blockId": user.blockId, "name": user.name, "time": user.time]
}

/// Error wire shared by the four moderation calls. Build it inside the `catch`, before the
/// main-queue hop (see `flutterBackendErrorCode(of:)`).
func flutterModerationFlutterError(_ error: Error) -> FlutterError {
    if case LBSDKError.notConfigured = error {
        return FlutterError(code: "NOT_CONFIGURED", message: "configure() not called", details: nil)
    }
    let details = flutterBackendErrorDetails(for: error)
    if let lbError = error as? LBError, case .serverError(let code, let message) = lbError {
        return FlutterError(code: String(code), message: message, details: details)
    }
    return FlutterError(code: "LB_ERROR", message: error.localizedDescription, details: details)
}

/// `replayChatRevealed` comment dict: the 7 existing keys + raw keys `is_anonymous` /
/// `host_name` / `reply_template` / `ai_name` + comment-moderation keys `id` / `author` (all
/// omitted when nil, as in the core's `CHAT_HISTORY_LOADED` comments; `""` is kept) +
/// `composed_text` / `composed_name` / `composed_reply` (always present; equal to
/// `text` / `name` / `reply` when the raw keys are missing). `lang` is the language to compose
/// in — the caller passes `Livebuy.currentLanguage` at emit time, as the core does.
func flutterReplayCommentBody(_ c: LBComment, lang: String) -> [String: Any] {
    var item: [String: Any] = [
        "text": c.text,
        "name": c.name,
        "color": c.color,
        "reply": c.reply,
        "reply_color": c.replyColor,
        "time": c.time,
        "kind": c.kind.rawValue,
    ]
    if let anonymous = c.isAnonymous { item["is_anonymous"] = anonymous }
    if let hostName = c.hostName { item["host_name"] = hostName }
    if let replyTemplate = c.replyTemplate { item["reply_template"] = replyTemplate }
    // replay-chat-id-author-flutter-core: `ai_name` / `id` / `author`, omitted when nil (`""` is kept).
    if let aiName = c.aiName { item["ai_name"] = aiName }
    if let id = c.id { item["id"] = id }
    if let author = c.author { item["author"] = author }
    item["composed_text"] = c.composedText(lang: lang)
    item["composed_name"] = c.composedName(lang: lang)
    item["composed_reply"] = c.composedReply(lang: lang)
    return item
}

private func flutterLBProductFromArgs(_ map: [String: Any]) -> LBProduct? {
    guard let id = map["id"] as? String else { return nil }
    // product-bridge-data-core: read the full field set from the camelCase
    // bridge map; fall back only when absent (no more hardcoded 0/[]).
    // Build via the core memberwise init (core LBProduct is not Decodable).
    return LBProduct(
        id: id,
        goodsNo: map["goodsNo"] as? String ?? "",
        goodsGpn: map["goodsGpn"] as? String ?? "",
        name: map["name"] as? String ?? "",
        price: flutterDoubleOrNil(map["price"]) ?? 0,
        priceShow: map["priceShow"] as? String ?? "",
        originalPrice: flutterOriginalPrice(map["originalPrice"]),
        originalPriceShow: map["originalPriceShow"] as? String ?? "",
        stock: (map["stock"] as? NSNumber)?.intValue ?? 0,
        pic: map["pic"] as? String ?? "",
        photos: map["photos"] as? [String] ?? [],
        brief: map["brief"] as? String ?? "",
        // add-product-description-core-flutter: reverse path for simulate* test hooks,
        // same missing-key-tolerant style as `brief`. Native `LBProduct.init` declares
        // `description` right after `brief` (before `soldOut`) — Swift labeled calls must
        // match declaration order.
        description: map["description"] as? String ?? "",
        soldOut: flutterIntFlag(map["soldOut"]),
        isHot: flutterIntFlag(map["isHot"]),
        isOutSoon: flutterIntFlag(map["isOutSoon"]),
        narrateStatus: (map["narrateStatus"] as? NSNumber)?.intValue ?? 0,
        // Goods conclusion fields (goods-conclusion-fields spec): bool-tolerant,
        // absent → native LBProduct's defaulted value (a9d13a7).
        canView: flutterBoolOr(map["canView"], true),
        canBuy: flutterBoolOr(map["canBuy"], true),
        isNarrating: flutterBoolOr(map["isNarrating"], false),
        needLabel: flutterBoolOr(map["needLabel"], false),
        label: map["label"] as? String ?? "",
        isAwait: flutterIntFlag(map["isAwait"]),
        isAwaitNotice: flutterIntFlag(map["isAwaitNotice"]),
        beginTime: (map["beginTime"] as? NSNumber)?.intValue,
        endTime: (map["endTime"] as? NSNumber)?.intValue,
        diversionUrl: map["diversionUrl"] as? String ?? "",
        specifications: (map["specifications"] as? [[String: Any]] ?? [])
            .compactMap { flutterLBSpecFromArgs($0) },
        specOptions: (map["specOptions"] as? [[String: Any]] ?? []).map { opt in
            LBSpecOption(name: opt["name"] as? String ?? "",
                         child: opt["child"] as? [String] ?? [])
        },
        // add-product-video-id-core-flutter: reverse path for simulate* test
        // hooks; missing key → nil (same "as? String" tolerant convention as
        // the other optional fields above).
        videoId: map["videoId"] as? String,
        // live-bid-flutter-core: reverse path for simulate* hooks; missing → "".
        // Native init declares `saleKeyword` after `videoId`.
        saleKeyword: map["saleKeyword"] as? String ?? "",
        // flash-sale-goods-fields-flutter-core: reverse path for simulate* hooks; missing /
        // non-number → 0. Native init declares these three last (after `saleKeyword`).
        buyingNum: (map["buyingNum"] as? NSNumber)?.intValue ?? 0,
        totalBuyingNum: (map["totalBuyingNum"] as? NSNumber)?.intValue ?? 0,
        limitNum: (map["limitNum"] as? NSNumber)?.intValue ?? 0)
}

private func flutterLBWinnerFromArgs(_ map: [String: Any]) -> LBWinner? {
    guard let id = map["id"] as? String else { return nil }
    let awardMap = map["award"] as? [String: Any]
    let award = LBAward(
        type: awardMap?["type"] as? String ?? "",
        code: awardMap?["code"] as? String ?? "",
        name: awardMap?["name"] as? String ?? "")
    return LBWinner(id: id,
                    eventId: (map["eventId"] as? Int) ?? 0,
                    title: map["title"] as? String ?? "",
                    award: award)
}

private func flutterLBSpecFromArgs(_ map: [String: Any]) -> LBSpec? {
    guard let id = map["id"] as? String else { return nil }
    // product-bridge-data-core: full LBSpec field set from camelCase map.
    return LBSpec(
        id: id,
        name: map["name"] as? String ?? "",
        specificationNo: map["specificationNo"] as? String ?? "",
        price: flutterDoubleOrNil(map["price"]) ?? 0,
        priceShow: map["priceShow"] as? String ?? "",
        originalPrice: flutterOriginalPrice(map["originalPrice"]),
        originalPriceShow: map["originalPriceShow"] as? String ?? "",
        stock: (map["stock"] as? NSNumber)?.intValue ?? 0,
        photos: map["photos"] as? [String] ?? [],
        saleKeyword: map["saleKeyword"] as? String ?? "",
        // flash-sale-goods-fields-flutter-core: missing / non-number → 0.
        buyingNum: (map["buyingNum"] as? NSNumber)?.intValue ?? 0,
        totalBuyingNum: (map["totalBuyingNum"] as? NSNumber)?.intValue ?? 0,
        limitNum: (map["limitNum"] as? NSNumber)?.intValue ?? 0)
}

private func flutterLBHotItemFromArgs(_ map: [String: Any]) -> LBHotItem? {
    guard let id = map["id"] as? String else { return nil }
    // Build via the core memberwise init (core LBHotItem is not Decodable).
    return LBHotItem(
        id: id,
        cover: map["cover"] as? String ?? "",
        title: map["title"] as? String ?? "",
        duration: map["duration"] as? String ?? "00:00"
    )
}

/// Build an `LBFeaturedGood` from a Flutter-supplied host map's `"goods"` value
/// (video-linked-goods-core-flutter). Returns `nil` when [value] is not a well-shaped
/// `[String: Any]` — the caller falls back to its own default in that case.
private func flutterFeaturedGoodFromArgs(_ value: Any?) -> LBFeaturedGood? {
    guard let map = value as? [String: Any] else { return nil }
    return LBFeaturedGood(
        name: map["name"] as? String ?? "",
        pic: map["pic"] as? String ?? "",
        price: map["price"] as? String ?? "0",
        originalPrice: map["originalPrice"] as? String ?? "0",
        soldOut: map["soldOut"] as? Int ?? 0,
        stock: map["stock"] as? Int ?? 0,
        status: map["status"] as? Int ?? 1
    )
}

private func flutterLBVideoItemFromArgs(_ map: [String: Any]) -> LBVideoItem? {
    guard let id = map["id"] as? String else { return nil }
    // Build via the core memberwise init (core LBVideoItem is not Decodable).
    // Mirrors the Android bridge's `lbVideoItemFrom`: only id / type / title /
    // cover / liveStatus / urls come from the host map; the rest default.
    // `goods` (video-linked-goods-core-flutter): read from the host map when present;
    // otherwise keep the pre-existing dummy placeholder unchanged (existing-caller parity).
    return LBVideoItem(
        id: id,
        type: (map["type"] as? Int) ?? 1,
        title: map["title"] as? String ?? "",
        sessionName: nil,
        cover: map["cover"] as? String ?? "",
        preview: "",
        duration: 0,
        publishAt: "2000-01-01 00:00:00",
        watchNum: 0,
        pvNum: 0,
        liveStatus: (map["liveStatus"] as? Int) ?? 1,
        pin: 0,
        showPvNum: 0,
        liveurl: map["liveurl"] as? String ?? "",
        playbackurl: map["playbackurl"] as? String ?? "",
        previewTime: "00:00",
        showStock: false,
        goods: flutterFeaturedGoodFromArgs(map["goods"])
            ?? LBFeaturedGood(name: "", pic: "", price: "0", originalPrice: "0", soldOut: 0, stock: 0, status: 1)
    )
}

/// Serialize an `LBFeaturedGood` into the camelCase Flutter wire map (video-linked-goods-core-flutter).
private func flutterSerializeFeaturedGood(_ goods: LBFeaturedGood) -> [String: Any] {
    [
        "name": goods.name,
        "pic": goods.pic,
        "price": goods.price,
        "originalPrice": goods.originalPrice,
        "soldOut": goods.soldOut,
        "stock": goods.stock,
        "status": goods.status,
    ]
}

/// Serialize an `LBVideoItem` into the camelCase Flutter wire map shared by the
/// `fetchLatestLive` and `fetchWidget` method-channel handlers (`videos[]` entries).
private func flutterSerializeVideoItem(_ item: LBVideoItem) -> [String: Any] {
    var map: [String: Any] = [
        "id": item.id,
        "type": item.type,
        "title": item.title,
        "cover": item.cover,
        "preview": item.preview,
        "duration": item.duration,
        "publishAt": item.publishAt,
        "watchNum": item.watchNum,
        "pvNum": item.pvNum,
        "liveStatus": item.liveStatus,
        "pin": item.pin,
        "showPvNum": item.showPvNum,
        "liveurl": item.liveurl,
        "playbackurl": item.playbackurl,
        "previewTime": item.previewTime,
        "showStock": item.showStock,
    ]
    if let sessionName = item.sessionName { map["sessionName"] = sessionName }
    // video-linked-goods-core-flutter: omit the key entirely when nil (never send `NSNull`),
    // mirroring the `sessionName` convention above.
    if let goods = item.goods { map["goods"] = flutterSerializeFeaturedGood(goods) }
    return map
}

// MARK: - Widget view factory (expand-simulate-bridge-parity Tier 2)

final class LivebuyWidgetViewFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
    }

    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        return LivebuyFlutterWidgetView(frame: frame, viewId: viewId, messenger: messenger, args: args)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
}

final class LivebuyFlutterWidgetView: NSObject, FlutterPlatformView {
    private let widget: LivebuyWidgetCore
    private let methodChannel: FlutterMethodChannel

    init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger, args: Any?) {
        let shopId = (args as? [String: Any])?["shopId"] as? String ?? ""
        // The Dart side passes only `shopId` (parity with Android). Mode is a
        // rendering concern of the headless widget core — default to carousel;
        // honour an optional `mode` arg if a host ever supplies one.
        let mode: WidgetMode = ((args as? [String: Any])?["mode"] as? String) == "grid" ? .grid : .carousel
        widget = LivebuyWidgetCore(shopId: shopId, mode: mode)
        methodChannel = FlutterMethodChannel(
            name: "tv.livebuy/widget_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()
        // NOTE: an `onWidgetResponse` reverse-call (forwarding widget_color /
        // widget_bgcolor to Dart) was hand-stubbed here against a
        // `LivebuyWidgetCore.onWidgetResponse` hook that exists on NO platform SDK — it
        // never compiled. Removed (flutter-bridge-build gate). To restore, add the hook
        // to the iOS/Android SDK first (core + 4-platform parity), then re-wire.
        methodChannel.setMethodCallHandler { [weak self] call, result in
            guard let self else { return }
            let callArgs = call.arguments as? [String: Any]
            switch call.method {
            case "simulateCardTap":
                if let map = callArgs, let video = flutterLBVideoItemFromArgs(map) {
                    self.widget.simulateCardTap(video)
                }
                result(nil)
            case "simulateClose":
                self.widget.simulateClose()
                result(nil)
            case "simulateCardVisibilityChanged":
                if let map = callArgs?["video"] as? [String: Any],
                   let video = flutterLBVideoItemFromArgs(map),
                   let visible = callArgs?["visible"] as? Bool {
                    self.widget.simulateCardVisibilityChanged(video, visible: visible)
                }
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { widget }
}

// MARK: - FloatingWidget view factory (expand-simulate-bridge-parity Tier 2)

final class LivebuyFloatingWidgetViewFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
    }

    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        return LivebuyFlutterFloatingWidgetView(frame: frame, viewId: viewId, messenger: messenger, args: args)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
}

final class LivebuyFlutterFloatingWidgetView: NSObject, FlutterPlatformView {
    private let widget: FloatingWidget
    private let methodChannel: FlutterMethodChannel

    init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger, args: Any?) {
        let videoId = (args as? [String: Any])?["videoId"] as? String ?? ""
        widget = FloatingWidget(videoId: videoId)
        methodChannel = FlutterMethodChannel(
            name: "tv.livebuy/floating_widget_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()
        methodChannel.setMethodCallHandler { [weak self] call, result in
            guard let self else { return }
            switch call.method {
            case "simulateClose":
                self.widget.simulateClose()
                result(nil)
            case "simulateTap":
                self.widget.simulateTap()
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { widget }
}
