import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../i18n/i18n.dart';
import '../testing/lb_test_keys.dart';
import 'moderation_screen.dart';

// MARK: - ModerationLongPress — 觀眾留言氣泡的長按手勢（design `onLineLongPress`，rb-flutter-comment-moderation）
//
// 只掛在**氣泡本身**（命中範圍僅限氣泡；其餘聊天疊層維持原本的穿透行為）。長按 > 450ms 觸發（設計稿
// `setTimeout(..., 450)`）：Flutter 的 `GestureDetector(onLongPress)` 固定用預設 500ms（`kLongPressTimeout`），
// 所以改用 `RawGestureDetector` + `LongPressGestureRecognizer(duration: 450ms)`，與 iOS `minimumDuration: 0.45`、
// Android / RN 的 450ms 一致。
//
// 與捲動 / 影片手勢的競合（gesture arena，讀碼評估；實機手感列入驗證）：
//   • 聊天 feed 的 `SingleChildScrollView` 是 `VerticalDragGestureRecognizer`：手指移動超過 touch slop
//     （18px）前先停住 450ms → 長按勝出；先移動 → 長按在 `preAcceptSlopTolerance`（18px）外被拒、捲動接手。
//     兩者不會同時觸發。
//   • 影片區的單擊 / 雙擊 / 垂直換片（`PlayerShellView`）在 Stack 底層的兄弟 widget：Stack 的 hit-test 由上往下，
//     氣泡（`deferToChild`）命中後下層不會被 hit-test，所以長按氣泡不會觸發影片手勢——與氣泡本來就吃掉點擊的
//     既有行為一致，沒有新增任何 hit 區域。
//
// 無障礙：`RawGestureDetector` 對 `LongPressGestureRecognizer` 自動提供 `SemanticsAction.longPress`；另外掛一個
// 名為 `moderation_action_title` 的自訂動作（VoiceOver / TalkBack 的動作選單，對應 iOS `accessibilityAction(named:)`、
// RN `accessibilityActions`），觸發等同長按。

class ModerationLongPress extends StatelessWidget {
  final VoidCallback onLongPress;
  final Widget child;

  const ModerationLongPress({super.key, required this.onLongPress, required this.child});

  @override
  Widget build(BuildContext context) => referenceUILocalized(() => Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: ReferenceUIStrings.text('moderation_action_title')):
              onLongPress,
        },
        child: RawGestureDetector(
          key: LbTestKeys.chatLineBubble,
          behavior: HitTestBehavior.deferToChild,
          gestures: <Type, GestureRecognizerFactory>{
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: kModerationLongPressDuration),
              (LongPressGestureRecognizer r) => r.onLongPress = onLongPress,
            ),
          },
          child: child,
        ),
      ));
}
