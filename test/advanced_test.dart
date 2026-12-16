import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/main.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/features/tracing/notebook.dart';
import 'package:ka_gyi/features/tracing/skill.dart';
import 'package:ka_gyi/features/tracing/tracing_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(
      {'locale': 'en', 'soundEnabled': false}));
  test(
      'all 33 shapes allow translation and scaling but reject reversed, missing and reordered strokes',
      () async {
    final p = await Progress.load();
    for (final l in p.letters) {
      final model = TracingEngine(l.paths).strokes;
      final shifted = [
        for (final line in model)
          [for (final v in line) v * .8 + const Offset(9, 20)]
      ];
      expect(checkShape(model, shifted).score, greaterThan(98),
          reason: l.glyph);
      expect(
          checkShape(
                  model, [for (final line in shifted) line.reversed.toList()])
              .passed,
          isFalse,
          reason: l.glyph);
      expect(checkShape(model, shifted.skip(1).toList()).passed, isFalse);
      if (shifted.length > 1) {
        expect(checkShape(model, shifted.reversed.toList()).passed, isFalse,
            reason: l.glyph);
      }
    }
  });
  test(
      'different levels and prior mastery adjust assistance without permitting leaps',
      () {
    const path = ['M0 0 L200 0'];
    final first = TracingEngine(path);
    final skilled = TracingEngine(path, skill: Skill.advanced, best: 3);
    expect(first.tolerance, greaterThan(skilled.tolerance));
    expect(skilled.tolerance,
        lessThan(TracingEngine(path, skill: Skill.advanced).tolerance));
    final before = skilled.tolerance;
    expect(skilled.start(const Offset(0, 19)), isFalse);
    expect(skilled.correction, Correction.start);
    expect(skilled.tolerance, greaterThan(before));
    skilled.start(Offset.zero);
    skilled.move(const Offset(22, 0));
    skilled.move(const Offset(10, 0));
    expect(skilled.correction, Correction.reverse);
    skilled.move(const Offset(150, 0));
    expect(skilled.correction, Correction.slowDown);
    skilled.move(const Offset(25, 20));
    expect(skilled.correction, Correction.returnToDot);
    expect(skilled.previous, 10);
    skilled.move(const Offset(29, 0));
    expect(skilled.correction, isNull);
  });
  testWidgets('idle hint, level persistence and Master stylus check',
      (tester) async {
    final p = (await tester.runAsync(Progress.load))!;
    await tester.pumpWidget(KaGyiApp(p));
    Future<void> tap(Finder item) async {
      await tester.tap(item);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 350));
    }

    await tap(find.text('Practice'));
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Follow the hand'), findsOneWidget);
    final board = find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter is Notebook);
    for (final pair in [
      ('Beginner', 'Intermediate'),
      ('Intermediate', 'Advanced'),
      ('Advanced', 'Master')
    ]) {
      await tap(find.text(pair.$1));
      await tap(find.text(pair.$2));
      expect(find.text(pair.$2), findsOneWidget);
    }
    expect(p.level, 3);
    final bounds = tester.getRect(board);
    Offset screen(Offset v) =>
        bounds.topLeft +
        Offset(v.dx * bounds.width / 400, v.dy * bounds.height / 360);
    await tester.tapAt(bounds.center);
    await tester.pump();
    await tap(find.byTooltip('Check'));
    expect(p.completed, isEmpty);
    await tap(find.byTooltip('Clear'));
    for (final path in TracingEngine(p.letters.first.paths).strokes) {
      final pen = await tester.startGesture(screen(path.first),
          kind: PointerDeviceKind.stylus);
      for (int i = 1; i < path.length; i += 4) {
        await pen.moveTo(screen(path[i]));
      }
      await pen.moveTo(screen(path.last));
      await pen.up();
    }
    await tester.pump();
    await tap(find.byTooltip('Check'));
    expect(p.stars(p.letters.first), 3);
    expect(find.text('Great job!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
