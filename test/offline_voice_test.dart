import 'fake_access.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/data/voice.dart';
import 'package:ka_gyi/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Speaker implements VoiceOutput {
  final events = StreamController<void>.broadcast(sync: true);
  final calls = <String>[];
  Completer<void>? waiting;
  bool fail = false;

  @override
  Stream<void> get completed => events.stream;

  @override
  Future<void> start(String path) async {
    if (fail) throw StateError('unavailable');
    calls.add(path);
    await waiting?.future;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> dispose() => events.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Speaker speaker;
  late Progress p;

  Future<void> prepare() async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    speaker = Speaker();
    final base = await Progress.load();
    p = Progress(base.prefs, base.letters, base.clips, output: speaker);
  }

  test('all lessons, quizzes and feedback clips are offline', () async {
    await prepare();
    for (final l in p.letters) {
      expect(p.hasVoice(l), isTrue);
      expect(p.quizClip(l), 'audio/quiz_${l.id}.mp3');
    }
    for (final key in 'welcome start dots road follow free slow compare master arrow retry again gentle try listen choose win great correct sticker star1 star2 star3 world all album nice better practice'.split(' ')) {
      expect(p.clips, contains('assets/audio/$key.mp3'));
    }
    await p.voice.close();
  });

  test('rapid taps supersede delayed starts and cancel queued awards', () async {
    await prepare();
    speaker.waiting = Completer<void>();
    final first = p.say('welcome');
    await Future<void>.delayed(Duration.zero);
    p.celebrate(3, first: true, milestone: false);
    final last = p.play(p.letters.first);
    speaker.waiting!.complete();
    await Future.wait([first, last]);
    expect(speaker.calls, ['stop','audio/welcome.mp3','stop','audio/1.mp3']);
    await p.voice.close();
  });

  test('only a newly earned sticker follows the star announcement', () async {
    await prepare();
    p.celebrate(2, first: true, milestone: false);
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.last, 'audio/star2.mp3');
    speaker.events.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.last, 'audio/sticker.mp3');
    p.celebrate(1, first: false, milestone: false);
    await Future<void>.delayed(Duration.zero);
    speaker.events.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.where((s) => s.endsWith('sticker.mp3')), hasLength(1));
    await p.voice.close();
  });

  test('world and final rewards play after stars and mute drops pending clips', () async {
    await prepare();
    p.celebrate(3, first: true, milestone: true);
    await Future<void>.delayed(Duration.zero);
    speaker.events.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.last,'audio/world.mp3');
    p = Progress(p.prefs,p.letters,p.clips,output:speaker,service:FakeAccess());
    for (final l in p.letters) {
      p.complete(l, 1);
    }
    p.celebrate(1, first: true, milestone: false);
    await Future<void>.delayed(Duration.zero);
    speaker.events.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.last,'audio/all.mp3');
    p.celebrate(3, first: true, milestone: true);
    await Future<void>.delayed(Duration.zero);
    p.sound(false);
    speaker.events.add(null);
    await p.say('welcome');
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.last, 'stop');
    expect(speaker.calls.where((s) => s.endsWith('all.mp3')), hasLength(1));
    await p.voice.close();
  });

  test('gentle hints are throttled and never interrupt narration', () async {
    await prepare();
    await p.play(p.letters.first);
    await p.hint(retry: false);
    expect(speaker.calls.last,'audio/1.mp3');
    speaker.events.add(null);
    await p.hint(retry: true);
    speaker.events.add(null);
    await p.hint(retry: false);
    expect(speaker.calls.last,'audio/retry.mp3');
    await p.voice.close();
  });

  test('locked, muted, unavailable and background audio are safe', () async {
    await prepare();
    await p.play(p.letters.last);
    await p.playQuiz(p.letters.last);
    expect(speaker.calls,isEmpty);
    speaker.fail = true;
    await p.say('win');
    speaker.fail = false;
    p.voice.foreground(false);
    await p.say('win');
    await Future<void>.delayed(Duration.zero);
    expect(speaker.calls.every((s) => s == 'stop'), isTrue);
    p.voice.foreground(true);
    await p.say('win');
    expect(speaker.calls.last,'audio/win.mp3');
    await p.voice.close();
  });

  test('feedback avoids immediate repeats', () async {
    await prepare();
    String? last;
    for (var i = 0; i < 25; i++) {
      final next = p.voice.pick('retry', ['try','listen','choose']);
      expect(next, isNot(last));
      last = next;
    }
    await p.voice.close();
  });

  testWidgets('welcome, lesson, quiz and home share a single speaker', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    final base = (await tester.runAsync(Progress.load))!;
    speaker = Speaker();
    p = Progress(base.prefs, base.letters, base.clips, output: speaker);
    await tester.pumpWidget(KaGyiApp(p));
    await tester.pump();
    expect(speaker.calls.last,'audio/welcome.mp3');
    for (final label in ['Practice','Play','Home']) {
      await tester.tap(find.text(label).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.idle();
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
          {'Practice': 1, 'Play': 2, 'Home': 0}[label]);
      if (label == 'Practice') {
        expect(speaker.calls.last,'audio/1.mp3', reason: speaker.calls.toString());
      }
      if (label == 'Play') {
        expect(speaker.calls.last,startsWith('audio/quiz_'));
      }
    }
    expect(speaker.calls.last,'stop');
    await tester.pumpWidget(const SizedBox.shrink());
    await p.voice.close();
  });
}
