import 'dart:math';
import 'dart:ui';
import 'package:path_drawing/path_drawing.dart';

class TracingEngine {
  static const step = 2.2;
  final List<Path> paths;
  late final List<List<Offset>> strokes;
  int stroke = 0, previous = 0, misses = 0;
  Offset? _last;
  bool _off = false;
  final _history = <(int, int, int)>[];

  TracingEngine(List<String> svg) : paths = svg.map(parseSvgPathData).toList() {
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
    _history.add((stroke, previous, misses));
    if ((point - cursor).distance > 20) return _reject();
    _last = point;
    return true;
  }

  bool _reject() {
    if (!_off) misses++;
    _off = true;
    return false;
  }

  bool move(Offset point) {
    if (done || _last == null) return false;
    final travel = (point - _last!).distance;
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
    if (nearest < previous - 3 ||
        distance > 18 ||
        travel > 42 ||
        (point - cursor).distance > forward * step + 18) {
      return _reject();
    }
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
    end();
    if (_history.isEmpty) return;
    final snapshot = _history.removeLast();
    stroke = snapshot.$1;
    previous = snapshot.$2;
    misses = snapshot.$3;
  }

  void clear() {
    end();
    _history.clear();
    stroke = previous = misses = 0;
  }
}
