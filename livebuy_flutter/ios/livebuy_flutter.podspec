#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint livebuy_flutter.podspec` to validate before publishing.
#
# This podspec is the CocoaPods-front-end counterpart to
# `livebuy_flutter/Package.swift` (Swift Package Manager). Both manifests build
# the SAME source tree — `livebuy_flutter/Sources/livebuy_flutter/**/*.swift` —
# so a host app can integrate `livebuy_flutter` via either Darwin dependency
# manager. See openspec/changes/add-flutter-plugin-ios-podspec/design.md for
# the rationale (mirrors Flutter's own `plugin_darwin_spm` template shape).
#
Pod::Spec.new do |s|
  s.name             = 'livebuy_flutter'
  s.version          = '2.0.1'
  s.summary          = 'Flutter plugin for Livebuy live-shopping SDK (iOS & Android).'
  s.description      = <<-DESC
Flutter plugin for Livebuy live-shopping SDK (iOS & Android).
                       DESC
  s.homepage         = 'https://github.com/livebuy/livebuy-sdk/tree/main/flutter'
  s.license          = { :type => 'UNLICENSED', :text => 'Proprietary — Livebuy. All rights reserved.' }
  s.author           = { 'Livebuy' => 'team@livebuy.tv' }
  s.source           = { :path => '.' }

  # Same source tree as the SwiftPM target in livebuy_flutter/Package.swift —
  # no forked / duplicated Swift source between the two manifests.
  s.source_files = 'livebuy_flutter/Sources/livebuy_flutter/**/*.swift'

  # iOS-only, matching flutter/pubspec.yaml (no `macos` platform key) and
  # Package.swift's `platforms: [.iOS("14.0")]`.
  s.ios.deployment_target = '14.0'

  # Standard Flutter plugin requirement, provides the `Flutter` module.
  # (SwiftPM gets the equivalent via the `FlutterFramework` package dependency
  # already declared in Package.swift.)
  s.dependency 'Flutter'

  # ───────────────────────────────────────────────────────────────────────────
  # Core headless SDK — mirrors react-native/livebuy-react-native.podspec's
  # DECIDED plan B (ios-core-cocoapods-podspec-distribution).
  #
  # `LivebuyPlugin.swift` `import LivebuySDK` and calls `Livebuy.configure(...)`,
  # so this pod must link the core `LivebuySDK` XCFramework to fully COMPILE.
  # Floor stays `~> 4.40` in rn-flutter-release-prep-rn-2-21-1-flutter-2-24-1 (4.40.1 is a patch: core `show_stock` missing-value default now visible, no symbol gap; the Android pin and SwiftPM floor are raised to 4.40.1).
  # `~> 4.40` = CocoaPods optimistic operator, [4.40.0, 5.0.0) — floor raised from 4.39 (rn-flutter-release-prep-rn-2-21-0-flutter-2-24-0): 4.40.0 only adds Thai `th-TH` (additive, no symbol gap);
  # raised so Flutter hosts receive Thai on the native side (device language `th` → `th-TH`, Thai chat-room phrases, request `lang=th-TH`).
  # Previous floor 4.39 — `~> 4.39` = [4.39.0, 5.0.0) — floor 4.39.0 (rn-flutter-release-prep-rn-2-20-0-flutter-2-23-0: raised from 4.36 so Flutter hosts
  # receive the 4.39.0 core behaviour — foreground `/sdk/config` refresh, null-tolerant `/sdk/widget/live` URLs; not a symbol gap, 4.37.0–4.39.0 are additive in core).
  # Previous floor 4.36.0 (flutter-native-pin-4-36-0-core:
  # the plugin calls `Livebuy.reportComment` / `blockUser` / `unblockUser` / `fetchBlockedUsers` / `isOwnAuthorKey(_:)`, reads
  # `sdkConfig.moderation`, `LBComment.id` / `author` / `aiName`, `LBPushMsg.author` / `aiName`, `LBPinnedMessage.author` and
  # `LBMessageKind.greeting` — iOS SDK 4.36.0+).
  # Previous floor 4.35.0 (flutter-native-pin-4-35-0-core:
  # the plugin calls `Livebuy.configure(accessTokenProvider:shopId:memberId:memberName:…)` and builds
  # `LBAccessToken` — access-token mode, iOS SDK 4.35.0+).
  # Previous floor 4.33.0 (resume-after-intercept-flutter-core:
  # the plugin calls `Livebuy.resumeAfterIntercept()`, iOS SDK 4.33.0+).
  # Previous floor 4.32.0 (bridge-native-pin-4-32-0-core:
  # the plugin calls `Livebuy.placeBid` / `confirmBidWin` and reads the flash-sale fields, iOS SDK 4.32.0+).
  # Previous floor 4.30.0 (bridge-native-pin-4-30-0-core)
  # so the drop-in auto-close on `advance_exhausted` gets the core that emits it (behavior floor; the
  # bridge also compiles against 4.29.0). Previous floor 4.29.0 because the bridge's
  # `getLanguage` reads `Livebuy.currentLanguage` (iOS v4.29.0+, i18n-language-source-ios-core;
  # bridge-native-pin-4-29-0-core). Previous floor 4.28.0: the bridge
  # passes `Livebuy.configure(..., vodEndBehavior:)` / `LBVodEndBehavior` (iOS v4.28.0+,
  # vod-end-loop-flutter-core; floor before that, 4.23.0, came from `Livebuy.retryPendingAction(token:)` /
  # `discardPendingAction(token:)`); the upper bound is aligned to the
  # major boundary introduced by the 2026-07-16 brand-casing rename (commit
  # c140f4bf), same bound the RN bridge podspec pins.
  #
  # RESOLUTION — the consumer's Podfile MUST make the `LivebuySDK` pod findable
  # (exactly like SwiftPM consumers add `.package(url:)`). There is currently NO
  # public CocoaPods spec repo; same options react-native/livebuy-react-native.podspec
  # documents:
  #   • release-attached podspec (the supported integration path):
  #       pod "LivebuySDK", :podspec =>
  #         "https://github.com/ariesweng/livebuy-ios-sdk/releases/download/<current release tag>/LivebuySDK.podspec"
  #   • local dev only (Livebuy-internal monorepo checkout):
  #       pod "LivebuySDK", :podspec => "<repo>/livebuy-ios-sdk/LivebuySDK.podspec"
  #
  # Without either, CocoaPods falls back to its default trunk source and resolves
  # whatever pod is published there under the name `LivebuySDK`. Livebuy does not
  # currently own that name on trunk, so a missing `:podspec` line is NOT a safe
  # failure: if someone else registers `LivebuySDK` on trunk, `pod install` would
  # install their pod. The host Podfile MUST therefore declare the core source
  # explicitly — the `:podspec` line above (or a Livebuy spec repo listed first in
  # the Podfile's `source` lines).
  # ───────────────────────────────────────────────────────────────────────────
  s.dependency 'LivebuySDK', '~> 4.40'

  # Flutter.framework does not contain an i386 slice, which is specific to iOS.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }

  s.swift_version = '5.9'

  # CocoaPods/Xcode 15+ privacy manifest packaging. Same PrivacyInfo.xcprivacy
  # file the SwiftPM target already ships via `.process("PrivacyInfo.xcprivacy")`
  # in Package.swift — this just adds the CocoaPods-specific packaging
  # instruction, it does not duplicate or diverge the content.
  s.resource_bundles = { 'livebuy_flutter_privacy' => ['livebuy_flutter/Sources/livebuy_flutter/PrivacyInfo.xcprivacy'] }
end
