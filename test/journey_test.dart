import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/main.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/features/tracing/notebook.dart';
import 'package:ka_gyi/features/tracing/tracing_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('trace, collect a sticker, answer quiz and open parent settings',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'locale': 'en', 'soundEnabled': false});
    final p = (await tester.runAsync(Progress.load))!;
    await tester.pumpWidget(KaGyiApp(p));
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tap(find.text('Practice'));
    final board = find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter is Notebook);
    final bounds = tester.getRect(board);
    Offset screen(Offset v) =>
        bounds.topLeft +
        Offset(v.dx * bounds.width / 400, v.dy * bounds.height / 360);
    for (final points in TracingEngine(p.letters.first.paths).strokes) {
      final finger = await tester.startGesture(screen(points.first));
      for (final point in points.skip(1)) {
        await finger.moveTo(screen(point));
      }
      await finger.up();
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Great job!'), findsOneWidget);
    expect(p.stars(p.letters.first), 3);
    await tap(find.text('Next'));
    await tap(find.text('Play'));
    final target = p.letters.take(10).singleWhere(
        (l) => find.text('${l.emoji}  ${l.word}').evaluate().isNotEmpty);
    final wrong = p.letters.take(10).firstWhere(
        (l) => l != target && find.text(l.glyph).evaluate().isNotEmpty);
    await tap(find.text(wrong.glyph));
    expect(p.quizScore, 0);
    await tap(find.text(target.glyph));
    expect(p.quizScore, 1);
    await tester.pump(const Duration(seconds: 2));
    await tap(find.byIcon(Icons.settings_rounded));
    final question =
        tester.widget<TextField>(find.byType(TextField)).decoration!.labelText!;
    final answer = RegExp(r'\d+')
        .allMatches(question)
        .map((m) => int.parse(m[0]!))
        .reduce((a, b) => a + b);
    await tester.enterText(find.byType(TextField), '0');
    await tap(find.text('Open'));
    expect(find.text('Try again'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '$answer');
    await tap(find.text('Open'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Unlock World 2'),findsNothing);
    expect(find.text('Ka Gyi Premium'),findsOneWidget);
    expect(p.unlockedAll, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
