import 'fake_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/features/quiz/quiz.dart';
import 'package:ka_gyi/features/tracing/lesson.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({'soundEnabled': false}));

  test(
      'corrupt completion data is recoverable without resetting other settings',
      () async {
    for (final bad in <Object>['{broken', '[]', '{"1":"three"}', 123]) {
      SharedPreferences.setMockInitialValues(
          {'completed': bad, 'quizScore': 7});
      final p = await Progress.load();
      expect(p.completed, isEmpty);
      expect(p.quizScore, 7);
      p.complete(p.letters.first, 2);
      expect((await Progress.load()).completed, {'1': 2});
    }
  });

  testWidgets('all 33 names and words fit the 360px lesson header',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    final p = (await tester.runAsync(()=>Progress.load(service:FakeAccess())))!;
    expect(p.letters.first.name, 'ကကြီး');
    expect(p.letters[10].name, 'ဋသန်လျင်းချိတ်');
    expect(p.letters.last.name, 'အ');
    expect(p.letters.map((l) => l.name).toSet(), hasLength(33));
    for (final l in p.letters) {
      expect(l.name, startsWith(l.glyph));
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: Lesson(p, l, (_) {}, key: ValueKey(l.id)))));
      final label = find.text('${l.glyph} · ${l.name}');
      final word = find.text('${l.emoji} ${l.word}');
      expect(label, findsOneWidget);
      expect(word, findsOneWidget);
      expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
      for (final f in [label, word]) {
        expect(tester.getTopLeft(f).dx, greaterThanOrEqualTo(0));
        expect(tester.getTopRight(f).dx, lessThanOrEqualTo(360));
      }
      expect(tester.takeException(), isNull, reason: l.name);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'leaving quiz during correct-answer feedback cancels the next round',
      (tester) async {
    final p = (await tester.runAsync(Progress.load))!;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Quiz(p))));
    final target = p.letters.singleWhere(
        (l) => find.text('${l.emoji}  ${l.word}').evaluate().isNotEmpty);
    await tester.tap(find.text(target.glyph));
    await tester.pump();
    expect(p.quizScore, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(p.quizScore, 1);
  });
}
