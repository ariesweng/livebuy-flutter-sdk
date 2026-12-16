import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:livebuy_flutter_ui/livebuy_flutter_ui.dart';

import '../feedwin/feed_win_view.dart' show LegalLinkNone, legalLinkRoute, openLegalLink;
import '../productsheets/bottom_sheet_presenter.dart';
import '../productsheets/cart_toast_view.dart';
import '../reference_ui_theme.dart';
import '../safearea/lb_safe_area.dart';
import '../testing/lb_test_keys.dart';
import 'moderation_screen.dart';
import 'moderation_sheets.dart';
import 'terms_consent_dialog_view.dart';

// MARK: - ModerationOverlayView — 留言檢舉與封鎖的畫面宿主（rb-flutter-comment-moderation）
//
// Spec: `reference-ui-rendering/spec.md`（留言檢舉與封鎖）。parity iOS `ModerationOverlayView`、RN
// `ModerationOverlayView`。在 drop-in 疊層的單一 `Stack` 內、聊天 feed 與商品 sheet 之上組合：
//   • 底部 sheet（長按選單 / 檢舉理由 / 封鎖名單）——經共用 [BottomSheetPresenter]，一次只有一個；
//   • 條款同意對話框（置中卡 + scrim）；
//   • outcome toast（沿用 [CartToastView]，文案走 `moderation_toast_*`）。
//
// 狀態 ↔ 畫面：[resolveModerationScreen]（`template.moderation.state`）；使用者動作只轉發
// [ModerationSheetActions]（→ `DefaultModeration` 公開方法）。`lastOutcome` 出現時由本 view 取走並呼叫
// `clearOutcome()`，toast 的 1.8s 顯示由本 view 的本地 state 持有（view-model 的 outcome 是一次性的）。
//
// 未啟用 / 沒有 template：view-model 狀態恆為 idle、沒有 outcome → 從未出現過畫面也沒有 toast 時回傳
// `SizedBox.shrink()`（零像素、不攔截任何 hit），與改動前逐像素相同。被封鎖者本人的「被封鎖」**不存在任何
// 提示**（影子模式，view-model 不提供對應狀態，本層也沒有對應畫面或文案）。

/// toast 顯示時間（view-model outcome 取走後本地顯示約 1.8 秒）。
const Duration kModerationToastDuration = Duration(milliseconds: 1800);

/// 條款連結的開啟動作（預設 [openLegalLink]：核心 `LBURLOpenPolicy` 判定站內 / 外部瀏覽器）。
typedef ModerationLinkOpener = Future<void> Function(String rawUrl);

class ModerationOverlayView extends StatefulWidget {
  /// Live template（host-supplied）。`null` → 不畫任何東西。
  final DefaultPlayerTemplate? template;
  final ReferenceUITheme theme;

  /// 條款連結如何開（測試縫；預設 [openLegalLink]，在無 platform channel 的測試環境會丟
  /// `MissingPluginException`，故測試改注入擷取用的實作）。
  final ModerationLinkOpener termsLinkOpenerProvider;

  const ModerationOverlayView({
    super.key,
    this.template,
    required this.theme,
    this.termsLinkOpenerProvider = openLegalLink,
  });

  @override
  State<ModerationOverlayView> createState() => _ModerationOverlayViewState();
}

class _ModerationOverlayViewState extends State<ModerationOverlayView> {
  DefaultModeration? _moderation;

  /// 目前顯示中的 toast（本地）。
  ModerationToast? _toast;
  Timer? _toastTimer;

  /// 每次「非 sheet → sheet」遞增，當 sheet 的 key：讓檢舉理由的選中理由 / 補充說明在新一次呈現時重置
  /// （但 `reportReason` ↔ `submitting` 不換 key，狀態保留）。
  int _presentation = 0;
  bool _wasSheet = false;

  /// 是否曾出現過任何畫面（滑出動畫期間 presenter 必須留在樹上）。
  bool _everShown = false;

  @override
  void initState() {
    super.initState();
    _attach(widget.template?.moderation);
  }

  @override
  void didUpdateWidget(covariant ModerationOverlayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.template?.moderation, _moderation)) {
      _attach(widget.template?.moderation);
    }
  }

  @override
  void dispose() {
    _moderation?.removeListener(_onChanged);
    _toastTimer?.cancel();
    super.dispose();
  }

  void _attach(DefaultModeration? next) {
    _moderation?.removeListener(_onChanged);
    _moderation = next;
    _moderation?.addListener(_onChanged);
    _syncPresentation();
    // 掛上時已有未取走的 outcome（例如 widget 在 outcome 之後才建好）：initState 內不可 setState，
    // 延到該幀之後再取走。
    if (next?.lastOutcome != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onChanged();
      });
    }
  }

  /// 更新「是否曾顯示 / 是否第一次進 sheet」旗標（純旗標，不 setState）。
  void _syncPresentation() {
    final m = _moderation;
    if (m == null) return;
    final screen = resolveModerationScreen(m.state);
    if (screen.isSheet && !_wasSheet) _presentation++;
    _wasSheet = screen.isSheet;
    if (screen is! ModerationScreenNone) _everShown = true;
  }

  void _onChanged() {
    if (!mounted) return;
    _consumeOutcome();
    _syncPresentation();
    _setStateSafe(() {});
  }

  /// 取走 view-model 的一次性 outcome：本地顯示 toast 約 1.8s，並立刻 `clearOutcome()`。取走與計時分開：
  /// `clearOutcome()` 會再通知一次，計時若綁在通知裡會被自己重啟；toast 每次是新物件，連續兩則 outcome 會重新計時。
  void _consumeOutcome() {
    final m = _moderation;
    final outcome = m?.lastOutcome;
    if (m == null || outcome == null) return;
    m.clearOutcome();
    _toast = moderationToastFor(outcome);
    _toastTimer?.cancel();
    _toastTimer = Timer(kModerationToastDuration, () {
      if (!mounted) return;
      _setStateSafe(() => _toast = null);
    });
  }

  /// 通知可能來自 build 階段（例如容器 `initState` 重設 view-model）；build 中不可 `setState`，延到該幀之後。
  void _setStateSafe(VoidCallback fn) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(fn);
      });
    } else {
      setState(fn);
    }
  }

  void _dismissSheet(ModerationScreen screen) {
    if (moderationDismissBlocked(screen)) return;
    _moderation?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final m = _moderation;
    if (m == null || (!_everShown && _toast == null)) return const SizedBox.shrink();
    final screen = resolveModerationScreen(m.state);
    final actions = ModerationSheetActions(m);
    return Stack(
      fit: StackFit.expand,
      children: [
        BottomSheetPresenter(
          open: screen.isSheet,
          sheetKey: ValueKey('moderation-sheet-$_presentation'),
          onDismiss: () => _dismissSheet(screen),
          child: screen.isSheet ? _sheet(screen, m, actions) : null,
        ),
        if (screen is ModerationScreenTerms)
          Positioned.fill(child: _terms(m, actions)),
        if (_toast != null) _toastView(context, _toast!),
      ],
    );
  }

  Widget _sheet(ModerationScreen screen, DefaultModeration m, ModerationSheetActions a) =>
      switch (screen) {
        ModerationScreenChatAction(:final name, :final text) => ChatActionSheetView(
            theme: widget.theme,
            name: name,
            text: text,
            onReport: a.report,
            onBlock: a.block,
            onOpenBlockList: a.openBlockList,
            onCancel: a.cancel,
          ),
        ModerationScreenReportReason(:final submitting) => ReportReasonSheetView(
            theme: widget.theme,
            reasons: m.reportReasons,
            contactEmail: m.contactEmail,
            submitting: submitting,
            onSubmit: a.submit,
            onClose: a.cancel,
            // 送出中拖曳 grab handle 不關閉（放開彈回）；其餘狀態拖曳過門檻 → cancel。
            onDismiss: submitting ? null : a.cancel,
          ),
        ModerationScreenBlockList(:final list) => BlockListSheetView(
            theme: widget.theme,
            state: list,
            contactEmail: m.contactEmail,
            onUnblock: a.unblock,
            onClose: a.cancel,
            onDismiss: a.cancel,
          ),
        ModerationScreenNone() || ModerationScreenTerms() => const SizedBox.shrink(),
      };

  /// 條款連結經核心 `LBURLOpenPolicy`（[legalLinkRoute]）判定；缺值 / 不可開 → 不畫連結。
  Widget _terms(DefaultModeration m, ModerationSheetActions a) {
    final url = m.termsUrl;
    final canOpen = url != null && url.isNotEmpty && legalLinkRoute(url) is! LegalLinkNone;
    return TermsConsentDialogView(
      theme: widget.theme,
      onOpenTerms: canOpen ? () => unawaited(widget.termsLinkOpenerProvider(url)) : null,
      onAgree: a.agree,
      onDecline: a.decline,
    );
  }

  /// outcome toast：離底 96 + 系統底部安全區；`IgnorePointer`，不攔截任何點擊。
  Widget _toastView(BuildContext context, ModerationToast toast) => Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: 96 + lbChromeSafeInsets(MediaQuery.of(context)).bottom),
          child: IgnorePointer(
            child: KeyedSubtree(
              key: LbTestKeys.moderationToast,
              child: CartToastView(theme: widget.theme, label: toast.text, isError: toast.isError),
            ),
          ),
        ),
      );
}
