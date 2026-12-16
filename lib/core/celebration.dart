import 'dart:math';
import 'package:flutter/material.dart';
import 'paper.dart';

class Celebration extends StatelessWidget {
  final Widget child;
  const Celebration({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 1900),
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, v, child) =>
          CustomPaint(foregroundPainter: _Shower(v), child: child));
}

class _Shower extends CustomPainter {
  final double t;
  _Shower(this.t);
  @override
  void paint(Canvas c, Size s) {
    if (t == 1) return;
    final r = Random(71);
    for (int i = 0; i < 58; i++) {
      final x = r.nextDouble() * s.width;
      final y = s.height * (t * 1.65 - r.nextDouble() * .65);
      if (y < 0 || y > s.height) continue;
      c.save();
      c.translate(x + 12 * sin(i + t * 8), y);
      c.rotate(i + t * 10);
      c.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-3, -6, 6, 12), const Radius.circular(2)),
          Paint()
            ..color = [amber, orange, amber, teal, amber][i % 5]
                .withAlpha(((1 - t) * 310).round().clamp(0, 255)));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Shower old) => old.t != t;
}
