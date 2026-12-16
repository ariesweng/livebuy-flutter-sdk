import 'package:flutter/widgets.dart';

import '../i18n/i18n.dart';
import '../reference_ui_theme.dart';
import '../testing/lb_test_keys.dart';
import 'moderation_tokens.dart';

// MARK: - TermsConsentDialogView — 條款同意對話框（`LBTermsConsentDialog`，rb-flutter-comment-moderation）
//
// Spec: `reference-ui-rendering/spec.md`（留言檢舉與封鎖 — 條款同意）
// Design: `design/templates/minimal/moderation.jsx` `LBTermsConsentDialog`（比照暱稱 / 聯絡商家 modal）：
//   黑 0.55 scrim（點擊＝暫不同意）+ 置中卡（寬 82%、上限 330、圓角 18、padding 24/22/18、陰影 0 20 60
//   黑 0.3、gap 12）：標題（17 bold 置中）/ 內文（13、行高 1.6、textDim）/「閱讀完整使用條款」連結
//   （13 semibold accent 底線置中）/「同意並繼續」（accent 底白字 bold 15、圓角 10）/「暫不同意」
//   （透明底、textDim、semibold 14）。
//
// 純呈現；連結的開啟由宿主處理（[onOpenTerms]）。`onOpenTerms == null` 時**不畫連結**（後端沒給 `terms_url`
// 或 URL 不可開時，不放一個點了沒反應的死連結）。內文因字串表是單一純文字 key，無法局部粗體，整段用 textDim。
// 設計稿的淡入 / 縮放動畫（`lbp-fade-in` / `lbp-scale-in`）不實作（純裝飾，與 iOS / Android / RN 一致）。

class TermsConsentDialogView extends StatelessWidget {
  final ReferenceUITheme theme;
  final VoidCallback? onOpenTerms;
  final VoidCallback? onAgree;
  final VoidCallback? onDecline;

  const TermsConsentDialogView({
    super.key,
    required this.theme,
    this.onOpenTerms,
    this.onAgree,
    this.onDecline,
  });

  @override
  Widget build(BuildContext context) => referenceUILocalized(() => _buildLocalized(context));

  Widget _buildLocalized(BuildContext context) => KeyedSubtree(
        key: LbTestKeys.moderationTermsDialog,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                key: LbTestKeys.moderationTermsScrim,
                behavior: HitTestBehavior.opaque,
                onTap: onDecline,
                child: const ColoredBox(color: Color(0x8C000000)), // black @ 0.55
              ),
              Center(
                child: SizedBox(
                  width: moderationTermsCardWidth(constraints.maxWidth),
                  child: _card(),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _card() => Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
        decoration: BoxDecoration(
          color: theme.background,
          borderRadius: BorderRadius.circular(kModerationTermsRadius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x4D000000), // black @ 0.3
              offset: Offset(0, 20),
              blurRadius: 60,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ReferenceUIStrings.text('moderation_terms_title'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.text,
                fontSize: 17 * theme.fontScale,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              ReferenceUIStrings.text('moderation_terms_body'),
              style: TextStyle(
                color: kModerationTextDim,
                fontSize: 13 * theme.fontScale,
                height: 1.6,
              ),
            ),
            if (onOpenTerms != null) ...[const SizedBox(height: 12), _link()],
            const SizedBox(height: 12),
            _agreeButton(),
            const SizedBox(height: 12),
            _declineButton(),
          ],
        ),
      );

  Widget _link() {
    final label = ReferenceUIStrings.text('moderation_terms_link');
    return Semantics(
      link: true,
      label: label,
      excludeSemantics: true,
      onTap: onOpenTerms,
      child: GestureDetector(
        key: LbTestKeys.moderationTermsLink,
        behavior: HitTestBehavior.opaque,
        onTap: onOpenTerms,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.accent,
            fontSize: 13 * theme.fontScale,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: theme.accent,
          ),
        ),
      ),
    );
  }

  Widget _agreeButton() {
    final label = ReferenceUIStrings.text('moderation_terms_agree');
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onAgree,
      child: GestureDetector(
        key: LbTestKeys.moderationTermsAgree,
        behavior: HitTestBehavior.opaque,
        onTap: onAgree,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.accent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 15 * theme.fontScale,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _declineButton() {
    final label = ReferenceUIStrings.text('moderation_terms_decline');
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onDecline,
      child: GestureDetector(
        key: LbTestKeys.moderationTermsDecline,
        behavior: HitTestBehavior.opaque,
        onTap: onDecline,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: kModerationTextDim,
              fontSize: 14 * theme.fontScale,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
