import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/features/tracing/notebook.dart';
import 'package:ka_gyi/features/tracing/skill.dart';
import 'package:ka_gyi/features/tracing/tracing_engine.dart';
import 'package:ka_gyi/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('salvage valid stars and retain the original after the next write', () async {
    const raw = '{"1":3,"2":"bad","3":2,"4":0,"5":4,"99":1}';
    SharedPreferences.setMockInitialValues({'completed': raw});
    final p = await Progress.load();
    expect(p.completed, {'1': 3, '3': 2});
    p.complete(p.letters[1], 1);
    expect((await Progress.load()).completed, {'1': 3, '2': 1, '3': 2});
    expect(p.prefs.getString('completedRecovery'), raw);
  });

  test('bad settings recover independently and do not unlock world two', () async {
    SharedPreferences.setMockInitialValues({
      'level': '3', 'unlockedAll': 1, 'locale': false,
      'quizScore': -1, 'soundEnabled': 'yes',
    });
    final p = await Progress.load();
    expect(p.level, 0);
    expect(p.unlockedAll, isFalse);
    expect(p.locale, 'my');
    expect(p.quizScore, 0);
    expect(p.soundEnabled, isTrue);
    expect(p.hasVoice(p.letters.first), p.clips.contains('assets/audio/1.mp3'));
  });

  test('repeated stationary events never advance the guide', () {
    final e = TracingEngine(['M0 0 L100 0']);
    e.start(Offset.zero);
    e.move(const Offset(42, 0));
    final before = e.previous;
    for (var i = 0; i < 20; i++) {
      e.move(const Offset(42, 0));
    }
    expect(e.previous, before);
    expect(e.misses, 0);
  });

  test('advanced tracing rejects cutting through a sharp bend', () {
    final e = TracingEngine(['M0 0 L12 0 L12 12 L12 80'],
        skill: Skill.advanced, best: 3);
    expect(e.start(const Offset(-10, 0)), isTrue);
    expect(e.move(const Offset(3, 12)), isFalse);
    expect(e.previous, 0);
  });

  test('Master tolerates dense alternating pen noise and keeps direction', () {
    final model = [List.generate(101, (i) => Offset(i.toDouble(), 0))];
    final jitter = List.generate(101, (i) => Offset(i.toDouble(), i.isEven ? 1 : -1));
    expect(checkShape(model, [jitter]).score, greaterThan(90));
    expect(checkShape(model, [jitter.reversed.toList()]).passed, isFalse);
  });

  testWidgets('practice resumes across tabs and a locked world stays gated', (tester) async {
    SharedPreferences.setMockInitialValues({'locale':'en', 'soundEnabled':false});
    final p = (await tester.runAsync(Progress.load))!;
    for (final letter in p.letters.take(9)) {
      p.complete(letter, 2);
    }
    await tester.pumpWidget(KaGyiApp(p));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tap('Practice');
    final board = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is Notebook);
    Notebook page() => tester.widget<CustomPaint>(board).painter! as Notebook;
    final engine = page().engine;
    final bounds = tester.getRect(board);
    Offset screen(Offset v) => bounds.topLeft +
        Offset(v.dx * bounds.width / 400, v.dy * bounds.height / 360);
    for (final stroke in engine.strokes) {
      final finger = await tester.startGesture(screen(stroke.first));
      for (final point in stroke.skip(1)) {
        await finger.moveTo(screen(point));
      }
      await finger.up();
      await tester.pump();
      if (!engine.done) {
        await tap('Stickers');
        await tap('Practice');
        expect(page().engine, same(engine));
      }
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('World 1 complete!'), findsOneWidget);
    expect(find.text('Open with parent'), findsOneWidget);
    expect(p.unlockedAll, isFalse);
    await tester.ensureVisible(find.text('Again'));
    await tap('Again');
    expect(engine.done, isFalse);
    expect(p.completed.length, 10);
    await tap('Freehand');
    await tester.tapAt(tester.getCenter(board));
    await tester.pump();
    await tap('Home');
    await tap('Practice');
    expect(page().lines.length, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
