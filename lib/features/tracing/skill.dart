import 'dart:math';
import 'dart:ui';

enum Skill {
  beginner('အခြေခံ', 'Beginner', 24),
  intermediate('အလယ်အလတ်', 'Intermediate', 18),
  advanced('အဆင့်မြင့်', 'Advanced', 14),
  master('ကျွမ်းကျင်', 'Master', 0);

  const Skill(this.my, this.en, this.radius);
  final String my, en;
  final double radius;
}

enum Correction { start, reverse, returnToDot, slowDown }

class ShapeResult {
  final int score;
  final int? retryStroke;
  const ShapeResult(this.score, this.retryStroke);
  bool get passed => retryStroke == null;
}

/// Compare strokes in order at equal distances along each curve. Allow a
/// modest translation and uniform scale, preserving proportions and direction.
ShapeResult checkShape(List<List<Offset>> model, List<List<Offset>> input) {
  if (input.length != model.length || input.isEmpty) {
    return ShapeResult(0, min(input.length, model.length - 1));
  }
  Rect bounds(List<List<Offset>> lines) => lines
      .expand((line) => line)
      .fold<Rect?>(
          null,
          (box, v) => box == null
              ? Rect.fromPoints(v, v)
              : box.expandToInclude(Rect.fromPoints(v, v)))!;
  if (input.any((line) => line.length < 2)) {
    return ShapeResult(0, input.indexWhere((line) => line.length < 2));
  }
  final a = bounds(model), b = bounds(input);
  final scale = a.longestSide / max(b.longestSide, 1);
  if (scale < .65 || scale > 1.8) return const ShapeResult(0, 0);
  int worst = 100, index = 0;
  for (int i = 0; i < model.length; i++) {
    final reference = _curve(model[i]);
    final filtered = _smooth(input[i]);
    final actual =
        _curve(filtered.map((v) => (v - b.center) * scale + a.center).toList());
    if (actual == null || reference == null) return ShapeResult(0, i);
    double total = 0, peak = 0;
    for (int k = 0; k <= 48; k++) {
      final u =
          reference.getTangentForOffset(reference.length * k / 48)!.position;
      final v = actual.getTangentForOffset(actual.length * k / 48)!.position;
      final d = (u - v).distance;
      total += d;
      peak = max(peak, d);
    }
    final penalty = total / 49 * 1.15 +
        peak * .26 +
        35 * (actual.length / reference.length - 1).abs();
    final score = (100 - penalty).round().clamp(0, 100);
    if (score < worst) {
      worst = score;
      index = i;
    }
  }
  return ShapeResult(worst, worst >= 65 ? null : index);
}

PathMetric? _curve(List<Offset> points) {
  final curves = (Path()..addPolygon(points, false)).computeMetrics().iterator;
  return curves.moveNext() ? curves.current : null;
}

// Suppress dense touch jitter without rounding sparse corners or endpoints.
List<Offset> _smooth(List<Offset> points) => [
  points.first,
  for (var i = 1; i < points.length - 1; i++)
    if (_reverses(points[i] - points[i - 1], points[i + 1] - points[i]) &&
        (points[i] - points[i - 1]).distance < 5 &&
        (points[i] - points[i + 1]).distance < 5)
      (points[i - 1] + points[i] * 2 + points[i + 1]) / 4
    else
      points[i],
  points.last,
];

bool _reverses(Offset incoming, Offset outgoing) =>
    incoming.dx * outgoing.dx + incoming.dy * outgoing.dy < 0;
