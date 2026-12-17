import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/paper.dart';
import '../../data/progress.dart';

class Quiz extends StatefulWidget {
  final Progress p;
  const Quiz(this.p, {super.key});
  @override
  State<Quiz> createState() => _QuizState();
}

class _QuizState extends State<Quiz> {
  Progress get p => widget.p;
  late Letter target;
  late List<Letter> choices;
  bool? result;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    round(initial: true);
  }

  void round({bool initial = false}) {
    target = p.quizTarget(previous: initial ? null : target);
    final pool = p.letters.where((l) => !p.locked(l) && l != target).toList()..shuffle();
    choices = [target, ...pool.take(3)]..shuffle();
    result = null;
    if (initial || ModalRoute.of(context)?.isCurrent == true) {
      p.playQuiz(target);
    }
  }

  void choose(Letter l) {
    if (result == true) return;
    final first = result == null;
    setState(() => result = l == target);
    p.recordAnswer(target, right: result!, first: first);
    if (l == target) {
      p.praise();
      timer = Timer(Duration(milliseconds: p.soundEnabled ? 1800 : 1050), () {
        if (!mounted) return;
        setState(() => round());
      });
    } else {
      p.say(p.voice.pick('wrong', ['choose', 'listen', 'try']), gentle: true);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final side = min(122.0, MediaQuery.sizeOf(context).width * .31);
    return SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Text('${p.t("ဘယ်အက္ခရာလဲ", "Which letter?")}   ⭐ ${p.quizScore}',
              style: title()),
          Text('${p.t("ဒီနေ့", "Today")}  ${min(3,p.learning.daily.rounds)}/3  ${p.learning.daily.rounds >= 3 ? "✓" : ""}',style: title(15,teal)),
          Container(
              decoration: card(),
              padding: const EdgeInsets.all(12),
              child: TextButton.icon(
                  onPressed: result != true && p.quizClip(target) != null && p.soundEnabled ? () => p.playQuiz(target) : null,
                  icon: Icon(p.quizClip(target) != null && p.soundEnabled ? Icons.volume_up_rounded : Icons.image_rounded),
                  label: Text('${target.emoji}  ${target.word}',
                      style: title(30)))),
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                  result == null
                      ? p.t('ရွေးကြည့်ပါ', 'Tap a bubble')
                      : result!
                          ? p.t('တော်လိုက်တာ!', 'Great job!')
                          : p.t('ထပ်ကြိုးစားကြည့်ပါ', 'Try once more'),
                  style: title(19, result == false ? coral : teal))),
          for (int r = 0; r < 2; r++)
            Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (int i = r * 2; i < r * 2 + 2; i++)
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Bubble(
                            [teal, amber, coral, orange][i],
                            side,
                            Text(choices[i].glyph,
                                style:
                                    title(44, ink)),
                            () => choose(choices[i])))
                ]))
        ]));
  }
}
