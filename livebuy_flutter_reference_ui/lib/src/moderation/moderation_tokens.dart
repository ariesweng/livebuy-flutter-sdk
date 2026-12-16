import 'package:flutter/widgets.dart';

import '../reference_ui_theme.dart';
import '../productsheets/sheet_header_close_button.dart';

// MARK: - ModerationTokens — 留言檢舉與封鎖四個畫面共用的設計 token（rb-flutter-comment-moderation）
//
// Design: `design/templates/minimal/moderation.jsx`（D12）。顏色皆為設計稿 `theme.surface.*` 的固定字面值
// （與 iOS `ModerationTokens` / 既有 sheet 的私有常數同一份，light mode），不隨 theme 解析；accent / text /
// background 來自解析後的 [ReferenceUITheme]。數字與 iOS / Android / RN 逐項相同。

/// `theme.surface.textDim`。
const Color kModerationTextDim = Color(0xFF6B6775);

/// `theme.surface.textFaint`。
const Color kModerationTextFaint = Color(0xFFB6B2BE);

/// `theme.surface.stroke`（hairline 分隔線 / 輸入框邊框）。
const Color kModerationStroke = Color(0xFFECEAF0);

/// `theme.surface.strokeStrong`（單選圈 / 外框鈕邊框 / 停用鈕底 / 抓取手把）。
const Color kModerationStrokeStrong = Color(0xFFD8D5DE);

/// `theme.surface.bgSunken`（預覽框 / 取消鈕 / 輸入框 / 聯絡提示底色）。
const Color kModerationBgSunken = Color(0xFFF4F4F6);

/// 設計稿封鎖列的危險色 `#EB6E5F`（與 `CartToastView` 的 danger 同值）。
const Color kModerationDanger = Color(0xFFEB6E5F);

// Long-press menu (`LBChatActionSheet`)
const double kModerationRowVerticalPadding = 14;
const double kModerationRowHorizontalPadding = 20;
const double kModerationRowGap = 12;
const double kModerationRowFontSize = 15;
const double kModerationRowIconSize = 18;
const double kModerationPreviewRadius = 10;
const double kModerationCancelRadius = 10;

// Report reason (`LBReportReasonSheet`)
const double kModerationRadioSize = 20;
const double kModerationRadioDotSize = 10;
const double kModerationRadioStrokeWidth = 2;
const double kModerationReasonFontSize = 14.5;
const double kModerationNoteRadius = 10;
const double kModerationNoteFontSize = 13;
const double kModerationNoteCounterFontSize = 11;

/// 補充說明輸入區的內容高度（design `rows={3}` × 約 16 行高）。
const double kModerationNoteTextHeight = 48;
const double kModerationSubmitRadius = 10;

// Terms dialog (`LBTermsConsentDialog`)
const double kModerationTermsWidthFraction = 0.82;
const double kModerationTermsMaxWidth = 330;
const double kModerationTermsRadius = 18;

// Block list (`LBBlockListSheet`)
const double kModerationAvatarSize = 36;
const double kModerationBlockListMinHeight = 120;
const double kModerationContactIconSize = 16;

// Sheet height caps (design `LBPBottomSheet heightPct`)
const double kModerationChatActionCap = 0.34;
const double kModerationReportReasonCap = 0.78;
const double kModerationBlockListCap = 0.52;

/// PURE：條款卡寬度 = 容器寬 × 0.82，上限 330（design `width:'82%', maxWidth: 330`）。
double moderationTermsCardWidth(double containerWidth) {
  final w = containerWidth * kModerationTermsWidthFraction;
  return w < kModerationTermsMaxWidth ? w : kModerationTermsMaxWidth;
}

/// 抓取手把（36×4、`strokeStrong`），與其他 family-3 sheet 的私有 `_grabHandle()` 同一配方。
class ModerationGrabHandle extends StatelessWidget {
  const ModerationGrabHandle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: kModerationStrokeStrong,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
      );
}

/// 共用 sheet 標題列（`LBPSheetHeader`：32 spacer | 置中標題 15 bold | 32 關閉）。
class ModerationSheetHeader extends StatelessWidget {
  final ReferenceUITheme theme;
  final String title;
  final VoidCallback? onClose;

  const ModerationSheetHeader({
    super.key,
    required this.theme,
    required this.title,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Row(
          children: [
            const SizedBox(width: 32, height: 32),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.text,
                  fontSize: 15 * theme.fontScale,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SheetHeaderCloseButton(theme: theme, onTap: onClose),
          ],
        ),
      );
}
