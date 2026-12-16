import 'package:flutter/widgets.dart';

// MARK: - Moderation glyphs — 留言檢舉與封鎖四個手繪 glyph（rb-flutter-comment-moderation）
//
// Design: `design/shared/icons.jsx` 的 `block` / `warning` / `person` / `mail`（24px viewBox）。
// 沿用本套件既有作法：`CustomPaint` + `CustomPainter`，座標逐一取自 icons.jsx，以 `size / 24` 縮放。
//
// icon-authoring 規則 1（arc 一律先轉貝茲）：四個 glyph **都沒有 arc 指令**——圓一律用 `drawCircle`、
// 圓角矩形一律用 `RRect`、其餘皆直線 / 三次貝茲，不存在 arc 退化的風險。
//
// 規則 2（最小實際尺寸預覽）：長按選單 18、更多選單 20、聯絡提示 16；golden `moderation-glyphs` 以這三個
// 實際尺寸並排釘住。描邊以路徑為中心向兩側各延伸半個線寬，所以「圓環內緣直徑 = 中心線直徑 − 線寬」
// （不是 − 2×線寬）：`block` 在 18px 時線寬 1.8×18/24 = 1.35、中心線直徑 17×18/24 = 12.75、
// 內緣直徑 11.4（> 0，不是實心）；20px 時 1.5 / 14.17 / 12.67。本檔沒有用 `Border` 寬度組造型的 glyph，
// 全部走 `Canvas` 路徑，所以沒有「borderWidth×2 = 容器尺寸」的塌縮風險。

/// `Icons.block`：圓 + 斜線（stroke 1.8、round cap / join、無 arc）。
class BlockGlyph extends StatelessWidget {
  final Color color;
  final double size;

  const BlockGlyph({super.key, required this.color, this.size = 18});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BlockPainter(color)),
      );
}

/// `Icons.warning`：三角形 + 豎線 + 實心點（stroke 2、round cap / join）。
class WarningGlyph extends StatelessWidget {
  final Color color;
  final double size;

  const WarningGlyph({super.key, required this.color, this.size = 18});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _WarningPainter(color)),
      );
}

/// `Icons.person`：實心圓頭 + 肩（fill）。
class PersonFillGlyph extends StatelessWidget {
  final Color color;
  final double size;

  const PersonFillGlyph({super.key, required this.color, this.size = 18});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _PersonFillPainter(color)),
      );
}

/// `Icons.mail`：圓角矩形信封 + V 形封口（stroke 1.9、round cap / join）。
class MailGlyph extends StatelessWidget {
  final Color color;
  final double size;

  const MailGlyph({super.key, required this.color, this.size = 16});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _MailPainter(color)),
      );
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.fill;

class _BlockPainter extends CustomPainter {
  final Color color;
  _BlockPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    final paint = _stroke(color, 1.8 * s);
    canvas.drawCircle(Offset(12 * s, 12 * s), 8.5 * s, paint);
    canvas.drawLine(Offset(6 * s, 6 * s), Offset(18 * s, 18 * s), paint);
  }

  @override
  bool shouldRepaint(covariant _BlockPainter old) => old.color != color;
}

class _WarningPainter extends CustomPainter {
  final Color color;
  _WarningPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    final paint = _stroke(color, 2 * s);
    final triangle = Path()
      ..moveTo(12 * s, 3.5 * s)
      ..lineTo(21.5 * s, 20.5 * s)
      ..lineTo(2.5 * s, 20.5 * s)
      ..close();
    canvas.drawPath(triangle, paint);
    canvas.drawLine(Offset(12 * s, 9.5 * s), Offset(12 * s, 14.5 * s), paint);
    canvas.drawCircle(Offset(12 * s, 17.5 * s), 1.1 * s, _fill(color));
  }

  @override
  bool shouldRepaint(covariant _WarningPainter old) => old.color != color;
}

class _PersonFillPainter extends CustomPainter {
  final Color color;
  _PersonFillPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    final fill = _fill(color);
    canvas.drawCircle(Offset(12 * s, 8 * s), 3.4 * s, fill);
    final shoulders = Path()
      ..moveTo(5.2 * s, 19 * s)
      ..cubicTo(5.2 * s, 14.4 * s, 8.4 * s, 12.8 * s, 12 * s, 12.8 * s)
      ..cubicTo(15.6 * s, 12.8 * s, 18.8 * s, 14.4 * s, 18.8 * s, 19 * s)
      ..close();
    canvas.drawPath(shoulders, fill);
  }

  @override
  bool shouldRepaint(covariant _PersonFillPainter old) => old.color != color;
}

class _MailPainter extends CustomPainter {
  final Color color;
  _MailPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    final paint = _stroke(color, 1.9 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3 * s, 5 * s, 18 * s, 14 * s),
        Radius.circular(2 * s),
      ),
      paint,
    );
    final flap = Path()
      ..moveTo(3.5 * s, 6.5 * s)
      ..lineTo(12 * s, 12 * s)
      ..lineTo(20.5 * s, 6.5 * s);
    canvas.drawPath(flap, paint);
  }

  @override
  bool shouldRepaint(covariant _MailPainter old) => old.color != color;
}
