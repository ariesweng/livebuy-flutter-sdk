import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException, PlatformException;
import 'package:livebuy_flutter/livebuy_flutter.dart';

import 'default_activity_feed.dart';

// MARK: - 留言檢舉與封鎖（view-model 層，sdk-comment-moderation-flutter-template，parity iOS
// `DefaultModeration.swift` / Android `DefaultModeration.kt` / RN `Moderation.ts`）
//
// Zero-pixel view-model（App Store Guideline 1.2）。承載 D12 設計稿的長按選單 / 檢舉理由 / 條款同意 /
// 封鎖名單四個畫面的**狀態與動作**；文案與像素屬 reference-ui。core（`LivebuySDK.reportComment` 等）不攔端點，
// 入口是否出現只在這一層（[DefaultModeration.isModerationEnabled]）。
//
// 影子模式：被商家封鎖 / 隱藏的作者本人仍看得到自己的留言，`removed` 不會通知他——本檔 **MUST NOT**
// 提供任何「你被封鎖」狀態、outcome 或旗標。
//
// 沒有 Widget、沒有 build、不依賴 `flutter-reference-ui`：只 import `foundation`（ChangeNotifier）+
// `services`（`PlatformException` 型別，讀 `details`）+ core。對 core 的呼叫經 [ModerationService] 注入
// （預設 [DefaultModerationService] 接真實 `LivebuySDK`），條款同意經 [ModerationTermsStore] 注入。

// MARK: - Public value types

/// 被選中的留言（長按選單的對象）。
@immutable
class LBModerationTarget {
  final String commentId;

  /// 作者鍵（可能缺：自動留言 / 舊後端）。
  final String? author;

  /// 作者暱稱（供 `blocked` outcome 用）。
  final String? name;
  final String text;

  const LBModerationTarget({
    required this.commentId,
    required this.text,
    this.author,
    this.name,
  });

  @override
  bool operator ==(Object other) =>
      other is LBModerationTarget &&
      other.commentId == commentId &&
      other.author == author &&
      other.name == name &&
      other.text == text;

  @override
  int get hashCode => Object.hash(commentId, author, name, text);
}

/// 條款同意通過後要接續的動作。[enterChat] 是提前條款（進入主播放時彈出——語意為「進場」，名稱沿用舊稱；`termsConsent` 的
/// `target` 為 null）：沒有待續動作，同意後直接回 idle、留在聊天室。
enum LBModerationPendingAction { report, block, enterChat }

/// 封鎖名單畫面狀態。
sealed class LBBlockListState {
  const LBBlockListState();
}

class LBBlockListStateLoading extends LBBlockListState {
  const LBBlockListStateLoading();
}

class LBBlockListStateEmpty extends LBBlockListState {
  const LBBlockListStateEmpty();
}

class LBBlockListStateItems extends LBBlockListState {
  final List<LBBlockedUser> items;
  const LBBlockListStateItems(this.items);
}

class LBBlockListStateFailed extends LBBlockListState {
  const LBBlockListStateFailed();
}

/// 檢舉 / 封鎖流程狀態機（`idle → chatAction → [termsConsent] → reportReason → submitting → idle`；
/// `chatAction → [termsConsent] → submitting(block) → idle`；`idle → termsConsent(null, enterChat) → idle`
/// （提前條款）；`blockList(...)`）。`termsConsent` 的 `target` 只有 `enterChat` 時為 null。
sealed class LBModerationState {
  const LBModerationState();
}

class LBModerationStateIdle extends LBModerationState {
  const LBModerationStateIdle();
}

class LBModerationStateChatAction extends LBModerationState {
  final LBModerationTarget target;
  const LBModerationStateChatAction(this.target);
}

class LBModerationStateTermsConsent extends LBModerationState {
  final LBModerationTarget? target;
  final LBModerationPendingAction pending;
  const LBModerationStateTermsConsent(this.target, this.pending);
}

class LBModerationStateReportReason extends LBModerationState {
  final LBModerationTarget target;
  const LBModerationStateReportReason(this.target);
}

class LBModerationStateSubmitting extends LBModerationState {
  final LBModerationTarget target;
  final LBModerationPendingAction action;
  const LBModerationStateSubmitting(this.target, this.action);
}

class LBModerationStateBlockList extends LBModerationState {
  final LBBlockListState list;
  const LBModerationStateBlockList(this.list);
}

/// 操作結果（**不含文案**，文案在 reference-ui）。
sealed class LBModerationOutcome {
  const LBModerationOutcome();
}

class LBModerationOutcomeReported extends LBModerationOutcome {
  const LBModerationOutcomeReported();

  @override
  bool operator ==(Object other) => other is LBModerationOutcomeReported;
  @override
  int get hashCode => (LBModerationOutcomeReported).hashCode;
}

class LBModerationOutcomeBlocked extends LBModerationOutcome {
  final String? name;
  const LBModerationOutcomeBlocked(this.name);

  @override
  bool operator ==(Object other) => other is LBModerationOutcomeBlocked && other.name == name;
  @override
  int get hashCode => Object.hash(LBModerationOutcomeBlocked, name);
}

class LBModerationOutcomeUnblocked extends LBModerationOutcome {
  const LBModerationOutcomeUnblocked();

  @override
  bool operator ==(Object other) => other is LBModerationOutcomeUnblocked;
  @override
  int get hashCode => (LBModerationOutcomeUnblocked).hashCode;
}

/// 檢舉太頻繁（backend error code == `rate_limited`）。
class LBModerationOutcomeRateLimited extends LBModerationOutcome {
  const LBModerationOutcomeRateLimited();

  @override
  bool operator ==(Object other) => other is LBModerationOutcomeRateLimited;
  @override
  int get hashCode => (LBModerationOutcomeRateLimited).hashCode;
}

class LBModerationOutcomeFailed extends LBModerationOutcome {
  const LBModerationOutcomeFailed();

  @override
  bool operator ==(Object other) => other is LBModerationOutcomeFailed;
  @override
  int get hashCode => (LBModerationOutcomeFailed).hashCode;
}

// MARK: - Injected seams

/// core 四個動作的注入縫（預設 [DefaultModerationService] 接 `LivebuySDK`；測試用 `Fake*` / `Capturing*`）。
abstract class ModerationService {
  Future<void> report({
    required String videoId,
    required String commentId,
    required int reason,
    String? note,
  });
  Future<LBBlockResult> block({required String videoId, required String commentId});
  Future<void> unblock(String blockId);
  Future<List<LBBlockedUser>> fetchBlocked(String shopId);
}

/// 預設 service：直接委派真實 `LivebuySDK`（測試一律注入 fake，不會走到）。
class DefaultModerationService implements ModerationService {
  const DefaultModerationService();

  @override
  Future<void> report({
    required String videoId,
    required String commentId,
    required int reason,
    String? note,
  }) =>
      LivebuySDK.reportComment(
          videoId: videoId, commentId: commentId, reason: reason, note: note);

  @override
  Future<LBBlockResult> block({required String videoId, required String commentId}) =>
      LivebuySDK.blockUser(videoId: videoId, commentId: commentId);

  @override
  Future<void> unblock(String blockId) => LivebuySDK.unblockUser(blockId);

  @override
  Future<List<LBBlockedUser>> fetchBlocked(String shopId) =>
      LivebuySDK.fetchBlockedUsers(shopId);
}

/// 條款同意紀錄（只存裝置，後端不記錄）。[isAccepted] 可同步或非同步回傳（host 可接
/// shared_preferences / 自家儲存）；[markAccepted] 失敗 MUST NOT 讓流程中斷（view-model 已先把同意記在
/// 記憶體）。
///
/// 預設為 [NativeModerationTermsStore]（moderation-terms-persistence-flutter-template：讀寫 core 的
/// `LivebuySDK.get/setModerationTermsAccepted`，原生方法缺席時降級為記憶體）；host 注入的 store 一律優先，
/// 想要純記憶體可顯式注入 [InMemoryModerationTermsStore]。
abstract class ModerationTermsStore {
  FutureOr<bool> isAccepted();
  FutureOr<void> markAccepted();
}

/// 預設實作：只在本 Dart isolate 存活期間有效（不落地）。
class InMemoryModerationTermsStore implements ModerationTermsStore {
  bool _accepted = false;

  @override
  bool isAccepted() => _accepted;

  @override
  void markAccepted() => _accepted = true;
}

/// [NativeModerationTermsStore] 對 core 的兩個呼叫縫（預設接 `LivebuySDK`；測試注入 fake）。
abstract class ModerationTermsCore {
  Future<bool> getAccepted();
  Future<void> setAccepted(bool accepted);
}

class _DefaultModerationTermsCore implements ModerationTermsCore {
  const _DefaultModerationTermsCore();

  @override
  Future<bool> getAccepted() => LivebuySDK.getModerationTermsAccepted();

  @override
  Future<void> setAccepted(bool accepted) => LivebuySDK.setModerationTermsAccepted(accepted);
}

/// 預設實作（moderation-terms-persistence-flutter-template）：條款同意落地於裝置（iOS `UserDefaults` /
/// Android `SharedPreferences`，key `lb_moderation_terms_accepted`，與原生 view-model 同位置），冷啟動後保留。
///
/// - 記憶體快取：[markAccepted] 先設快取再寫原生；寫入失敗保留快取為已同意（本 session 不再重問），
///   不拋出（[MissingPluginException] 視為預期降級而靜默，其他失敗走 [diagnostic]）。
/// - 讀取：快取為 true 同步回 true；否則回 Future，原生回 true 才寫入快取。原生值回來前
///   view-model 視為未同意（寧可多問一次）。
/// - 降級：core 呼叫丟任何例外（舊 pin 的原生 plugin 沒有該 method → [MissingPluginException]、
///   [PlatformException]、其他）或回傳非預期值，行為等同 [InMemoryModerationTermsStore]。
class NativeModerationTermsStore implements ModerationTermsStore {
  final ModerationTermsCore _core;
  final void Function(String message, Object error) _diagnostic;
  bool _accepted = false;

  NativeModerationTermsStore({
    ModerationTermsCore? core,
    void Function(String message, Object error)? diagnostic,
  })  : _core = core ?? const _DefaultModerationTermsCore(),
        _diagnostic = diagnostic ?? _debugDiagnostic;

  static void _debugDiagnostic(String message, Object error) {
    if (kDebugMode) debugPrint('[NativeModerationTermsStore] $message: $error');
  }

  @override
  FutureOr<bool> isAccepted() {
    if (_accepted) return true;
    return _readNative();
  }

  Future<bool> _readNative() async {
    try {
      final native = await _core.getAccepted();
      if (native == true) _accepted = true;
    } catch (_) {
      // 讀取失敗 / 方法缺席：回目前快取（通常 false），視為未同意。
    }
    return _accepted;
  }

  @override
  Future<void> markAccepted() async {
    _accepted = true;
    try {
      await _core.setAccepted(true);
    } on MissingPluginException {
      // 舊 pin 的原生 plugin 沒有此 method：預期降級為記憶體。
    } catch (e) {
      _diagnostic('setModerationTermsAccepted failed', e);
    }
  }
}

// MARK: - Pure logic

/// 狀態機事件種類（公開動作各自對應一個事件）。
enum LBModerationEventType {
  openActions,
  chooseReport,
  chooseBlock,
  acceptTerms,
  declineTerms,

  /// 進入主播放：提前彈條款（是否該彈由 [shouldPromptTerms] 決定）。
  promptTermsOnEnter,
  beginReport,
  finish,
  cancel,
  openBlockList,
  blockListLoaded,
  blockListFailed,
  unblocked,
}

/// 狀態機事件（只有 [LBModerationEventType.openActions] 帶 [target]、`blockListLoaded` 帶 [items]、
/// `unblocked` 帶 [blockId]）。
@immutable
class LBModerationEvent {
  final LBModerationEventType type;
  final LBModerationTarget? target;
  final List<LBBlockedUser> items;
  final String? blockId;

  const LBModerationEvent(this.type,
      {this.target, this.items = const [], this.blockId});
}

const LBModerationState _idle = LBModerationStateIdle();

/// PURE：狀態轉移。不合法的 (state, event) 組合回傳**原狀態（同一個物件）**（no-op）。
/// 依目前狀態分派，維持單函式複雜度。
LBModerationState reduceModeration(
  LBModerationState state,
  LBModerationEvent event, {
  required bool termsAccepted,
}) {
  switch (state) {
    case LBModerationStateIdle():
      return _reduceIdle(state, event);
    case LBModerationStateChatAction():
      return _reduceChatAction(state, event, termsAccepted);
    case LBModerationStateTermsConsent():
      return _reduceTerms(state, event);
    case LBModerationStateReportReason():
      return _reduceReportReason(state, event);
    case LBModerationStateSubmitting():
      return event.type == LBModerationEventType.finish ? _idle : state;
    case LBModerationStateBlockList():
      return _reduceBlockList(state, event);
  }
}

LBModerationState _reduceIdle(LBModerationStateIdle state, LBModerationEvent event) {
  if (event.type == LBModerationEventType.openActions && event.target != null) {
    return LBModerationStateChatAction(event.target!);
  }
  if (event.type == LBModerationEventType.openBlockList) {
    return const LBModerationStateBlockList(LBBlockListStateLoading());
  }
  if (event.type == LBModerationEventType.promptTermsOnEnter) {
    return const LBModerationStateTermsConsent(null, LBModerationPendingAction.enterChat);
  }
  return state;
}

LBModerationState _reduceChatAction(
  LBModerationStateChatAction state,
  LBModerationEvent event,
  bool termsAccepted,
) {
  final target = state.target;
  switch (event.type) {
    case LBModerationEventType.cancel:
      return _idle;
    case LBModerationEventType.chooseReport:
      return termsAccepted
          ? LBModerationStateReportReason(target)
          : LBModerationStateTermsConsent(target, LBModerationPendingAction.report);
    case LBModerationEventType.chooseBlock:
      return termsAccepted
          ? LBModerationStateSubmitting(target, LBModerationPendingAction.block)
          : LBModerationStateTermsConsent(target, LBModerationPendingAction.block);
    default:
      return state;
  }
}

LBModerationState _reduceTerms(
    LBModerationStateTermsConsent state, LBModerationEvent event) {
  if (event.type == LBModerationEventType.declineTerms ||
      event.type == LBModerationEventType.cancel) {
    return _idle;
  }
  if (event.type != LBModerationEventType.acceptTerms) return state;
  return resumeAfterTerms(state);
}

/// PURE：條款同意後接續的狀態。`enterChat` 回 idle（沒有待續動作）；`report` / `block` 缺 target（不應發生）
/// 時維持原狀態。
@visibleForTesting
LBModerationState resumeAfterTerms(LBModerationStateTermsConsent state) {
  final target = state.target;
  switch (state.pending) {
    case LBModerationPendingAction.enterChat:
      return _idle;
    case LBModerationPendingAction.report:
      return target == null ? state : LBModerationStateReportReason(target);
    case LBModerationPendingAction.block:
      return target == null
          ? state
          : LBModerationStateSubmitting(target, LBModerationPendingAction.block);
  }
}

/// PURE：「已同意」的有效判定——host 自己處理條款（`hostManaged`）視為已同意，否則看裝置紀錄。所有可能
/// 進入 `termsConsent` 的路徑都經它。
@visibleForTesting
bool effectiveTermsAccepted(LBModerationTermsMode mode, bool stored) =>
    mode == LBModerationTermsMode.hostManaged || stored;

/// PURE：是否該在「進入主播放」時提前彈條款。只有 idle（不打斷其他 sheet / 對話框）、商家啟用、
/// 尚未（有效）同意、本 session 未拒絕過、已進入主播放（標準化狀態 `playing`）時為 true。
@visibleForTesting
bool shouldPromptTerms({
  required bool enabled,
  required bool termsAccepted,
  required bool declinedThisSession,
  required bool enteredMainPlayback,
  required LBModerationState state,
}) =>
    state is LBModerationStateIdle &&
    enabled &&
    !termsAccepted &&
    !declinedThisSession &&
    enteredMainPlayback;

/// PURE：由標準化播放狀態推導「是否已進入主播放」。`playing` 為真；`loading`／`startScreenPlaying`（片頭）／
/// `awaitingLive`（直播預告倒數）為假；其他（`buffering`／`paused`／`ended`／`error` 等）維持原值。
@visibleForTesting
bool nextEnteredMainPlayback({required bool current, required String canonicalState}) {
  switch (canonicalState) {
    case 'playing':
      return true;
    case 'loading':
    case 'startScreenPlaying':
    case 'awaitingLive':
      return false;
    default:
      return current;
  }
}

/// PURE：這次狀態轉移是不是使用者對條款的「拒絕」——只有明確按「暫不同意」（`declineTerms`，含檢舉 / 封鎖
/// 流程中的暫不同意）才算。同意、`cancel()` 關閉、換片 `reset()` 蓋掉都不算。
@visibleForTesting
bool isTermsRefusal(
    LBModerationState from, LBModerationEventType event, LBModerationState to) =>
    from is LBModerationStateTermsConsent &&
    to is LBModerationStateIdle &&
    event == LBModerationEventType.declineTerms;

LBModerationState _reduceReportReason(
    LBModerationStateReportReason state, LBModerationEvent event) {
  switch (event.type) {
    case LBModerationEventType.beginReport:
      return LBModerationStateSubmitting(state.target, LBModerationPendingAction.report);
    case LBModerationEventType.cancel:
      return _idle;
    default:
      return state;
  }
}

LBModerationState _reduceBlockList(
    LBModerationStateBlockList state, LBModerationEvent event) {
  if (event.type == LBModerationEventType.cancel) return _idle;
  final list = state.list;
  if (list is LBBlockListStateLoading) {
    if (event.type == LBModerationEventType.blockListLoaded) {
      return LBModerationStateBlockList(_itemsOrEmpty(event.items));
    }
    if (event.type == LBModerationEventType.blockListFailed) {
      return const LBModerationStateBlockList(LBBlockListStateFailed());
    }
  }
  if (list is LBBlockListStateItems && event.type == LBModerationEventType.unblocked) {
    final rest = list.items.where((u) => u.blockId != event.blockId).toList();
    return LBModerationStateBlockList(_itemsOrEmpty(rest));
  }
  return state;
}

LBBlockListState _itemsOrEmpty(List<LBBlockedUser> items) => items.isEmpty
    ? const LBBlockListStateEmpty()
    : LBBlockListStateItems(List.unmodifiable(items));

/// PURE：從錯誤物件取出後端原始 `error_code`——與 core 同一規則（非空字串才算）：
/// typed [LBError] 讀 [LBError.backendErrorCode]；raw [PlatformException]（`rate_limited` 的
/// `LB_ERROR`、`NOT_CONFIGURED`）讀 `details['backend_error_code']`。core 的
/// `backendErrorCodeFromDetails` 是 `src/` 內部 helper（未從 `livebuy_flutter.dart` 匯出），本套件不 deep import
/// 另一個套件的 `src/`，故在此以同規則的本地純函式實作（見 design Risks）。
String? moderationBackendErrorCode(Object? error) {
  final String? raw;
  if (error is LBError) {
    raw = error.backendErrorCode;
  } else if (error is PlatformException) {
    final details = error.details;
    final value = details is Map ? details['backend_error_code'] : null;
    raw = value is String ? value : null;
  } else {
    raw = null;
  }
  return (raw != null && raw.isNotEmpty) ? raw : null;
}

/// PURE：錯誤 → outcome。`rate_limited` 必須讀 backend error code；本機理由越界（`LBErrorServer(400)`，無
/// backend code）、沒有 backend code 的聊天限流錯誤與其他錯誤一律歸 failed。
LBModerationOutcome moderationOutcomeForError(Object? error) =>
    moderationBackendErrorCode(error) == 'rate_limited'
        ? const LBModerationOutcomeRateLimited()
        : const LBModerationOutcomeFailed();

/// PURE：訊息層級的可檢舉判定——只有一般觀眾留言（`kind == 'comment'`）且帶非空 id。
bool isReportableMessage(String? kind, String? commentId) =>
    kind == 'comment' && (commentId ?? '').isNotEmpty;

/// PURE：訊息層級要寫進 feed 列的 moderation 身分；不可檢舉的 kind 一律 `(null, null)`。
({String? commentId, String? author}) moderationIdentity(
    String? kind, String? id, String? author) {
  if (kind != 'comment') return (commentId: null, author: null);
  return (commentId: (id ?? '').isNotEmpty ? id : null, author: author);
}

/// PURE：feed 列是否為可檢舉 / 封鎖的一般觀眾留言（與「商家是否啟用 moderation」無關）。
bool isReportableFeedItem(LBFeedItem item) =>
    item.kind == LBFeedKind.chat &&
    !item.isHost &&
    !item.isAI &&
    (item.commentId ?? '').isNotEmpty;

/// PURE：這一列能否開長按選單（comment-moderation-own-comment-flutter-template；parity iOS / Android / RN
/// `canOpen`）。入口啟用、可檢舉、且作者鍵不是自己的才可長按。`&&` 短路：入口未啟用或不可檢舉時**不呼叫**
/// [isOwnAuthor]。[author] 缺（null）時仍照樣傳給 [isOwnAuthor]，由它決定（預設實作回 false）。
@visibleForTesting
bool canOpen(
  bool enabled,
  bool reportable,
  String? author,
  bool Function(String? author) isOwnAuthor,
) =>
    enabled && reportable && !isOwnAuthor(author);

/// 非同步探測「這個作者鍵是不是自己的」：預設呼叫 core `LivebuySDK.isOwnAuthorKey`（它本身不丟例外：缺方法 /
/// 失敗 / 非布林皆 false，測試環境缺原生 plugin 時也安靜）。
typedef OwnAuthorProbe = Future<bool> Function(String author);

const int _ownAuthorCacheLimit = 1000;

/// 「自己的作者鍵」結果快取（comment-moderation-own-comment-flutter-template D1）。
///
/// core 的查詢是 Future（method channel 非同步），而 [DefaultModeration.canOpenActions] 是同步——所以 view-model
/// 對每個出現在 feed 的 `author` 非同步探測一次，結果存這裡，[isOwn] 同步讀。**沒命中一律當「不是自己的」**
/// （行為同改動前）。
///
/// - 探測失敗（同步丟錯 / Future 失敗 / 非布林）一律當 false，不拋出、不產生 unhandled error。
/// - 同一 author 同時只有一個 in-flight；in-flight 期間再要求重查（[refresh]）會在該次結束後補查一次，
///   避免「探測啟動後、原生才記下作者鍵」的結果過期。
/// - 結果有變（false/缺 → true 或相反）才呼叫 onChange。[clear] 之後，清空前啟動的探測結果丟棄（epoch）。
/// - 數量上限 [limit]（預設 1000），超過淘汰最舊（與 RN 版相同）。
class OwnAuthorCache {
  final OwnAuthorProbe _probe;
  final void Function() _onChange;
  final int _limit;
  // LinkedHashMap：插入序即新舊序（settle 時先 remove 再 put，使剛探測完的排最新）。
  final Map<String, bool> _known = <String, bool>{};
  final Set<String> _inFlight = <String>{};
  final Set<String> _requeue = <String>{};
  int _epoch = 0;

  OwnAuthorCache(this._probe, this._onChange, {int limit = _ownAuthorCacheLimit}) : _limit = limit;

  /// 同步讀：只有探測結果為 true 才回 true（缺 / 未命中 / false 皆 false）。
  bool isOwn(String? author) => author != null && _known[author] == true;

  /// 新 feed 項目的作者鍵：空白 / 已有結果 / 探測進行中 → 忽略，否則啟動一次探測。
  void observe(String? author) {
    if (author == null || author.trim().isEmpty) return;
    if (_known.containsKey(author) || _inFlight.contains(author)) return;
    _start(author);
  }

  /// 自己送出留言成功後：對所有尚非 true 的作者鍵（含探測進行中者）重查（原生是在成功那一刻才新增作者鍵）。
  void refresh() {
    _requeue.addAll(_inFlight); // 啟動在「記錄」之前的探測可能過期
    for (final entry in List.of(_known.entries)) {
      if (!entry.value) _request(entry.key);
    }
  }

  /// 登出 / `clearUser()`：清空所有結果並丟棄進行中的探測。回傳是否有 true 被清掉。
  bool clear() {
    final hadOwn = _known.values.any((v) => v);
    _epoch += 1;
    _known.clear();
    _inFlight.clear();
    _requeue.clear();
    return hadOwn;
  }

  void _request(String author) {
    if (_inFlight.contains(author)) {
      _requeue.add(author);
      return;
    }
    _start(author);
  }

  void _start(String author) {
    final epoch = _epoch;
    _inFlight.add(author);
    Future<Object?> pending;
    try {
      pending = Future<Object?>.value(_probe(author));
    } catch (_) {
      pending = Future<Object?>.value(false);
    }
    pending.then(
      (v) => _settle(author, epoch, v == true),
      onError: (Object _) => _settle(author, epoch, false),
    );
  }

  void _settle(String author, int epoch, bool own) {
    if (epoch != _epoch) return;
    _inFlight.remove(author);
    final before = _known[author] == true;
    _known.remove(author);
    _known[author] = own;
    if (_known.length > _limit) _known.remove(_known.keys.first);
    if (_requeue.remove(author)) _start(author);
    if (before != own) _onChange();
  }
}

/// PURE：補充說明去頭尾空白，空字串 → null（超過 200 字由原生截斷）。
String? normalizedModerationNote(String? note) {
  final trimmed = note?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

/// PURE：`poll.removed` → 留言 id 集合；非 List / 非字串元素 / 空字串略過。
Set<String> removedIdsOf(Object? raw) {
  if (raw is! List) return <String>{};
  return {
    for (final v in raw)
      if (v is String && v.isNotEmpty) v,
  };
}

/// PURE：config 快照 → moderation config。優先用已衍生的 `moderation`，否則自 `extensions['moderation']`
/// 衍生（直接以建構子組出的 [SDKConfig] 只帶 `extensions`）。缺 → null（入口關閉）。
LBModerationConfig? moderationConfigOf(SDKConfig? config) {
  if (config == null) return null;
  return config.moderation ?? LBModerationConfig.fromRaw(config.extensions['moderation']);
}

/// PURE：兩份 moderation config 內容是否相同（`SDK_CONFIG_REFRESHED` 去重通知用）。
bool moderationConfigEquals(LBModerationConfig? a, LBModerationConfig? b) {
  if (a == null || b == null) return a == null && b == null;
  if (a.enabled != b.enabled ||
      a.contactEmail != b.contactEmail ||
      a.termsUrl != b.termsUrl ||
      a.reportReasons.length != b.reportReasons.length) {
    return false;
  }
  for (var i = 0; i < a.reportReasons.length; i++) {
    if (a.reportReasons[i].id != b.reportReasons[i].id ||
        a.reportReasons[i].label != b.reportReasons[i].label) {
      return false;
    }
  }
  return true;
}

String? _nonEmpty(String? s) => (s == null || s.isEmpty) ? null : s;

// MARK: - View-model

/// 留言檢舉 / 封鎖 view-model（`template.moderation`）。自己是 `ChangeNotifier`（比照 `DefaultBidWon`），
/// 每次真的變更通知一次（diff-then-notify）。非同步動作回傳 Future，由 reference-ui 直接呼叫（不必 await）。
class DefaultModeration extends ChangeNotifier {
  final ModerationService _service;
  final ModerationTermsStore _termsStore;
  final LBModerationConfig? Function() _configProvider;
  final String Function() _videoIdProvider;
  final String Function() _shopIdProvider;
  final void Function(Set<String> authors, Set<String> commentIds) _removeFromFeed;

  /// 條款模式（每次要決定時才讀，不快取：host 可能重呼 `configure`）。預設讀 core
  /// `LivebuySDK.moderationTermsMode`。
  final LBModerationTermsMode Function() _termsModeProvider;

  /// comment-moderation-own-comment-flutter-template — 同步判斷「作者鍵是不是自己的」（預設讀 [_ownAuthors]
  /// 的探測快取；未命中 → false）與其快取。只注入 `isOwnAuthor` 而不注入 `ownAuthorProbe` 時不做任何探測。
  late final bool Function(String? author) _isOwnAuthor;
  late final OwnAuthorCache _ownAuthors;
  final bool _probesOwnAuthors;
  bool _disposed = false;

  LBModerationState _state = _idle;
  LBModerationOutcome? _lastOutcome;
  bool _termsAccepted = false;

  /// 裝置同意紀錄是否已讀完（同步 store 立即為 true；非同步 store 回來——成功或失敗——才為 true）。
  /// 提前條款要等讀完才判定，避免已同意的使用者在原生值回來前看到一閃而過的條款。
  bool _termsLoaded = false;

  /// 播放器是否已進入主播放（由 template 經 [handlePlayerState] 餵入標準化播放狀態推導；換片 [reset] 清除）。
  /// 提前條款只能在已進入主播放後跳出；與 [_termsLoaded] 兩者皆滿足才提示。
  bool _enteredMainPlayback = false;

  /// session = 一次播放器開啟（[beginPlayerSession] 重置；就地換片不重置）。使用者在本 session 內明確按過
  /// 「暫不同意」→ 不再提前詢問；不持久化。
  bool _declinedTermsThisSession = false;

  /// 本 session 已檢舉成功的留言 id，供新進（直播回聲 / 回放重建 / 還原快照）列過濾。
  final Set<String> _reportedCommentIds = <String>{};

  /// 本 session 已封鎖的作者鍵（blockId → authors），供換片還原快照 / 回放重建 / 即時 push 過濾。
  final Map<String, Set<String>> _blockedAuthorsByBlockId = {};

  /// [removeFromFeed]：封鎖成功後清畫面（template 轉給 `feed.removeChat`）。[videoIdProvider] /
  /// [shopIdProvider] 讀「當下」影片 id / 頻道商家 id（template 的 `currentVideoId` / `channelShopId`）。
  DefaultModeration({
    ModerationService? service,
    ModerationTermsStore? termsStore,
    LBModerationConfig? Function()? configProvider,
    String Function()? videoIdProvider,
    String Function()? shopIdProvider,
    void Function(Set<String> authors, Set<String> commentIds)? removeFromFeed,
    bool Function(String? author)? isOwnAuthor,
    OwnAuthorProbe? ownAuthorProbe,
    LBModerationTermsMode Function()? termsModeProvider,
  })  : _service = service ?? const DefaultModerationService(),
        _termsStore = termsStore ?? NativeModerationTermsStore(),
        _configProvider = configProvider ?? (() => null),
        _videoIdProvider = videoIdProvider ?? (() => ''),
        _shopIdProvider = shopIdProvider ?? (() => ''),
        _removeFromFeed = removeFromFeed ?? ((_, __) {}),
        _termsModeProvider = termsModeProvider ?? (() => LivebuySDK.moderationTermsMode),
        _probesOwnAuthors = isOwnAuthor == null || ownAuthorProbe != null {
    _ownAuthors = OwnAuthorCache(ownAuthorProbe ?? LivebuySDK.isOwnAuthorKey, _onOwnAuthorChanged);
    _isOwnAuthor = isOwnAuthor ?? _ownAuthors.isOwn;
    _loadTermsAccepted();
  }

  // MARK: State

  LBModerationState get state => _state;

  /// 最近一次操作結果；reference-ui 顯示後呼叫 [clearOutcome]。
  LBModerationOutcome? get lastOutcome => _lastOutcome;

  // MARK: Config-derived flags

  /// 入口總開關：只有 `sdkConfig.moderation?.enabled == true` 才為 true（缺 / false 全部關閉）。
  /// **不**依 `contactEmail` 是否為空另設分支。
  bool get isModerationEnabled => _configProvider()?.enabled == true;

  /// 直播底部列 ⋯ 鈕（取代分享鈕、分享收進選單）只在啟用時顯示。
  bool get showsMoreButton => isModerationEnabled;

  String? get contactEmail => _nonEmpty(_configProvider()?.contactEmail);

  String? get termsUrl => _nonEmpty(_configProvider()?.termsUrl);

  List<LBModerationReportReason> get reportReasons =>
      _configProvider()?.reportReasons ?? const [];

  /// 有效同意：裝置已同意，或 host 自己處理條款（`hostManaged`）。
  bool get hasAcceptedTerms => _effectiveTermsAccepted;

  bool get _effectiveTermsAccepted =>
      effectiveTermsAccepted(_termsModeProvider(), _termsAccepted);

  /// 這一列能否開長按選單：啟用 **且** 為一般觀眾留言 **且** 作者鍵不是自己的（[canOpen]）。同步；
  /// 「是不是自己的」讀探測結果快取，未命中保守視為非自己（見 [OwnAuthorCache]）。
  bool canOpenActions(LBFeedItem item) => canOpen(
        isModerationEnabled,
        isReportableFeedItem(item),
        item.kind == LBFeedKind.chat ? item.author : null,
        _isOwnAuthor,
      );

  // MARK: Own-author probing（@internal，由 template 接線）

  /// 新進 feed 的留言作者鍵：入口啟用時才探測（未啟用不增加 channel 往返）。
  @internal
  void observeAuthor(String? author) {
    if (!_probesOwnAuthors || !isModerationEnabled) return;
    _ownAuthors.observe(author);
  }

  /// 一批作者鍵（還原快照 / 入口啟用時補探測）。
  @internal
  void observeAuthors(Iterable<String?> authors) {
    for (final a in authors) {
      observeAuthor(a);
    }
  }

  /// 自己送出留言成功（`VIDEO_COMMENT`）→ 對尚非自己的作者鍵重查。
  @internal
  void refreshOwnAuthors() {
    if (!_probesOwnAuthors || !isModerationEnabled) return;
    _ownAuthors.refresh();
  }

  /// 登出 / `clearUser()`（`AUTH_STATE_CHANGED` `logged_out`）→ 清空探測結果；有 true 被清掉才通知。
  @internal
  void clearOwnAuthors() {
    if (_ownAuthors.clear()) _onOwnAuthorChanged();
  }

  void _onOwnAuthorChanged() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// @internal template 在 config 刷新後通知入口旗標已變。
  @internal
  void notifyConfigChanged() => notifyListeners();

  // MARK: Chat action → report / block

  /// 長按留言 → 選單。未啟用或不可檢舉 → no-op。
  void openActions(LBFeedItem item) {
    if (!canOpenActions(item)) return;
    final target = LBModerationTarget(
      commentId: item.commentId!,
      author: item.author,
      name: item.userName,
      text: item.text,
    );
    _lastOutcome = null;
    _apply(LBModerationEvent(LBModerationEventType.openActions, target: target));
  }

  /// 本 session 是否已明確拒絕過提前條款。
  @visibleForTesting
  bool get declinedTermsThisSession => _declinedTermsThisSession;

  /// 已進入主播放（最近一次推導）。
  @visibleForTesting
  bool get hasEnteredMainPlayback => _enteredMainPlayback;

  /// template 收到標準化播放狀態通知時呼叫：更新「是否已進入主播放」，並在 `playing` 通知的**每一次**判定
  /// 提前條款（`paused`／`buffering`／`ended`／`error` 只維持旗標、不判定）。
  @internal
  void handlePlayerState(String canonicalState) {
    if (_disposed) return;
    _enteredMainPlayback =
        nextEnteredMainPlayback(current: _enteredMainPlayback, canonicalState: canonicalState);
    if (canonicalState == 'playing') evaluateEntryPrompt();
  }

  /// 進入主播放時由 [handlePlayerState] 呼叫（回到 idle、同意紀錄讀完也會再判定）：商家啟用、尚未同意、
  /// `sdkManaged`、本 session 未拒絕過、已進入主播放時，進 `termsConsent(null, enterChat)`。非 idle 時不打斷。
  @internal
  void evaluateEntryPrompt() {
    if (_disposed || !_termsLoaded || _state is! LBModerationStateIdle) return;
    if (_declinedTermsThisSession || _effectiveTermsAccepted) return;
    final prompt = shouldPromptTerms(
      enabled: isModerationEnabled,
      termsAccepted: false,
      declinedThisSession: false,
      enteredMainPlayback: _enteredMainPlayback,
      state: _state,
    );
    if (prompt) _apply(const LBModerationEvent(LBModerationEventType.promptTermsOnEnter));
  }

  /// 選「檢舉」：首次需先條款同意，之後進理由畫面。
  void chooseReport() => _apply(const LBModerationEvent(LBModerationEventType.chooseReport));

  /// 選「封鎖」：首次需先條款同意，已同意則直接呼叫 core。
  Future<void> chooseBlock() async {
    _apply(const LBModerationEvent(LBModerationEventType.chooseBlock));
    await _runBlockIfSubmitting();
  }

  /// 條款「同意」：寫入裝置紀錄並接續原動作（檢舉 → 理由畫面；封鎖 → 呼叫 core；提前條款 → 回 idle）。
  Future<void> acceptTerms() async {
    if (_state is! LBModerationStateTermsConsent) return;
    _markTermsAccepted();
    _apply(const LBModerationEvent(LBModerationEventType.acceptTerms));
    await _runBlockIfSubmitting();
  }

  /// 條款「不同意」：取消原動作（不寫紀錄）；本 session 內不再提前詢問。
  void declineTerms() => _apply(const LBModerationEvent(LBModerationEventType.declineTerms));

  /// 理由畫面送出（[reason] 為 [reportReasons] 的 id；越界由 core 失敗 → failed）。
  Future<void> submitReport(int reason, {String? note}) async {
    final state = _state;
    if (state is! LBModerationStateReportReason) return;
    _apply(const LBModerationEvent(LBModerationEventType.beginReport));
    try {
      await _service.report(
        videoId: _videoIdProvider(),
        commentId: state.target.commentId,
        reason: reason,
        note: normalizedModerationNote(note),
      );
      _hideReportedComment(state.target.commentId);
      _finish(const LBModerationOutcomeReported());
    } catch (e) {
      _finish(moderationOutcomeForError(e));
    }
  }

  /// 關閉任何選單 / 對話框 / 封鎖名單（送出中不可取消）。
  void cancel() => _apply(const LBModerationEvent(LBModerationEventType.cancel));

  void clearOutcome() {
    if (_lastOutcome == null) return;
    _lastOutcome = null;
    notifyListeners();
  }

  /// 檢舉成功：記下 id 並從畫面移除該則（只動聊天列；冪等）。記入集合不受 [_finish] 的 submitting 守門
  /// 影響——送出中換片時結果被丟棄，但檢舉確實成功，之後切回舊快照仍要濾掉。
  void _hideReportedComment(String commentId) {
    _reportedCommentIds.add(commentId);
    _removeFromFeed(const <String>{}, {commentId});
  }

  Future<void> _runBlockIfSubmitting() async {
    final state = _state;
    if (state is! LBModerationStateSubmitting ||
        state.action != LBModerationPendingAction.block) {
      return;
    }
    final target = state.target;
    try {
      final result = await _service.block(
          videoId: _videoIdProvider(), commentId: target.commentId);
      _rememberBlocked(result);
      final authors = <String>{...result.authors, if (target.author != null) target.author!};
      _removeFromFeed(authors, {target.commentId});
      _finish(LBModerationOutcomeBlocked(target.name));
    } catch (e) {
      _finish(moderationOutcomeForError(e));
    }
  }

  void _rememberBlocked(LBBlockResult result) {
    _blockedAuthorsByBlockId.putIfAbsent(result.blockId, () => <String>{}).addAll(result.authors);
  }

  // MARK: Block list

  /// 開封鎖名單（取目前 shop 的名單）；未啟用 → no-op。
  Future<void> openBlockList() async {
    if (!isModerationEnabled) return;
    _lastOutcome = null;
    _apply(const LBModerationEvent(LBModerationEventType.openBlockList));
    final state = _state;
    if (state is! LBModerationStateBlockList || state.list is! LBBlockListStateLoading) {
      return;
    }
    try {
      final items = await _service.fetchBlocked(_shopIdProvider());
      _apply(LBModerationEvent(LBModerationEventType.blockListLoaded, items: items));
    } catch (e) {
      _apply(const LBModerationEvent(LBModerationEventType.blockListFailed));
      _setOutcome(moderationOutcomeForError(e));
    }
  }

  /// 解除封鎖；成功後從列表移除並同步本 session 的封鎖作者集合。
  Future<void> unblock(String blockId) async {
    final state = _state;
    if (state is! LBModerationStateBlockList || state.list is! LBBlockListStateItems) {
      return;
    }
    try {
      await _service.unblock(blockId);
      _blockedAuthorsByBlockId.remove(blockId);
      _apply(LBModerationEvent(LBModerationEventType.unblocked, blockId: blockId));
      _setOutcome(const LBModerationOutcomeUnblocked());
    } catch (e) {
      _setOutcome(moderationOutcomeForError(e));
    }
  }

  // MARK: Session helpers

  /// 作者是否已被本 session 封鎖（換片還原快照 / 回放重建 / 即時 push 用，補伺服器過濾前的縫隙）。
  @internal
  bool isAuthorBlocked(String? author) {
    if (author == null) return false;
    return _blockedAuthorsByBlockId.values.any((set) => set.contains(author));
  }

  /// 把 [items] 中本 session 已封鎖作者的聊天列濾掉（還原快照 / 回放重建用）。
  @internal
  List<LBFeedItem> withoutBlockedAuthors(List<LBFeedItem> items) {
    if (_blockedAuthorsByBlockId.isEmpty) return items;
    return items
        .where((it) => it.kind != LBFeedKind.chat || !isAuthorBlocked(it.author))
        .toList();
  }

  /// 留言是否已被本 session 檢舉成功（直播回聲 / 回放重建 / 還原快照用）。
  @internal
  bool isCommentReported(String? commentId) =>
      commentId != null && _reportedCommentIds.contains(commentId);

  /// 把 [items] 中本 session 已封鎖作者、已檢舉留言的聊天列濾掉（還原快照用）。
  @internal
  List<LBFeedItem> withoutModeratedItems(List<LBFeedItem> items) {
    if (_blockedAuthorsByBlockId.isEmpty && _reportedCommentIds.isEmpty) return items;
    return items
        .where((it) =>
            it.kind != LBFeedKind.chat ||
            (!isAuthorBlocked(it.author) && !isCommentReported(it.commentId)))
        .toList();
  }

  /// 換片 / 釋放：回到 idle（目標留言屬於上一支影片）。封鎖作者集合是使用者層級，**保留**。
  /// 同時清除「已進入主播放」旗標（新影片進入 `playing` 才再判定提前條款）。
  /// 已經 idle 且沒有 outcome → 不通知；否則通知**一次**。
  @internal
  void reset() {
    _enteredMainPlayback = false;
    if (_state is LBModerationStateIdle && _lastOutcome == null) return;
    _state = _idle;
    _lastOutcome = null;
    notifyListeners();
  }

  /// 新播放器開啟（`LivebuyPlayerController.onInstantiate`，每個新原生 Player 一次，就地換片不會觸發）：
  /// 開始新的 session——完整 [reset]（含清「已進入主播放」旗標）再清「本 session 已拒絕」旗標，
  /// 讓這個播放器第一次進入 `playing` 時依條件再問。template 為 process 生命週期單例，session 不能再以
  /// 實例為界。已同意（裝置紀錄或 `hostManaged`）不受影響。已檢舉／已封鎖集合是使用者層級，保留。
  @internal
  void beginPlayerSession() {
    if (_disposed) return;
    _declinedTermsThisSession = false;
    reset();
  }

  // MARK: Private

  void _apply(LBModerationEvent event) {
    final next = reduceModeration(_state, event, termsAccepted: _effectiveTermsAccepted);
    if (identical(next, _state)) return;
    if (isTermsRefusal(_state, event.type, next)) _declinedTermsThisSession = true;
    // `cancel()` 關閉提前條款：只收起對話框，當次不重判（避免連彈），等下一次 `playing` 通知再判定。
    final prev = _state;
    final closedEntryPrompt = prev is LBModerationStateTermsConsent &&
        prev.pending == LBModerationPendingAction.enterChat &&
        event.type == LBModerationEventType.cancel;
    _state = next;
    notifyListeners();
    if (next is LBModerationStateIdle && !closedEntryPrompt) evaluateEntryPrompt();
  }

  /// 送出結束：只有仍在 submitting（沒被換片 reset 掉）才回報結果並回 idle。
  void _finish(LBModerationOutcome outcome) {
    if (_state is! LBModerationStateSubmitting) return;
    _lastOutcome = outcome;
    _apply(const LBModerationEvent(LBModerationEventType.finish));
  }

  void _setOutcome(LBModerationOutcome outcome) {
    _lastOutcome = outcome;
    notifyListeners();
  }

  /// 讀既有同意紀錄：同步 store 立即生效；非同步 store 回來後補上（失敗保持未同意）。
  void _loadTermsAccepted() {
    final FutureOr<bool> value;
    try {
      value = _termsStore.isAccepted();
    } catch (_) {
      _termsLoaded = true;
      return;
    }
    if (value is bool) {
      _termsAccepted = value;
      _termsLoaded = true;
      return;
    }
    value.then((accepted) {
      _termsLoaded = true;
      if (accepted && !_termsAccepted) {
        _termsAccepted = true;
        notifyListeners();
      }
      evaluateEntryPrompt();
    }, onError: (Object _) {
      _termsLoaded = true;
      evaluateEntryPrompt();
    });
  }

  /// 先記在記憶體（流程不被持久化卡住），再寫 store；寫入失敗只吞掉。
  void _markTermsAccepted() {
    _termsAccepted = true;
    try {
      final r = _termsStore.markAccepted();
      if (r is Future) r.catchError((Object _) {});
    } catch (_) {
      // 持久化失敗不影響本次流程。
    }
  }
}
