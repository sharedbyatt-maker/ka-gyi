import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/paper.dart';

/// The slow sky moves independently of the scrollable garden.
class Sky extends StatefulWidget {
  final Widget child;
  const Sky({super.key, required this.child});
  @override
  State<Sky> createState() => _SkyState();
}

class _SkyState extends State<Sky> with SingleTickerProviderStateMixin {
  late final breeze =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))
        ..repeat(reverse: true);
  @override
  void dispose() {
    breeze.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: _Sky(breeze))),
        widget.child
      ]);
}

class _Sky extends CustomPainter {
  final Animation<double> breeze;
  _Sky(this.breeze) : super(repaint: breeze);
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFE2F5EF), cream, Color(0xFFFFEED6)],
              stops: [0, .57, 1]).createShader(rect));
    for (int i = 0; i < 5; i++) {
      final pos = Offset(
          (i.isEven ? 0.09 : .9) * s.width + sin(breeze.value * pi + i) * 28,
          s.height * (.09 + .19 * i));
      final cloud = Paint()..color = Colors.white.withAlpha(196);
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: pos, width: 94, height: 21),
              const Radius.circular(13)),
          cloud);
      for (int j = -1; j <= 1; j++) {
        c.drawCircle(pos + Offset(j * 20.0, -11), j == 0 ? 22 : 14, cloud);
      }
    }
  }

  @override
  bool shouldRepaint(_Sky old) => old.breeze != breeze;
}

void garden(Canvas c, Size s, int count) {
  void dot(double x, double y, double radius, Color color) =>
      c.drawCircle(Offset(x, y), radius, Paint()..color = color);
  for (int i = 0; i < count; i += 2) {
    c.save();
    final right = i % 4 != 0;
    c.translate(right ? s.width - 38 : 38, 65 + i * 136);
    if (right) c.scale(-1, 1);
    c.drawOval(const Rect.fromLTWH(-33, 19, 73, 14),
        Paint()..color = const Color(0xFFDCE7C6));
    final stem = Paint()
      ..color = const Color(0xFFB47849)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawPath(
        Path()
          ..moveTo(0, 23)
          ..lineTo(0, -14)
          ..moveTo(0, 10)
          ..lineTo(-10, 1),
        stem);
    final leaf = i % 6 == 0 ? const Color(0xFF75BDA0) : const Color(0xFFA8C977);
    dot(-11, -12, 15, leaf);
    dot(11, -14, 16, leaf);
    dot(0, -27, 19, leaf);
    dot(-6, -33, 6, paper.withAlpha(80));
    dot(-14, -10, 4, orange);
    dot(9, -22, 4, coral);
    for (final dx in [-23.0, 21.0, 33.0]) {
      final dy = dx == 21 ? 11.0 : 22.0;
      c.drawLine(
          Offset(dx, dy + 7),
          Offset(dx, dy),
          Paint()
            ..color = teal
            ..strokeWidth = 2);
      for (int j = 0; j < 5; j++) {
        dot(dx + cos(j * pi * .4) * 3, dy + sin(j * pi * .4) * 3, 2.6,
            dx == 21 ? coral : paper);
      }
      dot(dx, dy, 2, amber);
    }
    c.restore();
  }
}
