import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 朱红印章：方形、留白字、内框线。
///
/// [text] 为一个字或四个字；四个字排成 2×2，按行从左到右读，
/// 与旁边横排的书名读法一致。[angle] 为弧度。
class Seal extends StatelessWidget {
  const Seal(this.text, {super.key, required this.size, this.angle = 0});

  final String text;
  final double size;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: text,
      child: Transform.rotate(
        angle: angle,
        child: CustomPaint(
          size: Size.square(size),
          painter: _SealPainter(text),
        ),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  _SealPainter(this.text);

  final String text;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(s * 0.1)),
      Paint()..color = AppColors.seal,
    );
    final line = s * 0.035 < 1 ? 1.0 : s * 0.035;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(s * 0.08 + line / 2),
        Radius.circular(s * 0.05),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = line
        ..color = AppColors.paper,
    );
    final chars = text.characters.toList();
    final grid = chars.length == 4;
    final fontSize = s * (grid ? 0.34 : 0.56);
    for (final (i, ch) in chars.indexed) {
      final offset = grid
          ? Offset(
              (i % 2 - 0.5) * fontSize * 1.05,
              (i ~/ 2 - 0.5) * fontSize * 1.05,
            )
          : Offset.zero;
      paintCentered(
        canvas,
        ch,
        rect.center + offset,
        AppText.serif.copyWith(fontSize: fontSize, color: AppColors.paper),
      );
    }
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.text != text;
}

/// 以 [center] 为中心画一行文字。
void paintCentered(Canvas canvas, String text, Offset center, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - painter.size.center(Offset.zero));
  painter.dispose();
}
