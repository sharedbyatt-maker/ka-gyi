import 'fake_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/main.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('settings and best stars persist and locked awards are blocked',
      () async {
    var p = await Progress.load();
    p.complete(p.letters.last, 3);
    expect(p.completed, isEmpty);
    p = await Progress.load(service:FakeAccess());
    p.sound(false);
    p.language(true);
    p.win();
    p.complete(p.letters.last, 3);
    p.complete(p.letters.last, 1);
    final copy = await Progress.load(service:FakeAccess());
    expect(copy.unlockedAll, isTrue);
    expect(copy.soundEnabled, isFalse);
    expect(copy.locale, 'en');
    expect(copy.quizScore, 1);
    expect(copy.stars(copy.letters.last), 3);
  });
  for (final size in [const Size(320, 640), const Size(1024, 768)]) {
    testWidgets('KaGyiApp navigation and demo at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final p = (await tester.runAsync(Progress.load))!;
      p.sound(false);
      await tester.pumpWidget(KaGyiApp(p));
      Future<void> tap(String text) async {
        await tester.tap(find.text(text).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      expect(find.text('Ka Gyi'), findsOneWidget);
      await tap('လေ့ကျင့်ရန်');
      await tap('ရေးပြပါ');
      await tester.pump(const Duration(seconds: 15));
      expect(p.completed, isEmpty);
      await tap('ကိုယ်တိုင်ရေး');
      await tap('ယှဉ်ကြည့်မယ်');
      await tap('ကစားမယ်');
      await tap('ဆုလာဘ်');
      await tap('ပင်မ');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
