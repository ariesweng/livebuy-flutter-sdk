import 'package:flutter/widgets.dart';

// MARK: - ReplyGlyph — self-drawn filled reply arrow (design `Icons.reply`, viewBox 0 0 512 512)
//
// Spec: `reference-ui-rendering/spec.md` (rb-flutter-chat-ai-tag-reply-line)
// Design: `design/shared/icons.jsx` `Icons.reply` (Font Awesome 5 solid `fa-reply`, filled, no
// stroke) — the chat quote line's leading icon (`moments.jsx:LBChatLine`, size 9, `#A0A0A0`;
// `design/contract/claude-design-sync.md` D11). Lines + cubic béziers only, no arc
// (`icon-authoring.md` rule 1). Relative `c` / `v` / `V` / `l` segments of the design path are
// transcribed to absolute coordinates (same transcription as iOS `ReplyGlyph.swift`,
// rb-ios-chat-ai-tag-reply-line):
//   M8.309 189.836 L184.313 37.851
//   C199.719 24.546 224 35.347 224 56.015          L224 136.068           (v80.053)
//   C384.629 137.907 512 170.1 512 322.326                                 (c160.629 1.839 …)
//   C512 383.767 472.419 444.635 428.667 476.458                           (c0 61.441 …)
//   C415.014 486.389 395.556 473.925 400.59 457.827                        (c-13.653 9.931 …)
//   C445.934 312.815 379.083 274.317 224 272.085                           (c45.344 -145.012 …)
//   L224 360                                                               (V360)
//   C224 380.7 199.7 391.453 184.313 378.164                               (c0 20.7 …)
//   L8.309 226.164                                                         (l-176.004 -152)
//   C-2.762 216.602 -2.777 199.411 8.309 189.836 Z                         (c-11.071 -9.562 …)
//
// Square viewBox → uniform `size / 512` scale. Pure presentation: only `size` / `color`.

/// The design's filled reply-arrow glyph (`Icons.reply`). [size] is the square edge.
class ReplyGlyph extends StatelessWidget {
  final Color color;
  final double size;

  const ReplyGlyph({super.key, required this.color, this.size = 9});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ReplyGlyphPainter(color)),
    );
  }

  /// Builds the reply-arrow [Path] for a square box of side [side] — pure, unit-testable.
  static Path replyPath(double side) {
    final s = side / 512.0;
    return Path()
      ..moveTo(8.309 * s, 189.836 * s)
      ..lineTo(184.313 * s, 37.851 * s)
      ..cubicTo(199.719 * s, 24.546 * s, 224 * s, 35.347 * s, 224 * s, 56.015 * s)
      ..lineTo(224 * s, 136.068 * s)
      ..cubicTo(384.629 * s, 137.907 * s, 512 * s, 170.1 * s, 512 * s, 322.326 * s)
      ..cubicTo(512 * s, 383.767 * s, 472.419 * s, 444.635 * s, 428.667 * s, 476.458 * s)
      ..cubicTo(415.014 * s, 486.389 * s, 395.556 * s, 473.925 * s, 400.59 * s, 457.827 * s)
      ..cubicTo(445.934 * s, 312.815 * s, 379.083 * s, 274.317 * s, 224 * s, 272.085 * s)
      ..lineTo(224 * s, 360 * s)
      ..cubicTo(224 * s, 380.7 * s, 199.7 * s, 391.453 * s, 184.313 * s, 378.164 * s)
      ..lineTo(8.309 * s, 226.164 * s)
      ..cubicTo(-2.762 * s, 216.602 * s, -2.777 * s, 199.411 * s, 8.309 * s, 189.836 * s)
      ..close();
  }
}

class _ReplyGlyphPainter extends CustomPainter {
  final Color color;
  _ReplyGlyphPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(ReplyGlyph.replyPath(size.shortestSide), fill);
  }

  @override
  bool shouldRepaint(covariant _ReplyGlyphPainter old) => old.color != color;
}
