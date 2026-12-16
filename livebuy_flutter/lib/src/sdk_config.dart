// Dart-side type definitions for SDKConfig, mirroring
// `openspec/specs/sdk-config/spec.md` §"SDKConfig DTO 結構". The native side
// (iOS / Android) owns the cache and SWR logic; Dart only receives
// serialized snapshots via `LivebuySDK.getSdkConfig()` and the
// `SDK_CONFIG_REFRESHED` / `SDK_CONFIG_LOAD_FAILED` event payloads.

import 'backend_error_code.dart';

class LBSdkVisibility {
  final bool? chat;
  final bool? productOverlay;
  final bool? activityNotification;
  final bool? endScreen;
  final bool? videoInfoPanel;

  const LBSdkVisibility({
    this.chat,
    this.productOverlay,
    this.activityNotification,
    this.endScreen,
    this.videoInfoPanel,
  });

  factory LBSdkVisibility.fromMap(Map<Object?, Object?> map) {
    return LBSdkVisibility(
      chat: map['chat'] as bool?,
      productOverlay: map['productOverlay'] as bool?,
      activityNotification: map['activityNotification'] as bool?,
      endScreen: map['endScreen'] as bool?,
      videoInfoPanel: map['videoInfoPanel'] as bool?,
    );
  }
}

class LBSdkTheme {
  final String? primaryColor;
  final double? fontScale;

  const LBSdkTheme({this.primaryColor, this.fontScale});

  factory LBSdkTheme.fromMap(Map<Object?, Object?> map) {
    final fs = map['fontScale'];
    return LBSdkTheme(
      primaryColor: map['primaryColor'] as String?,
      fontScale: fs is num ? fs.toDouble() : null,
    );
  }
}

/// Schema v1 reserves `behavior` empty; this is exposed as a `Map` for
/// forward-compat (Phase 2 will populate it via `apply-sdk-config-behavior`).
class LBSdkBehavior {
  const LBSdkBehavior();
}

/// Opaque layout settings for the `livebuy_flutter_ui` template layer.
/// SDK core does NOT interpret or validate the map contents — values are
/// passed through as-is to the template layer at Widget/Player instantiate time.
class LBSdkTemplateLayout {
  final Map<String, Object?>? player;
  final Map<String, Object?>? widget;

  const LBSdkTemplateLayout({this.player, this.widget});

  factory LBSdkTemplateLayout.fromMap(Map<Object?, Object?> map) {
    final p = map['player'];
    final w = map['widget'];
    return LBSdkTemplateLayout(
      player: p is Map ? p.cast<String, Object?>() : null,
      widget: w is Map ? w.cast<String, Object?>() : null,
    );
  }
}

/// One selectable report reason of [LBModerationConfig.reportReasons]
/// (sdk-comment-moderation-flutter-core; parity iOS `SDKConfig.Moderation.ReportReason`).
/// [id] is the value to pass to [LivebuySDK.reportComment]'s `reason` (1..5).
class LBModerationReportReason {
  final int id;
  final String label;

  const LBModerationReportReason({required this.id, required this.label});
}

/// Merchant comment-moderation settings (留言檢舉 / 封鎖), typed view of
/// `sdkConfig.extensions['moderation']` (sdk-comment-moderation-flutter-core;
/// parity iOS `SDKConfig.Moderation` / Android / RN `LBModerationConfig`).
///
/// The native config snapshot carries the raw object only inside `extensions`
/// (no separate `moderation` key), so Dart derives it in [SDKConfig.fromMap]
/// with [LBModerationConfig.fromRaw]. `extensions` stays untouched. The core
/// never blocks a call because [enabled] is `false` — showing the entry points
/// is the host's decision.
class LBModerationConfig {
  /// Wire `enabled`: Bool, Int `0`/`1` or a numeric String; missing → `false`.
  final bool enabled;

  /// Wire `contact_email`; `null` when absent or not a String.
  final String? contactEmail;

  /// Wire `terms_url`; `null` when absent or not a String.
  final String? termsUrl;

  /// Wire `report_reasons`: missing / null / non-List → `[]`; a malformed entry
  /// (no integer `id` or no String `label`) is skipped, not fatal.
  final List<LBModerationReportReason> reportReasons;

  const LBModerationConfig({
    required this.enabled,
    this.contactEmail,
    this.termsUrl,
    this.reportReasons = const [],
  });

  /// PURE: raw `extensions.moderation` → [LBModerationConfig]; `null` when
  /// [raw] is not a Map (absent key = old backend). Never throws.
  static LBModerationConfig? fromRaw(Object? raw) {
    if (raw is! Map) return null;
    final reasons = raw['report_reasons'];
    final email = raw['contact_email'];
    final terms = raw['terms_url'];
    return LBModerationConfig(
      enabled: _moderationBool(raw['enabled']),
      contactEmail: email is String ? email : null,
      termsUrl: terms is String ? terms : null,
      reportReasons: reasons is List
          ? reasons.map(_moderationReason).whereType<LBModerationReportReason>().toList()
          : const [],
    );
  }
}

int? _moderationInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

bool _moderationBool(Object? raw) {
  if (raw is bool) return raw;
  final n = _moderationInt(raw);
  return n != null && n != 0;
}

LBModerationReportReason? _moderationReason(Object? raw) {
  if (raw is! Map) return null;
  final id = _moderationInt(raw['id']);
  final label = raw['label'];
  if (id == null || label is! String) return null;
  return LBModerationReportReason(id: id, label: label);
}

class SDKConfig {
  final int schemaVersion;
  final LBSdkVisibility? visibility;
  final LBSdkTheme? theme;
  final LBSdkBehavior? behavior;
  final LBSdkTemplateLayout? layout;
  final Map<String, Object?> extensions;

  /// Typed `extensions['moderation']` (sdk-comment-moderation-flutter-core);
  /// `null` when the backend did not send it (old backend).
  final LBModerationConfig? moderation;

  const SDKConfig({
    required this.schemaVersion,
    this.visibility,
    this.theme,
    this.behavior,
    this.layout,
    this.extensions = const {},
    this.moderation,
  });

  /// SDK-built-in fallback ("no merchant settings"). Used when no cache
  /// exists AND `/sdk/config` fetch fails. Equivalent to v0.x
  /// decouple-ui-from-logic state — visibility / theme / behavior / layout all null.
  static const SDKConfig fallback = SDKConfig(schemaVersion: 1);

  factory SDKConfig.fromMap(Map<Object?, Object?> map) {
    final vis = map['visibility'];
    final theme = map['theme'];
    final beh = map['behavior'];
    final lay = map['layout'];
    final ext = (map['extensions'] as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};
    return SDKConfig(
      schemaVersion: (map['schemaVersion'] as num?)?.toInt() ?? 1,
      visibility: vis is Map ? LBSdkVisibility.fromMap(vis.cast<Object?, Object?>()) : null,
      theme: theme is Map ? LBSdkTheme.fromMap(theme.cast<Object?, Object?>()) : null,
      behavior: beh is Map ? const LBSdkBehavior() : null,
      layout: lay is Map ? LBSdkTemplateLayout.fromMap(lay.cast<Object?, Object?>()) : null,
      extensions: ext,
      moderation: LBModerationConfig.fromRaw(ext['moderation']),
    );
  }
}

/// Source values for `SDK_CONFIG_LOAD_FAILED` events. Per
/// `event-interceptor/spec.md`.
class LBSdkConfigLoadFailedSource {
  static const String configure = 'configure';
  static const String backgroundRefresh = 'background_refresh';
  static const String refresh = 'refresh';
  static const String cacheCorrupted = 'cache_corrupted';
}

class LBSdkConfigLoadFailedParams {
  final String source;
  final bool fellBackToDefault;
  final String errorCode;

  /// Raw backend `error_code` of the failed `/sdk/config` response, read from
  /// the optional `backend_error_code` key (backend-error-code-flutter-core;
  /// parity iOS `backend-error-code-ios-core`). The native core only adds the
  /// key when it has a value, so this is `null` for an older backend, for
  /// non-backend failures (network / cache corruption), for a non-String or
  /// empty value, and for native cores without backend-error-code support
  /// (4.29.x and earlier, i.e. plugin `2.11.x` and earlier). [errorCode] keeps
  /// its existing public string either way. The event params are forwarded
  /// generically, so the key reaches Dart from plugin `2.12.0` (native core
  /// `4.30.0`) — no bridge change.
  final String? backendErrorCode;

  const LBSdkConfigLoadFailedParams({
    required this.source,
    required this.fellBackToDefault,
    required this.errorCode,
    this.backendErrorCode,
  });

  factory LBSdkConfigLoadFailedParams.fromMap(Map<String, Object?> params) {
    return LBSdkConfigLoadFailedParams(
      source: params['source'] as String? ?? 'unknown',
      fellBackToDefault: params['fell_back_to_default'] as bool? ?? false,
      errorCode: params['error_code'] as String? ?? 'unknown',
      backendErrorCode: backendErrorCodeOf(params['backend_error_code']),
    );
  }
}

class LBSdkConfigRefreshedParams {
  /// `'background_refresh'` (cold start refresh) or `'refresh'` (host
  /// triggered `refreshConfig()`).
  final String source;

  /// Snapshot of `sdkConfig` immediately before the refresh. `null` only in
  /// the (currently unreachable) edge case where refresh is dispatched
  /// without a prior cached value — kept nullable for spec-schema symmetry.
  final SDKConfig? previous;

  /// Snapshot of `sdkConfig` after the refresh — the new value.
  final SDKConfig current;

  const LBSdkConfigRefreshedParams({
    required this.source,
    required this.current,
    this.previous,
  });

  factory LBSdkConfigRefreshedParams.fromMap(Map<String, Object?> params) {
    final prevRaw = params['previous'];
    final currRaw = params['current'];
    return LBSdkConfigRefreshedParams(
      source: params['source'] as String? ?? 'unknown',
      previous: prevRaw is Map
          ? SDKConfig.fromMap(prevRaw.cast<Object?, Object?>())
          : null,
      current: currRaw is Map
          ? SDKConfig.fromMap(currRaw.cast<Object?, Object?>())
          : SDKConfig.fallback,
    );
  }
}
