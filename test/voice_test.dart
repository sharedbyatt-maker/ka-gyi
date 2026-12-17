import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('prefer quiz questions and fall back to the recorded lesson', () async {
    SharedPreferences.setMockInitialValues({'soundEnabled': false});
    final p = await Progress.load();
    final letter = p.letters.first;
    p.clips.removeAll(['assets/audio/1.mp3', 'assets/audio/quiz_1.mp3']);
    expect(p.quizClip(letter), isNull);
    p.clips.add('assets/audio/1.mp3');
    expect(p.quizClip(letter), 'audio/1.mp3');
    p.clips.add('assets/audio/quiz_1.mp3');
    expect(p.quizClip(letter), 'audio/quiz_1.mp3');
    await p.playQuiz(letter);
    expect(p.soundEnabled, isFalse);
    expect(p.quizScore, 0);
  });

  test('missing recordings keep visual-only practice available', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    p.clips.clear();
    for (final l in p.letters) {
      expect(p.hasVoice(l), isFalse);
      await p.play(l);
      await p.playQuiz(l);
    }
    await p.hint(retry: false);
    await p.hint(retry: true);
    expect(p.completed, isEmpty);
  });
}
