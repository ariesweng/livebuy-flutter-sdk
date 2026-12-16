import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:livebuy_flutter_ui/livebuy_flutter_ui.dart';

import '../i18n/i18n.dart';

// MARK: - 留言檢舉與封鎖的純函式與轉發表（rb-flutter-comment-moderation）
//
// Spec: `reference-ui-rendering/spec.md`（留言檢舉與封鎖）。parity iOS `ModerationModel.swift` 的
// `ModerationScreen` / `ModerationCopy` / `ModerationSheetActions`、RN `ModerationModel.ts`。
//
// view-model（`DefaultModeration`）只出狀態與 outcome、**不含文案**；本檔把狀態映射成畫面、把 outcome 映射成
// toast 文案，並把畫面動作轉發回 view-model 的公開方法。全部為純函式（無 I/O），可不經 widget 單元測試。
// reference-ui **不**直接呼叫 core；所有 core 呼叫都在 view-model 內。

// MARK: - 目前該畫哪個畫面（由 `LBModerationState` 映射）

/// 狀態機狀態對應的畫面。
sealed class ModerationScreen {
  const ModerationScreen();

  /// 以底部 sheet 呈現（其餘為置中對話框或不顯示）。
  bool get isSheet => switch (this) {
        ModerationScreenChatAction() ||
        ModerationScreenReportReason() ||
        ModerationScreenBlockList() =>
          true,
        ModerationScreenNone() || ModerationScreenTerms() => false,
      };
}

/// 沒有任何 moderation 畫面（含封鎖送出中——畫面已關、結果以 toast 回報）。
class ModerationScreenNone extends ModerationScreen {
  const ModerationScreenNone();
}

/// 長按選單（被長按留言的預覽：暱稱 / 內文）。
class ModerationScreenChatAction extends ModerationScreen {
  final String? name;
  final String text;
  const ModerationScreenChatAction({this.name, required this.text});
}

/// 條款同意對話框。
class ModerationScreenTerms extends ModerationScreen {
  const ModerationScreenTerms();
}

/// 檢舉理由 sheet；[submitting] 為 true 時送出鈕顯示「送出中…」並停用。
class ModerationScreenReportReason extends ModerationScreen {
  final bool submitting;
  const ModerationScreenReportReason({required this.submitting});
}

/// 封鎖名單 sheet（含載入中 / 空 / 失敗 / 列表）。
class ModerationScreenBlockList extends ModerationScreen {
  final LBBlockListState list;
  const ModerationScreenBlockList(this.list);
}

/// PURE：`LBModerationState` → 畫面。封鎖送出中不畫任何畫面（選單已關，結果以 toast 回報）；
/// 檢舉送出中仍是同一個檢舉理由 sheet（送出鈕變「送出中…」，已選理由與補充說明保留）。
ModerationScreen resolveModerationScreen(LBModerationState state) => switch (state) {
      LBModerationStateIdle() => const ModerationScreenNone(),
      LBModerationStateChatAction(:final target) =>
        ModerationScreenChatAction(name: target.name, text: target.text),
      LBModerationStateTermsConsent() => const ModerationScreenTerms(),
      LBModerationStateReportReason() =>
        const ModerationScreenReportReason(submitting: false),
      LBModerationStateSubmitting(:final action) =>
        action == LBModerationPendingAction.report
            ? const ModerationScreenReportReason(submitting: true)
            : const ModerationScreenNone(),
      LBModerationStateBlockList(:final list) => ModerationScreenBlockList(list),
    };

/// PURE：送出檢舉中不得被關閉（scrim 點擊 / 拖曳放開的 dismiss 意圖一律忽略）。view-model 對
/// `submitting` 的 `cancel()` 本來就是 no-op；這裡讓卡片自始至終留在原位（parity Android / RN，
/// 與 iOS 的「看似關了但狀態仍在」不同，見 design）。
bool moderationDismissBlocked(ModerationScreen screen) =>
    screen is ModerationScreenReportReason && screen.submitting;

// MARK: - outcome → toast 文案

/// 一則 toast 的內容。
@immutable
class ModerationToast {
  final String text;

  /// true → 失敗樣式（`CartToastView` 的 error 變體）；false → 成功樣式。
  final bool isError;

  const ModerationToast(this.text, {required this.isError});

  @override
  bool operator ==(Object other) =>
      other is ModerationToast && other.text == text && other.isError == isError;

  @override
  int get hashCode => Object.hash(text, isError);
}

/// PURE：`LBModerationOutcome` → toast。`rateLimited`（檢舉太頻繁）與 `failed`（一般失敗）是**兩條不同
/// 文案**，不可併成同一句。`blocked(name)` 缺名稱時去掉多餘空白。
ModerationToast moderationToastFor(LBModerationOutcome outcome) => switch (outcome) {
      LBModerationOutcomeReported() => ModerationToast(
          ReferenceUIStrings.text('moderation_toast_reported'),
          isError: false),
      LBModerationOutcomeBlocked(:final name) => ModerationToast(
          ReferenceUIStrings.text('moderation_toast_blocked', {'name': name ?? ''}).trim(),
          isError: false),
      LBModerationOutcomeUnblocked() => ModerationToast(
          ReferenceUIStrings.text('moderation_toast_unblocked'),
          isError: false),
      LBModerationOutcomeRateLimited() => ModerationToast(
          ReferenceUIStrings.text('moderation_toast_rate_limited'),
          isError: true),
      LBModerationOutcomeFailed() => ModerationToast(
          ReferenceUIStrings.text('moderation_toast_failed'),
          isError: true),
    };

/// PURE：長按選單「封鎖 {name}」列標籤；缺名稱時去掉多餘空白。
String moderationBlockActionLabel(String? name) =>
    ReferenceUIStrings.text('moderation_action_block', {'name': name ?? ''}).trim();

// MARK: - 封鎖名單 / 補充說明的純函式

/// PURE：封鎖名單列的時間顯示。後端回 `Y-m-d H:i:s`；設計稿顯示到分鐘，故去掉秒；非預期格式原樣顯示。
String moderationDisplayTime(String raw) {
  final isFull = raw.length == 19 &&
      raw[4] == '-' &&
      raw[7] == '-' &&
      raw[10] == ' ' &&
      raw[13] == ':' &&
      raw[16] == ':';
  return isFull ? raw.substring(0, 16) : raw;
}

/// PURE：把 `{email}` 已代入的整句切成（前, email, 後）三段，供畫面把信箱加粗。找不到信箱（空 / 不在句中）
/// → 整句為前段。
(String, String, String) moderationSplitAroundEmail(String sentence, String email) {
  final at = email.isEmpty ? -1 : sentence.indexOf(email);
  if (at < 0) return (sentence, '', '');
  return (sentence.substring(0, at), email, sentence.substring(at + email.length));
}

/// 補充說明上限（與 core 截斷值一致，以 code point 計）。
const int kModerationNoteLimit = 200;

/// PURE：補充說明的長度（code point，不是 UTF-16 單位——emoji 算 1）。
int moderationNoteLength(String note) => note.runes.length;

/// PURE：超過上限時以 code point 截斷（emoji 不會被切半）。
String moderationClampedNote(String note) => moderationNoteLength(note) > kModerationNoteLimit
    ? String.fromCharCodes(note.runes.take(kModerationNoteLimit))
    : note;

/// PURE：能否送出 = 已選理由且不在送出中。
bool moderationCanSubmit({required int? selected, required bool submitting}) =>
    selected != null && !submitting;

/// PURE：頭像首字（大寫；空名稱 → 「?」，對齊設計稿 `(it.name || '?').slice(0,1).toUpperCase()`）。
String moderationAvatarInitial(String name) =>
    name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();

// MARK: - 長按

/// 長按門檻：設計稿 `onPointerDown → setTimeout(450)`（Flutter 預設是 500ms，這裡明確指定 450ms，
/// 與 iOS `minimumDuration: 0.45`、Android / RN 的 450ms 一致）。
const Duration kModerationLongPressDuration = Duration(milliseconds: 450);

/// PURE：feed 列的長按動作。`can` / `on` 任一缺席、或 `can(item)` 為 false → `null`（氣泡不掛手勢，
/// 渲染樹與改動前相同）；否則回傳「長按時呼叫 `on(item)`」的 callback。
VoidCallback? moderationLongPressAction(
  LBFeedItem item,
  bool Function(LBFeedItem)? can,
  void Function(LBFeedItem)? on,
) {
  if (can == null || on == null || !can(item)) return null;
  return () => on(item);
}

// MARK: - 畫面動作 → view-model 公開方法的轉發表

/// 畫面動作 → [DefaultModeration] 的轉發表（純轉發，無自己的邏輯）。獨立成型別以便測試逐一呼叫、
/// 驗證每個動作確實打到對應的 view-model 方法。非同步動作由 view-model 內部 catch（結果走 `lastOutcome`），
/// 這裡不 await。
class ModerationSheetActions {
  final VoidCallback report;
  final VoidCallback block;

  /// 長按選單的「封鎖名單與聯絡我們」：先關掉選單再開名單（單一畫面語意）。
  final VoidCallback openBlockList;
  final VoidCallback cancel;
  final void Function(int reason, String note) submit;
  final void Function(String blockId) unblock;
  final VoidCallback agree;
  final VoidCallback decline;

  ModerationSheetActions(DefaultModeration m)
      : report = m.chooseReport,
        block = (() => unawaited(m.chooseBlock())),
        openBlockList = (() {
          m.cancel();
          unawaited(m.openBlockList());
        }),
        cancel = m.cancel,
        submit = ((reason, note) => unawaited(m.submitReport(reason, note: note))),
        unblock = ((id) => unawaited(m.unblock(id))),
        agree = (() => unawaited(m.acceptTerms())),
        decline = m.declineTerms;
}
