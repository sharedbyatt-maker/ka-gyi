import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';
import '../../core/paper.dart';
import 'tracing_engine.dart';

enum Board { guided, blank, reference }

class Notebook extends CustomPainter {
  final TracingEngine engine;
  final Board board;
  final List<List<Offset>> lines;
  final double pulse;
  final double? demo;
  Notebook(this.engine, this.board, this.lines, this.pulse, this.demo);
  Paint pen(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void draw(Canvas c, List<Offset> points, Paint paint) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      c.drawCircle(
          points.first, paint.strokeWidth / 2, Paint()..color = paint.color);
      return;
    }
    c.drawPath(Path()..addPolygon(points, false), paint);
  }

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 400, size.height / 360);
    for (double y = 60; y < 350; y += 60) {
      c.drawLine(Offset(0, y), Offset(400, y), pen(border, 1));
    }
    if (board == Board.blank) {
      for (final line in lines) {
        draw(c, line, pen(coral, 12));
      }
      return;
    }
    final ref = board == Board.reference;
    for (final path in engine.paths) {
      c.drawPath(path, pen(ref ? teal : road, ref ? 16 : 34));
    }
    if (!ref) {
      for (final path in engine.paths) {
        c.drawPath(
            dashPath(path, dashArray: CircularIntervalList<double>([8, 10])),
            pen(Colors.white, 4));
      }
    }
    final strokes = engine.strokes;
    int remaining = demo == null
        ? 0
        : (strokes.fold<int>(0, (s, v) => s + v.length) * demo!).floor();
    for (final (index, points) in strokes.indexed) {
      if (ref) {
        final start = points.first;
        c.drawCircle(start, 18, Paint()..color = amber);
        final label = TextPainter(
            text: TextSpan(text: '${index + 1}', style: title(23)),
            textDirection: TextDirection.ltr)
          ..layout();
        label.paint(c, start - Offset(label.width / 2, label.height / 2));
        continue;
      }
      int n;
      if (demo != null) {
        n = remaining.clamp(0, points.length);
        remaining -= n;
      } else {
        n = index < engine.stroke
            ? points.length
            : index == engine.stroke && engine.previous > 0
                ? engine.previous + 1
                : 0;
      }
      draw(c, points.take(n).toList(), pen(coral, 15));
      if (n > 0 && n < points.length) {
        final tip = points[n - 1];
        for (int j = 0; j < 4; j++) {
          final at =
              tip + Offset.fromDirection(j * pi / 2 + pulse, 19 + 6 * pulse);
          final brush = pen(amber, 3);
          for (final d in [const Offset(4, 0), const Offset(0, 4)]) {
            c.drawLine(at - d, at + d, brush);
          }
        }
      }
    }
    if (ref || engine.done || demo != null) return;
    final origin = engine.cursor;
    final path = strokes[engine.stroke];
    final ahead = path[min(engine.previous + 6, path.length - 1)];
    c.drawCircle(
        origin,
        20 + pulse * 6,
        Paint()
          ..color = teal.withAlpha(62)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4));
    c.drawCircle(origin, 16, Paint()..color = teal);
    c.save();
    c.translate(origin.dx, origin.dy);
    c.rotate((ahead - origin).direction);
    c.drawPath(
        Path()
          ..moveTo(-8, 0)
          ..lineTo(8, 0)
          ..moveTo(1, -7)
          ..lineTo(8, 0)
          ..lineTo(1, 7),
        pen(Colors.white, 3.5));
    c.restore();
  }

  @override
  bool shouldRepaint(Notebook old) => true;
}
