// swift-tools-version: 5.9
// Swift Package manifest for the `livebuy_flutter` iOS plugin.
//
// The iOS bridge (`Sources/livebuy_flutter/LivebuyPlugin.swift`) `import`s
// `LivebuySDK`, which is itself a Swift Package (it links the AmazonIVSPlayer
// binary XCFramework). CocoaPods cannot express a dependency on an SPM package,
// so this plugin uses Flutter's Swift Package Manager integration (enabled by
// default on current stable Flutter) and depends on the LivebuySDK package — SPM
// resolves LivebuySDK + its IVS binaryTarget for us.
//
// LivebuySDK source resolution:
//   • Flutter integrates a plugin's SPM package via a SYMLINK in the app's
//     ephemeral build dir, so a path RELATIVE to this manifest would resolve from
//     that ephemeral location (and depends on where the host app lives) — unusable
//     for a monorepo-local sibling package. So the local source is provided as an
//     ABSOLUTE path via the LIVEBUY_SDK_LOCAL_PATH env var.
//   • CI (flutter-bridge-build.yml) + local dev (example bootstrap) export
//     LIVEBUY_SDK_LOCAL_PATH=<repo>/ios to compile against monorepo source.
//   • Published consumers (no env var) resolve LivebuySDK from the distribution
//     repo over Git. Floor 4.40.1 (rn-flutter-release-prep-rn-2-21-1-flutter-2-24-1): raised from 4.40.0 — 4.40.1 is a patch (core `show_stock` missing-value default now visible, no symbol gap).
//     Previous floor 4.40.0 (rn-flutter-release-prep-rn-2-21-0-flutter-2-24-0): raised from 4.39.0 — 4.40.0 only adds Thai `th-TH`
//     (additive, no symbol gap) so Flutter hosts receive Thai on the native side (device language `th` → `th-TH`, Thai chat-room phrases, request `lang=th-TH`).
//     Previous floor 4.39.0 (rn-flutter-release-prep-rn-2-20-0-flutter-2-23-0): raised from 4.36.0 so Flutter hosts receive the 4.39.0 core
//     behaviour (foreground `/sdk/config` refresh, null-tolerant `/sdk/widget/live` URLs); not a symbol gap, 4.37.0–4.39.0 are additive in core.
//     Previous floor 4.36.0 (flutter-native-pin-4-36-0-core): the plugin calls
//     `Livebuy.reportComment` / `blockUser` / `unblockUser` / `fetchBlockedUsers` / `isOwnAuthorKey(_:)`, reads `sdkConfig.moderation`,
//     `LBComment.id` / `author` / `aiName`, `LBPushMsg.author` / `aiName`, `LBPinnedMessage.author` and `LBMessageKind.greeting`,
//     introduced in iOS v4.36.0.
//     Previous floor 4.35.0 (flutter-native-pin-4-35-0-core): the plugin calls
//     `Livebuy.configure(accessTokenProvider:shopId:memberId:memberName:…)` and builds
//     `LBAccessToken` (access-token mode, sdk-access-token-flutter-core), introduced in iOS v4.35.0.
//     Previous floor 4.33.0 (resume-after-intercept-flutter-core): the plugin calls
//     `Livebuy.resumeAfterIntercept()`, introduced in iOS v4.33.0.
//     Previous floor 4.32.0 (bridge-native-pin-4-32-0-core): the plugin calls
//     `Livebuy.placeBid` / `confirmBidWin` and reads the flash-sale fields, introduced in iOS v4.32.0.
//     Previous floor 4.30.0 (bridge-native-pin-4-30-0-core): the drop-in auto-close on
//     `advance_exhausted` needs the core that emits it (behavior floor). Previous floor 4.29.0: the bridge's `getLanguage` reads
//     `Livebuy.currentLanguage`, introduced in iOS v4.29.0 (bridge-native-pin-4-29-0-core).
//     (Previous floor 4.28.0: `configure(..., vodEndBehavior:)` / `LBVodEndBehavior`,
//     introduced in iOS v4.28.0, vod-end-loop-flutter-core.)
import PackageDescription

let livebuySDKDependency: Package.Dependency = {
    if let localPath = Context.environment["LIVEBUY_SDK_LOCAL_PATH"], !localPath.isEmpty {
        return .package(name: "LivebuySDK", path: localPath)
    }
    return .package(
        name: "LivebuySDK",
        url: "https://github.com/ariesweng/livebuy-ios-sdk.git",
        from: "4.40.1"
    )
}()

let package = Package(
    name: "livebuy_flutter",
    // Must be >= LivebuySDK's deployment target (.iOS(.v14)).
    platforms: [
        .iOS("14.0")
    ],
    products: [
        .library(name: "livebuy-flutter", targets: ["livebuy_flutter"])
    ],
    dependencies: [
        // Flutter-injected framework (provides the `Flutter` module). Resolved by
        // Flutter relative to the ephemeral symlink — keep as the template emits it.
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        livebuySDKDependency
    ],
    targets: [
        .target(
            name: "livebuy_flutter",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "LivebuySDK", package: "LivebuySDK")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
