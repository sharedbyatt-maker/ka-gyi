import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/features/tracing/tracing_engine.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TracingEngine e;
  setUp(() => e = TracingEngine(['M0 0 L100 0']));
  test('2.2 grid sampling retains endpoint', () {
    expect(e.strokes.single.length, 47);
    expect(e.strokes.single[1].dx, closeTo(2.2, .001));
    expect(e.strokes.single.last.dx, closeTo(100, .001));
  });
  test('forward progress capped at twelve samples', () {
    e.start(Offset.zero);
    expect(e.move(const Offset(32, 0)), isTrue);
    expect(e.previous, 12);
  });
  test('cannot jump to end or resume from a skipped point', () {
    expect(e.start(const Offset(99, 0)), isFalse);
    expect(e.move(const Offset(100, 0)), isFalse);
    e.start(Offset.zero);
    expect(e.move(const Offset(100, 0)), isFalse);
    expect(e.previous, 0);
    expect(e.done, isFalse);
  });
  test(
    'one undo skips repeated rejected starts and reverts the last valid gesture',
    () {
      e.start(Offset.zero);
      e.move(const Offset(11, 0));
      e.end();
      final first = e.previous;
      expect(first, greaterThan(0));
      e.start(e.cursor);
      e.move(const Offset(33, 0));
      e.end();
      expect(e.previous, greaterThan(first));
      for (var i = 0; i < 4; i++) {
        expect(e.start(const Offset(200, 200)), isFalse);
        e.end();
      }
      expect(e.misses, 4);
      e.undo();
      expect(e.previous, first);
      expect(e.misses, 0);
      e.undo();
      expect(e.previous, 0);
    },
  );
  test('backwards movement rejected without losing progress', () {
    e.start(Offset.zero);
    e.move(const Offset(22, 0));
    expect(e.move(const Offset(9, 0)), isFalse);
    expect(e.previous, 10);
  });
  test('off-road episodes reduce stars, undo restores a gesture, clear resets',
      () {
    e.start(Offset.zero);
    e.move(const Offset(11, 0));
    e.end();
    expect(e.stars, 3);
    for (int i = 0; i < 4; i++) {
      e.start(e.cursor);
      e.move(const Offset(10, 70));
      e.move(const Offset(11, 71));
      e.end();
    }
    expect(e.misses, 4);
    expect(e.stars, 1);
    e.undo();
    expect(e.stars, 2);
    expect(e.previous, 5);
    e.clear();
    expect(e.stars, 3);
    expect(e.previous, 0);
  });
  test('all 33 letters complete in sequence and undo reopens final stroke',
      () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    expect(p.letters.map((l) => l.glyph).join(),
        'ကခဂဃငစဆဇဈညဋဌဍဎဏတထဒဓနပဖဗဘမယရလဝသဟဠအ');
    for (final (i, l) in p.letters.indexed) {
      expect(l.id, i + 1);
      expect(p.locked(l), i >= 10);
      final trace = TracingEngine(l.paths);
      for (final points in trace.strokes) {
        expect(trace.start(points.first), isTrue);
        for (final point in points.skip(1)) {
          expect(const Rect.fromLTWH(0, 0, 400, 360).contains(point), isTrue);
          trace.move(point);
        }
      }
      expect(trace.done, isTrue, reason: l.glyph);
      expect(trace.stars, 3, reason: l.glyph);
      trace.undo();
      expect(trace.done, isFalse);
    }
  });
}
