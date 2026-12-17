import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/paper.dart';
import 'skill.dart';
import 'tracing_engine.dart';

enum Board { guided, blank, reference }

// Weak keys let cleared strokes be collected along with their geometry.
class InkCache {
  final shapes = Expando<(int, double, Path, List<Offset>)>();
}

class Notebook extends CustomPainter {
  final TracingEngine engine;
  final Board board;
  final List<List<Offset>> lines;
  final double pulse;
  final double? demo;
  final bool hint;
  final int? retry;
  final List<double> widths;
  final InkCache? cache;
  Notebook(this.engine, this.board, this.lines, this.pulse, this.demo,
      {this.cache, this.hint = false, this.retry, this.widths = const []});

  Paint pen(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void crayon(Canvas c, List<Offset> points, double width, Color color) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      c.drawCircle(points.first, width / 2, Paint()..color = color);
      return;
    }
    final entry = cache?.shapes[points];
    if (entry != null && entry.$1 == points.length && entry.$2 == width) {
      c.drawPath(entry.$3, pen(color, width));
      c.drawPoints(ui.PointMode.points, entry.$4, pen(paper.withAlpha(88), 1.6));
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length - 1; i++) {
      final middle = (points[i] + points[i + 1]) * .5;
      path.quadraticBezierTo(points[i].dx, points[i].dy, middle.dx, middle.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    c.drawPath(path, pen(color, width));
    final flecks = <Offset>[];
    for (int i = 1; i < points.length; i++) {
      final delta = points[i] - points[i - 1];
      final n = (delta.distance / 2).ceil().clamp(1, 80);
      for (int j = 0; j < n; j++) {
        final seed = i * 31 + j * 19;
        flecks.add(points[i - 1] +
            delta * (j / n) +
            Offset.fromDirection(seed * .71, width * (seed % 13) / 27));
      }
    }
    cache?.shapes[points] = (points.length, width, path, flecks);
    c.drawPoints(ui.PointMode.points, flecks, pen(paper.withAlpha(88), 1.6));
  }

  void hand(Canvas c, Offset tip) {
    c.save();
    c.translate(tip.dx, tip.dy);
    if (tip.dx > 305) c.scale(-1, 1);
    c.rotate(-.32);
    final glove = Path()
      ..moveTo(-6, 25)
      ..lineTo(-6, 1)
      ..cubicTo(-6, -9, 6, -9, 6, 1)
      ..lineTo(6, 15)
      ..quadraticBezierTo(13, 9, 17, 17)
      ..quadraticBezierTo(24, 12, 28, 20)
      ..quadraticBezierTo(38, 16, 38, 30)
      ..quadraticBezierTo(38, 44, 30, 51)
      ..lineTo(4, 51)
      ..lineTo(-16, 31)
      ..quadraticBezierTo(-21, 19, -11, 21)
      ..close();
    c.drawShadow(glove, ink, 4, false);
    c.drawPath(glove, Paint()..color = paper);
    c.drawPath(glove, pen(ink, 2.4));
    c.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 48, 34, 11), const Radius.circular(4)),
        Paint()..color = teal);
    c.restore();
  }

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 400, size.height / 360);
    for (double y = 60; y < 350; y += 60) {
      c.drawLine(Offset(0, y), Offset(400, y), pen(border, 1));
    }
    if (board == Board.blank && demo == null) {
      for (final (i, line) in lines.indexed) {
        crayon(c, line, i < widths.length ? widths[i] : 12,
            i == retry ? orange : coral);
      }
      return;
    }
    final ref = board == Board.reference;
    final strokes = engine.strokes;
    if (ref || engine.skill == Skill.beginner || demo != null) {
      for (final path in engine.paths) {
        c.drawPath(path, pen(ref ? teal : road, ref ? 16 : 48));
      }
      if (!ref) {
        for (final path in engine.guides) {
          c.drawPath(path, pen(Colors.white, 5));
        }
      }
    } else if (engine.skill == Skill.intermediate) {
      for (final line in strokes) {
        for (int i = 0; i < line.length; i += 8) {
          c.drawCircle(line[i], 5, Paint()..color = const Color(0xFFE794AA));
        }
      }
    }
    int remaining = demo == null
        ? 0
        : (strokes.fold<int>(0, (s, v) => s + v.length) * demo!).floor();
    Offset? tip;
    for (final (index, points) in strokes.indexed) {
      if (ref) {
        final start = points.first;
        c.drawCircle(start, 18, Paint()..color = amber);
        final label = TextPainter(
            text: TextSpan(text: '${index + 1}', style: title(23)),
            textDirection: TextDirection.ltr)
          ..layout();
        label.paint(c, start - Offset(label.width / 2, label.height / 2));
        label.dispose();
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
      if (n > 0) {
        crayon(c, n == points.length ? points : points.sublist(0, n), 15, coral);
      }
      if (n > 0) tip = points[n - 1];
    }
    if (ref) return;
    if (demo != null) {
      hand(c, tip ?? strokes.first.first);
      return;
    }
    if (engine.done) return;
    final origin = engine.cursor;
    final path = strokes[engine.stroke];
    final ahead = path[min(engine.previous + 6, path.length - 1)];
    if (engine.previous > 0) {
      for (int j = 0; j < 4; j++) {
        final at =
            origin + Offset.fromDirection(j * pi / 2 + pulse, 22 + 6 * pulse);
        for (final d in [const Offset(4, 0), const Offset(0, 4)]) {
          c.drawLine(at - d, at + d, pen(amber, 3));
        }
      }
    }
    final correcting = engine.correction != null;
    if (!hint && !correcting && engine.previous == 0 &&
        engine.skill != Skill.advanced) {
      for (final i in [12, 18, 24]) {
        if (i < path.length) {
          c.drawCircle(path[i], 5 - i / 8, Paint()..color = ink.withAlpha(160));
        }
      }
    }
    if (hint || correcting) {
      final end = min(engine.previous + 36, path.length - 1);
      c.drawPath(
          Path()..addPolygon(path.sublist(engine.previous, end + 1), false),
          pen(amber.withAlpha(160), 17));
    }
    if (engine.skill != Skill.advanced ||
        !engine.tracing ||
        engine.previous == 0 ||
        hint ||
        correcting) {
      final color = correcting ? const Color(0xFFBD6323) : teal;
      c.drawCircle(
          origin, 19 + pulse * 6, Paint()..color = color.withAlpha(55));
      c.drawCircle(origin, 16, Paint()..color = color);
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
    if (hint) {
      hand(c,
          path[min(path.length - 1, engine.previous + (pulse * 32).round())]);
    }
  }

  @override
  bool shouldRepaint(Notebook old) => true;
}
