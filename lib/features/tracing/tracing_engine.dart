import 'dart:math';
import 'dart:ui';
import 'package:path_drawing/path_drawing.dart';

import 'skill.dart';

class TracingEngine {
  final Skill skill;
  final int best;
  Correction? correction;
  final double assistance;
  double get tolerance =>
      skill.radius + assistance.clamp(-1.0,3.0) - best.clamp(0, 3) + min(misses, 3) * 1.5;
  late final guides = [
    for (final path in paths)
      dashPath(path, dashArray: CircularIntervalList<double>([8, 10]))
  ];
  static const step = 2.2;
  final List<Path> paths;
  late final List<List<Offset>> strokes;
  int stroke = 0, previous = 0, misses = 0;
  Offset? _last;
  bool _off = false;
  final _history = <(int, int, int)>[];

  TracingEngine(List<String> svg, {this.skill = Skill.beginner, this.assistance = 0, this.best = 0})
      : paths = svg.map(parseSvgPathData).toList() {
    strokes = [
      for (final path in paths)
        for (final metric in path.computeMetrics())
          [
            for (double d = 0; d < metric.length; d += step)
              metric.getTangentForOffset(d)!.position,
            metric.getTangentForOffset(metric.length)!.position
          ]
    ];
  }

  bool get tracing => _last != null;
  bool get done => stroke == strokes.length;
  int get stars => misses == 0
      ? 3
      : misses <= 3
          ? 2
          : 1;
  Offset get cursor => strokes[stroke][previous];

  bool start(Offset point) {
    if (done) return false;
    end();
    if ((point - cursor).distance > tolerance + 2) {
      return _reject(Correction.start);
    }
    _history.add((stroke, previous, misses));
    correction = null;
    _last = point;
    return true;
  }

  bool _reject(Correction reason) {
    correction = reason;
    if (!_off) misses++;
    _off = true;
    return false;
  }

  bool move(Offset point) {
    if (done || _last == null) return false;
    final travel = (point - _last!).distance;
    if (travel < .35) return false;
    final forward = min(12, ((3 + travel * 1.7) / step).ceil());
    final points = strokes[stroke];
    int nearest = previous;
    double distance = (point - cursor).distance;
    // Only compare the local neighborhood so loops may cross earlier ink.
    for (int i = max(0, previous - 20);
        i <= min(points.length - 1, previous + forward);
        i++) {
      final gap = (point - points[i]).distance;
      if (gap < distance) {
        nearest = i;
        distance = gap;
      }
    }
    if (nearest < previous - 3) return _reject(Correction.reverse);
    if (travel > 42) return _reject(Correction.slowDown);
    if (distance > tolerance ||
        (point - cursor).distance > forward * step + tolerance) {
      return _reject(Correction.returnToDot);
    }
    // Reject a chord across a tight bend even when both ends are on the road.
    if (nearest > previous + 2) {
      final delta = point - _last!;
      for (int i = previous + 1; i < nearest; i++) {
        final offset = points[i] - _last!;
        final t = ((offset.dx * delta.dx + offset.dy * delta.dy) /
                delta.distanceSquared).clamp(0.0, 1.0);
        if ((offset - delta * t).distance > tolerance) {
          return _reject(Correction.returnToDot);
        }
      }
    }
    correction = null;
    _last = point;
    _off = false;
    previous = max(previous, nearest);
    if (previous >= points.length - 2) {
      stroke++;
      previous = 0;
      end();
    }
    return true;
  }

  void end() {
    _last = null;
    _off = false;
  }

  void undo() {
    correction = null;
    end();
    if (_history.isEmpty) return;
    final snapshot = _history.removeLast();
    stroke = snapshot.$1;
    previous = snapshot.$2;
    misses = snapshot.$3;
  }

  void clear() {
    correction = null;
    end();
    _history.clear();
    stroke = previous = misses = 0;
  }
}
