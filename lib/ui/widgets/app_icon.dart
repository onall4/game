import 'dart:math';

import 'package:flutter/material.dart';

/// 自绘图标，线条与微信小游戏版一致。
enum AppIcons {
  back,
  close,
  check,
  question,
  refresh,
  undo,
  restart,
  trophy,
  trophyOutline,
  swipeDown,
  bulb,
  bulbFill,
  copy,
  tune,
  volume,
  vibration,
  trash,
  edit,
  bolt,
  lock,
  unlock,
  target,
  backspace,
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, required this.color});

  final AppIcons icon;

  /// 边长；为 null 时填满可用空间。
  final double? size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(painter: _IconPainter(icon, color));
    return size == null
        ? SizedBox.expand(child: paint)
        : SizedBox.square(dimension: size, child: paint);
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color);

  final AppIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.translate(size.width / 2, size.height / 2);
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, s * 0.1)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 坐标都以边长为单位，原点在图标中心
    Path points(List<double> p, {bool close = false}) {
      final path = Path()..moveTo(p[0] * s, p[1] * s);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i] * s, p[i + 1] * s);
      }
      if (close) path.close();
      return path;
    }

    void line(List<double> p) => canvas.drawPath(points(p), stroke);
    void outline(List<double> p) =>
        canvas.drawPath(points(p, close: true), stroke);
    void poly(List<double> p) => canvas.drawPath(points(p, close: true), fill);
    Rect circle(double x, double y, double r) =>
        Rect.fromCircle(center: Offset(x * s, y * s), radius: r * s);
    void arc(double x, double y, double r, double from, double to) => canvas
        .drawArc(circle(x, y, r), from * pi, (to - from) * pi, false, stroke);
    void dot(double x, double y, double r) =>
        canvas.drawCircle(Offset(x * s, y * s), r * s, fill);
    void rect(double x, double y, double w, double h, Paint paint) =>
        canvas.drawRect(Rect.fromLTWH(x * s, y * s, w * s, h * s), paint);
    Path bulb(double r, double half) => Path()
      ..arcTo(circle(0, -0.08, r), 0.8 * pi, 1.4 * pi, true)
      ..lineTo(half * s, 0.17 * s)
      ..lineTo(-half * s, 0.17 * s)
      ..close();
    Path cup(
      double top,
      double w1,
      double w2,
      double y2,
      double w3,
      double y3,
    ) => Path()
      ..moveTo(-w1 * s, top * s)
      ..lineTo(w1 * s, top * s)
      ..lineTo(w2 * s, -0.05 * s)
      ..quadraticBezierTo(w3 * s, y2 * s, 0, y3 * s)
      ..quadraticBezierTo(-w3 * s, y2 * s, -w2 * s, -0.05 * s)
      ..close();

    switch (icon) {
      case AppIcons.back:
        line([0.32, 0, -0.3, 0]);
        line([-0.05, -0.27, -0.32, 0, -0.05, 0.27]);
      case AppIcons.close:
        line([-0.25, -0.25, 0.25, 0.25]);
        line([0.25, -0.25, -0.25, 0.25]);
      case AppIcons.check:
        line([-0.28, 0.02, -0.08, 0.22, 0.3, -0.2]);
      case AppIcons.question:
        canvas.drawPath(
          Path()
            ..arcTo(circle(0, -0.13, 0.17), 1.05 * pi, 1.3 * pi, true)
            ..lineTo(0, 0.12 * s),
          stroke,
        );
        dot(0, 0.3, 0.045);
      case AppIcons.refresh:
        arc(0, 0, 0.27, -0.25, 1.45);
        final x = cos(-0.25 * pi) * 0.27, y = sin(-0.25 * pi) * 0.27;
        poly([x + 0.13, y - 0.13, x + 0.14, y + 0.08, x - 0.07, y + 0.07]);
      case AppIcons.undo:
        canvas.drawPath(
          Path()
            ..moveTo(-0.22 * s, -0.08 * s)
            ..lineTo(0.08 * s, -0.08 * s)
            ..arcTo(circle(0.08, 0.07, 0.15), -pi / 2, pi, false)
            ..lineTo(-0.12 * s, 0.22 * s),
          stroke,
        );
        poly([-0.32, -0.08, -0.14, -0.22, -0.14, 0.06]);
      case AppIcons.restart:
        arc(0, 0.03, 0.25, -0.6, 1.2);
        poly([-0.2, -0.33, -0.02, -0.24, -0.2, -0.08]);
      case AppIcons.trophy:
        canvas.drawPath(cup(-0.3, 0.22, 0.2, 0.12, 0.15, 0.13), fill);
        rect(-0.05, 0.1, 0.1, 0.13, fill);
        rect(-0.17, 0.22, 0.34, 0.08, fill);
        arc(-0.22, -0.14, 0.1, 0.5, 1.5);
        arc(0.22, -0.14, 0.1, -0.5, 0.5);
      case AppIcons.trophyOutline:
        canvas.drawPath(cup(-0.28, 0.2, 0.18, 0.1, 0.13, 0.11), stroke);
        line([0, 0.12, 0, 0.24]);
        line([-0.14, 0.27, 0.14, 0.27]);
      case AppIcons.swipeDown:
        line([0, -0.28, 0, 0.22]);
        line([-0.14, 0.08, 0, 0.24, 0.14, 0.08]);
      case AppIcons.bulb:
        canvas.drawPath(bulb(0.2, 0.08), stroke);
        line([-0.08, 0.27, 0.08, 0.27]);
      case AppIcons.bulbFill:
        canvas.drawPath(bulb(0.22, 0.09), fill);
        rect(-0.09, 0.22, 0.18, 0.08, fill);
      case AppIcons.copy:
        rect(-0.12, -0.16, 0.34, 0.42, stroke);
        line([-0.22, 0.14, -0.22, -0.28, 0.1, -0.28]);
      case AppIcons.tune:
        for (final (y, x) in const [(-0.2, 0.12), (0.0, -0.12), (0.2, 0.05)]) {
          line([-0.3, y, 0.3, y]);
          dot(x, y, 0.075);
        }
      case AppIcons.volume:
        poly([
          -0.3,
          -0.1,
          -0.16,
          -0.1,
          0.02,
          -0.27,
          0.02,
          0.27,
          -0.16,
          0.1,
          -0.3,
          0.1,
        ]);
        arc(0.04, 0, 0.14, -1 / 3.2, 1 / 3.2);
        arc(0.04, 0, 0.26, -1 / 3.2, 1 / 3.2);
      case AppIcons.vibration:
        rect(-0.1, -0.27, 0.2, 0.54, stroke);
        line([-0.2, -0.12, -0.2, 0.12]);
        line([0.2, -0.12, 0.2, 0.12]);
        line([-0.3, -0.06, -0.3, 0.06]);
        line([0.3, -0.06, 0.3, 0.06]);
      case AppIcons.trash:
        line([-0.26, -0.2, 0.26, -0.2]);
        line([-0.08, -0.2, -0.08, -0.28, 0.08, -0.28, 0.08, -0.2]);
        line([-0.18, -0.2, -0.14, 0.28, 0.14, 0.28, 0.18, -0.2]);
      case AppIcons.edit:
        canvas.rotate(pi / 4);
        rect(-0.07, -0.3, 0.14, 0.46, stroke);
        poly([-0.07, 0.18, 0.07, 0.18, 0, 0.32]);
      case AppIcons.bolt:
        poly([
          0.06,
          -0.34,
          -0.2,
          0.05,
          -0.02,
          0.05,
          -0.08,
          0.34,
          0.2,
          -0.06,
          0.02,
          -0.06,
        ]);
      case AppIcons.lock:
        rect(-0.2, -0.04, 0.4, 0.32, fill);
        canvas.drawPath(
          Path()
            ..moveTo(-0.13 * s, -0.02 * s)
            ..lineTo(-0.13 * s, -0.08 * s)
            ..arcTo(circle(0, -0.08, 0.13), pi, pi, false)
            ..lineTo(0.13 * s, -0.02 * s),
          stroke,
        );
      case AppIcons.unlock:
        rect(-0.2, -0.04, 0.4, 0.32, fill);
        arc(0.13, -0.12, 0.13, 1, 2);
      case AppIcons.target:
        canvas.drawOval(circle(0, 0, 0.28), stroke);
        dot(0, 0, 0.12);
      case AppIcons.backspace:
        outline([-0.32, 0, -0.16, -0.22, 0.3, -0.22, 0.3, 0.22, -0.16, 0.22]);
        line([-0.02, -0.09, 0.16, 0.09]);
        line([0.16, -0.09, -0.02, 0.09]);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color;
}
