import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show TextInputFormatter, TextEditingValue;
import 'package:livebuy_flutter/livebuy_flutter.dart'
    show LBBlockedUser, LBModerationReportReason;
import 'package:livebuy_flutter_ui/livebuy_flutter_ui.dart';

import '../i18n/i18n.dart';
import '../productsheets/sheet_scaffold.dart';
import '../reference_ui_theme.dart';
import '../testing/lb_test_keys.dart';
import 'moderation_glyphs.dart';
import 'moderation_screen.dart';
import 'moderation_tokens.dart';

// MARK: - 留言檢舉與封鎖的三個底部 sheet 內容（rb-flutter-comment-moderation）
//
// Spec: `reference-ui-rendering/spec.md`（留言檢舉與封鎖 — 長按選單 / 檢舉理由 / 封鎖名單）
// Design: `design/templates/minimal/moderation.jsx` 的 `LBChatActionSheet` / `LBReportReasonSheet` /
// `LBBlockListSheet`（D12）。parity iOS `ChatActionSheetView` / `ReportReasonSheetView` /
// `BlockListSheetView`、RN 同名元件。
//
// 純呈現：所有 callback 皆選用（預設 null），null 時仍正常渲染（demo / golden）。每個 sheet 經既有
// [LBSheetScaffold]（內容高度、上限為螢幕比例，與 `_RailMoreMenuSheet` 同一個共用外殼）呈現，抓取手把與
// 頂部圓角殼由 [ModerationSheetShell] 提供。檢舉理由的清單與標籤取自 `template.moderation.reportReasons`
// （後端已依語系翻譯，**不走字串表**）。

/// 三個 sheet 共用的外殼：頂部圓角 20 + `theme.background` + [LBSheetScaffold]（固定 header / 可捲 body /
/// 固定 footer，高度為內容高度、上限為 [cap] × 螢幕高）。抓取手把在 header 內，拖曳過門檻送出
/// [onDismiss]（`null` → 拖曳只做視覺、放開彈回，不關閉——送出檢舉中就是這個狀態）。
class ModerationSheetShell extends StatelessWidget {
  final Key sheetKey;
  final ReferenceUITheme theme;
  final double cap;
  final Widget? header;
  final Widget body;
  final Widget? footer;
  final VoidCallback? onDismiss;

  const ModerationSheetShell({
    super.key,
    required this.sheetKey,
    required this.theme,
    required this.cap,
    this.header,
    required this.body,
    this.footer,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: sheetKey,
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          child: ColoredBox(
            color: theme.background,
            child: LBSheetScaffold(
              heightFraction: cap,
              onDismiss: onDismiss,
              header: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [const ModerationGrabHandle(), if (header != null) header!],
              ),
              body: body,
              footer: footer ?? const SizedBox.shrink(),
            ),
          ),
        ),
      );
}

// MARK: - ChatActionSheetView — 長按留言選單（`LBChatActionSheet`）

/// 長按選單：提示列 + 被長按留言預覽 + 三列（檢舉留言 / 封鎖 {name} / 封鎖名單與聯絡我們）+ 取消。
class ChatActionSheetView extends StatelessWidget {
  final ReferenceUITheme theme;

  /// 被長按留言的暱稱（可能缺）與內文。
  final String? name;
  final String text;
  final VoidCallback? onReport;
  final VoidCallback? onBlock;
  final VoidCallback? onOpenBlockList;
  final VoidCallback? onCancel;

  const ChatActionSheetView({
    super.key,
    required this.theme,
    this.name,
    required this.text,
    this.onReport,
    this.onBlock,
    this.onOpenBlockList,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) => referenceUILocalized(() => _buildLocalized(context));

  Widget _buildLocalized(BuildContext context) => ModerationSheetShell(
        sheetKey: LbTestKeys.moderationActionSheet,
        theme: theme,
        cap: kModerationChatActionCap,
        onDismiss: onCancel,
        body: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _intro(),
              _row(
                key: LbTestKeys.moderationActionReport,
                icon: WarningGlyph(size: kModerationRowIconSize, color: theme.text),
                label: ReferenceUIStrings.text('moderation_action_report'),
                color: theme.text,
                onTap: onReport,
              ),
              _row(
                key: LbTestKeys.moderationActionBlock,
                icon: const BlockGlyph(size: kModerationRowIconSize, color: kModerationDanger),
                label: moderationBlockActionLabel(name),
                color: kModerationDanger,
                onTap: onBlock,
              ),
              _row(
                key: LbTestKeys.moderationActionBlockList,
                icon: const PersonFillGlyph(
                    size: kModerationRowIconSize, color: kModerationTextDim),
                label: ReferenceUIStrings.text('moderation_action_blocklist'),
                color: kModerationTextDim,
                onTap: onOpenBlockList,
              ),
              _cancelButton(),
            ],
          ),
        ),
      );

  Widget _intro() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ReferenceUIStrings.text('moderation_action_title'),
              style: TextStyle(
                color: kModerationTextFaint,
                fontSize: 12 * theme.fontScale,
              ),
            ),
            const SizedBox(height: 8),
            _preview(),
          ],
        ),
      );

  /// 留言預覽：`<b>{name}：</b>{text}`，單行尾端省略。
  Widget _preview() {
    final hasName = (name ?? '').isNotEmpty;
    final sep = ReferenceUIStrings.text('chat_name_separator');
    final base = TextStyle(color: theme.text, fontSize: 13 * theme.fontScale);
    return Container(
      key: LbTestKeys.moderationActionPreview,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: kModerationBgSunken,
        borderRadius: BorderRadius.circular(kModerationPreviewRadius),
      ),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            if (hasName)
              TextSpan(
                  text: '$name$sep', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: text),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
      ),
    );
  }

  Widget _row({
    required Key key,
    required Widget icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
  }) =>
      Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: kModerationRowHorizontalPadding,
                vertical: kModerationRowVerticalPadding),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: kModerationStroke, width: 1)),
            ),
            child: Row(
              children: [
                icon,
                const SizedBox(width: kModerationRowGap),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: kModerationRowFontSize * theme.fontScale,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _cancelButton() {
    final label = ReferenceUIStrings.text('common_cancel');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onCancel,
        child: GestureDetector(
          key: LbTestKeys.moderationActionCancel,
          behavior: HitTestBehavior.opaque,
          onTap: onCancel,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kModerationBgSunken,
              borderRadius: BorderRadius.circular(kModerationCancelRadius),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: theme.text,
                fontSize: 15 * theme.fontScale,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// MARK: - ReportReasonSheetView — 檢舉理由（`LBReportReasonSheet`）

/// 補充說明輸入的格式器：超過 200 以 code point 截斷（不是 TextField 的 `maxLength`——它以 UTF-16 單位計，
/// 會把 emoji 切半，與 core 截斷口徑不同）。
class ModerationNoteFormatter extends TextInputFormatter {
  const ModerationNoteFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (moderationNoteLength(newValue.text) <= kModerationNoteLimit) return newValue;
    final clamped = moderationClampedNote(newValue.text);
    return TextEditingValue(
      text: clamped,
      selection: TextSelection.collapsed(offset: clamped.length),
    );
  }
}

/// 檢舉理由 sheet：header（標題 + 關閉）/ 理由單選清單 / 補充說明（≤200）/ 送出鈕 / 聯絡信箱提示。
/// 已選理由與補充說明是本 widget 的本地狀態：送出中（`submitting == true`）同一個 widget 原地更新、狀態保留。
class ReportReasonSheetView extends StatefulWidget {
  final ReferenceUITheme theme;
  final List<LBModerationReportReason> reasons;
  final String? contactEmail;
  final bool submitting;

  /// 播種初始選中理由 / 補充說明（golden / 預覽用；預設 null / 空）。
  final int? initialReason;
  final String initialNote;

  /// 點送出：（選中理由 id、補充說明去頭尾空白）。
  final void Function(int reason, String note)? onSubmit;
  final VoidCallback? onClose;

  /// 拖曳 grab handle 過門檻的關閉意圖（`null` → 不關閉；送出中由宿主傳 `null`）。
  final VoidCallback? onDismiss;

  const ReportReasonSheetView({
    super.key,
    required this.theme,
    required this.reasons,
    this.contactEmail,
    this.submitting = false,
    this.initialReason,
    this.initialNote = '',
    this.onSubmit,
    this.onClose,
    this.onDismiss,
  });

  @override
  State<ReportReasonSheetView> createState() => _ReportReasonSheetViewState();
}

class _ReportReasonSheetViewState extends State<ReportReasonSheetView> {
  late int? _selected = widget.initialReason;
  late final TextEditingController _note = TextEditingController(text: widget.initialNote);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  ReferenceUITheme get _theme => widget.theme;

  bool get _canSubmit =>
      moderationCanSubmit(selected: _selected, submitting: widget.submitting);

  void _submit() {
    final reason = _selected;
    if (!_canSubmit || reason == null) return;
    widget.onSubmit?.call(reason, _note.text.trim());
  }

  @override
  Widget build(BuildContext context) => referenceUILocalized(() => _buildLocalized(context));

  Widget _buildLocalized(BuildContext context) => ModerationSheetShell(
        sheetKey: LbTestKeys.moderationReportSheet,
        theme: _theme,
        cap: kModerationReportReasonCap,
        onDismiss: widget.onDismiss,
        header: ModerationSheetHeader(
          theme: _theme,
          title: ReferenceUIStrings.text('moderation_report_title'),
          onClose: widget.onClose,
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, reason) in widget.reasons.indexed) ...[
                if (i > 0) const SizedBox(height: 4),
                _reasonRow(reason),
              ],
              if (widget.reasons.isNotEmpty) const SizedBox(height: 4),
              Padding(padding: const EdgeInsets.only(top: 8), child: _noteBox()),
            ],
          ),
        ),
        footer: _footer(),
      );

  Widget _reasonRow(LBModerationReportReason reason) {
    final on = _selected == reason.id;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: on,
      selected: on,
      label: reason.label,
      excludeSemantics: true,
      onTap: () => setState(() => _selected = reason.id),
      child: GestureDetector(
        key: LbTestKeys.moderationReportReason(reason.id),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selected = reason.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            children: [
              _radio(on),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  reason.label,
                  style: TextStyle(
                    color: _theme.text,
                    fontSize: kModerationReasonFontSize * _theme.fontScale,
                    fontWeight: on ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 20 單選圈，2 邊框（邊框畫在盒內，內徑 = 20 − 2×2 = 16 > 實心點 10），選中為 accent 邊 + 10 實心點。
  Widget _radio(bool on) => Container(
        width: kModerationRadioSize,
        height: kModerationRadioSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: on ? _theme.accent : kModerationStrokeStrong,
            width: kModerationRadioStrokeWidth,
          ),
        ),
        child: on
            ? Container(
                width: kModerationRadioDotSize,
                height: kModerationRadioDotSize,
                decoration: BoxDecoration(color: _theme.accent, shape: BoxShape.circle),
              )
            : null,
      );

  Widget _noteBox() {
    final n = moderationNoteLength(_note.text);
    return Container(
      decoration: BoxDecoration(
        color: kModerationBgSunken,
        borderRadius: BorderRadius.circular(kModerationNoteRadius),
        border: Border.all(color: kModerationStroke, width: 1),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 22),
            child: SizedBox(height: kModerationNoteTextHeight, child: _noteField()),
          ),
          Positioned(
            right: 10,
            bottom: 8,
            child: Text(
              '$n/$kModerationNoteLimit',
              key: LbTestKeys.moderationReportNoteCounter,
              style: TextStyle(
                color: kModerationTextFaint,
                fontSize: kModerationNoteCounterFontSize * _theme.fontScale,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _noteField() => TextField(
        key: LbTestKeys.moderationReportNote,
        controller: _note,
        minLines: 3,
        maxLines: 3,
        inputFormatters: const [ModerationNoteFormatter()],
        onChanged: (_) => setState(() {}),
        cursorColor: _theme.accent,
        style: TextStyle(
          color: _theme.text,
          fontSize: kModerationNoteFontSize * _theme.fontScale,
        ),
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: ReferenceUIStrings.text('moderation_report_note_placeholder'),
          hintStyle: TextStyle(
            color: kModerationTextFaint,
            fontSize: kModerationNoteFontSize * _theme.fontScale,
          ),
        ),
      );

  Widget _footer() {
    final email = widget.contactEmail;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _submitButton(),
          if (email != null && email.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              ReferenceUIStrings.text('moderation_report_contact_hint', {'email': email}),
              key: LbTestKeys.moderationReportContact,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: kModerationTextFaint,
                fontSize: 11.5 * _theme.fontScale,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _submitButton() {
    final can = _canSubmit;
    final label = ReferenceUIStrings.text(
        widget.submitting ? 'moderation_report_submitting' : 'moderation_report_submit');
    return Semantics(
      button: true,
      enabled: can,
      label: label,
      excludeSemantics: true,
      onTap: can ? _submit : null,
      child: GestureDetector(
        key: LbTestKeys.moderationReportSubmit,
        behavior: HitTestBehavior.opaque,
        onTap: can ? _submit : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: can ? _theme.accent : kModerationStrokeStrong,
            borderRadius: BorderRadius.circular(kModerationSubmitRadius),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: can ? Colors.white : kModerationTextFaint,
              fontSize: 15 * _theme.fontScale,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

// MARK: - BlockListSheetView — 封鎖名單（`LBBlockListSheet`）

/// 封鎖名單 sheet：header（標題 + 關閉）/ 依狀態的列表 / 空 / 載入中 / 失敗 / 聯絡提示。
///
/// **設計稿未涵蓋的狀態**：`loading` 以置中進度指示（最小高度 120，與空狀態同高、避免 sheet 高度跳動）；
/// `failed` 沿用空狀態版面、文案用既有字串表 `moderation_toast_failed`，不另發明重試鈕（關閉後重新開啟即重試）。
/// 聯絡提示在四個狀態下恆顯示（信箱缺值時不畫）。
class BlockListSheetView extends StatelessWidget {
  final ReferenceUITheme theme;
  final LBBlockListState state;
  final String? contactEmail;
  final void Function(String blockId)? onUnblock;
  final VoidCallback? onClose;
  final VoidCallback? onDismiss;

  const BlockListSheetView({
    super.key,
    required this.theme,
    required this.state,
    this.contactEmail,
    this.onUnblock,
    this.onClose,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) => referenceUILocalized(() => _buildLocalized(context));

  Widget _buildLocalized(BuildContext context) => ModerationSheetShell(
        sheetKey: LbTestKeys.moderationBlockListSheet,
        theme: theme,
        cap: kModerationBlockListCap,
        onDismiss: onDismiss,
        header: ModerationSheetHeader(
          theme: theme,
          title: ReferenceUIStrings.text('moderation_blocklist_title'),
          onClose: onClose,
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kModerationBlockListMinHeight),
            child: Align(alignment: Alignment.topCenter, child: _content()),
          ),
        ),
        footer: _contactHint(),
      );

  Widget _content() => switch (state) {
        LBBlockListStateLoading() => SizedBox(
            key: LbTestKeys.moderationBlockListLoading,
            height: kModerationBlockListMinHeight,
            child: const Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: kModerationTextDim),
              ),
            ),
          ),
        LBBlockListStateEmpty() => _message(
            ReferenceUIStrings.text('moderation_blocklist_empty'),
            LbTestKeys.moderationBlockListEmpty),
        LBBlockListStateFailed() => _message(
            ReferenceUIStrings.text('moderation_toast_failed'),
            LbTestKeys.moderationBlockListFailed),
        LBBlockListStateItems(:final items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in items.indexed)
                _itemRow(item, isLast: i == items.length - 1),
            ],
          ),
      };

  Widget _message(String text, Key key) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            text,
            key: key,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: kModerationTextFaint,
              fontSize: 13.5 * theme.fontScale,
            ),
          ),
        ),
      );

  Widget _itemRow(LBBlockedUser item, {required bool isLast}) => Container(
        key: LbTestKeys.moderationBlockListRow(item.blockId),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: isLast
              ? null
              : const Border(bottom: BorderSide(color: kModerationStroke, width: 1)),
        ),
        child: Row(
          children: [
            _avatar(item.name),
            const SizedBox(width: 12),
            Expanded(child: _nameAndTime(item)),
            const SizedBox(width: 12),
            _unblockButton(item),
          ],
        ),
      );

  Widget _avatar(String name) => Container(
        width: kModerationAvatarSize,
        height: kModerationAvatarSize,
        alignment: Alignment.center,
        decoration:
            const BoxDecoration(color: kModerationBgSunken, shape: BoxShape.circle),
        child: Text(
          moderationAvatarInitial(name),
          style: TextStyle(
            color: kModerationTextDim,
            fontSize: 14 * theme.fontScale,
            fontWeight: FontWeight.bold,
          ),
        ),
      );

  Widget _nameAndTime(LBBlockedUser item) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.text,
              fontSize: 14.5 * theme.fontScale,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            ReferenceUIStrings.text('moderation_blocklist_blocked_at',
                {'time': moderationDisplayTime(item.time)}),
            style: TextStyle(
              color: kModerationTextFaint,
              fontSize: 11.5 * theme.fontScale,
            ),
          ),
        ],
      );

  Widget _unblockButton(LBBlockedUser item) {
    final label = ReferenceUIStrings.text('moderation_blocklist_unblock');
    final onTap = onUnblock == null ? null : () => onUnblock!(item.blockId);
    return Semantics(
      button: true,
      label: '$label ${item.name}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: LbTestKeys.moderationBlockListUnblock(item.blockId),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: ShapeDecoration(
            shape: const StadiumBorder(
                side: BorderSide(color: kModerationStrokeStrong, width: 1)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: theme.text,
              fontSize: 13 * theme.fontScale,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  /// 聯絡提示列（bgSunken、圓角 10、mail 16 + 12.5 textDim，信箱加粗）；信箱缺值 / 空字串不畫。
  Widget _contactHint() {
    final email = contactEmail;
    if (email == null || email.isEmpty) return const SizedBox.shrink();
    final sentence =
        ReferenceUIStrings.text('moderation_blocklist_contact_hint', {'email': email});
    final (before, mid, after) = moderationSplitAroundEmail(sentence, email);
    final base = TextStyle(
        color: kModerationTextDim, fontSize: 12.5 * theme.fontScale);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Container(
        key: LbTestKeys.moderationBlockListContact,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: kModerationBgSunken,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const MailGlyph(size: kModerationContactIconSize, color: kModerationTextDim),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: base,
                  children: [
                    TextSpan(text: before),
                    if (mid.isNotEmpty)
                      TextSpan(
                        text: mid,
                        style: TextStyle(color: theme.text, fontWeight: FontWeight.bold),
                      ),
                    TextSpan(text: after),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
