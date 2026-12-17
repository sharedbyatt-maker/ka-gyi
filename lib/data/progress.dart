import 'learning.dart';
import 'dart:convert';
import 'dart:math';
import 'voice.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Letter {
  final int id, world;
  final String glyph, word, emoji;
  final String name;
  final List<String> paths;
  Letter(Map<String, dynamic> data)
      : id = data['id'],
        world = data['world'],
        glyph = data['letter'],
        name = data['name'],
        word = data['word'],
        emoji = data['emoji'],
        paths = List<String>.from(data['paths']);
}

class Progress extends ChangeNotifier {
  final SharedPreferences prefs;
  final List<Letter> letters;
  final Set<String> clips;
  late final Map<String, int> completed = _loadCompleted();

  T _read<T>(String key, T fallback) {
    final value = prefs.get(key);
    return value is T ? value : fallback;
  }

  Map<String, int> _loadCompleted() {
    final raw = prefs.get('completed');
    if (raw is! String) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final valid = <String, int>{};
        for (final letter in letters) {
          final key = letter.id.toString();
          final value = decoded[key];
          if (value is int && value >= 1 && value <= 3) valid[key] = value;
        }
        if (valid.length == decoded.length) return valid;
        _backup(raw);
        return valid;
      }
    } on FormatException {
      // Retain malformed JSON locally before the next successful write.
    }
    _backup(raw);
    return {};
  }

  void _backup(String raw) {
    if (!prefs.containsKey('completedRecovery')) {
      prefs.setString('completedRecovery', raw);
    }
  }

  final VoiceDirector voice;

  Progress(this.prefs, this.letters, this.clips, {VoiceOutput? output})
      : voice = VoiceDirector(clips, output: output);
  static Future<Progress> load() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/data/letters.json'))
            as List;
    return Progress(
        await SharedPreferences.getInstance(),
        [for (final item in data) Letter(item)],
        (await AssetManifest.loadFromAssetBundle(rootBundle))
            .listAssets()
            .toSet());
  }

  int get level => (_read('level', 0)).clamp(0, 3);
  void setLevel(int value) {
    prefs.setInt('level', value);
    notifyListeners();
  }

  bool get unlockedAll => _read('unlockedAll', false);
  bool get soundEnabled => _read('soundEnabled', true);
  int get quizScore => max(0, _read('quizScore', 0));
  String get locale => prefs.get('locale') == 'en' ? 'en' : 'my';
  String t(String my, String en) => locale == 'my' ? my : en;
  bool locked(Letter l) => l.world == 2 && !unlockedAll;
  int stars(Letter l) => completed['${l.id}'] ?? 0;
  bool get worldOneDone =>
      letters.where((l) => l.world == 1).every((l) => stars(l) > 0);

  bool hasVoice(Letter letter) => clips.contains('assets/audio/${letter.id}.mp3');

  Letter get next => letters.firstWhere((l) => !locked(l) && stars(l) == 0,
      orElse: () => letters.first);
  late final learning = Learning(prefs);

  List<Letter> get recommendations {
    final pool = letters.where((l) => !locked(l)).toList();
    int rank(Letter l) => learning.priority(l.id, stars(l));
    pool.sort((a,b) {
      final priority = rank(b).compareTo(rank(a));
      if (priority != 0) return priority;
      final age = learning.stats(a.id).lastWritten.compareTo(learning.stats(b.id).lastWritten);
      return age != 0 ? age : a.id.compareTo(b.id);
    });
    return pool;
  }

  Letter get recommended => recommendations.first;

  Letter quizTarget({Letter? previous, Random? random}) {
    final pool = letters.where((l) => !locked(l) && l != previous);
    final tickets = [for (final l in pool) ...List.filled(learning.quizWeight(l.id), l)];
    return tickets[(random ?? Random()).nextInt(tickets.length)];
  }

  void recordAnswer(Letter l, {required bool right, required bool first}) {
    if (locked(l)) return;
    learning.answer(l.id, right: right, first: first);
    if (right) {
      win();
    } else {
      notifyListeners();
    }
  }

  void complete(Letter l, int score) {
    if (locked(l) || score < 1 || score > 3) return;
    completed['${l.id}'] = max(score, stars(l));
    learning.write(l.id,score);
    prefs.setString('completed', jsonEncode(completed));
    notifyListeners();
  }

  void win() {
    prefs.setInt('quizScore', quizScore + 1);
    notifyListeners();
  }

  void unlock(bool value) {
    prefs.setBool('unlockedAll', value);
    notifyListeners();
  }

  void language(bool en) {
    prefs.setString('locale', en ? 'en' : 'my');
    notifyListeners();
  }

  void sound(bool value) {
    prefs.setBool('soundEnabled', value);
    if (!value) voice.stop();
    notifyListeners();
  }

  String? quizClip(Letter letter) {
    final file = 'audio/quiz_${letter.id}.mp3';
    if (clips.contains('assets/$file')) return file;
    return hasVoice(letter) ? 'audio/${letter.id}.mp3' : null;
  }

  Future<void> playQuiz(Letter letter) {
    final path = quizClip(letter);
    if (!soundEnabled || path == null || locked(letter)) return Future.value();
    return voice.play([path]);
  }

  Future<void> say(String key, {bool gentle = false}) {
    if (!soundEnabled) return Future.value();
    return voice.play(['audio/$key.mp3'], gentle: gentle);
  }

  Future<void> hint({required bool retry}) =>
      say(retry ? 'retry' : 'start', gentle: true);

  Future<void> play([Letter? l]) {
    if (!soundEnabled || (l != null && locked(l))) return Future.value();
    if (l != null) return say('${l.id}');
    if (!clips.contains('assets/audio/win.mp3')) {
      return voice.play(['audio/chime.wav']);
    }
    return say('win');
  }

  void praise() {
    say(voice.pick('quiz', ['win', 'great', 'correct']));
  }

  void celebrate(int score, {required bool first, required bool milestone}) {
    if (!soundEnabled) return;
    final bonus = first && completed.length == letters.length
        ? 'all'
        : milestone
            ? 'world'
            : first
                ? 'sticker'
                : voice.pick('practice', ['win', 'nice', 'better']);
    voice.play(['audio/star$score.mp3', 'audio/$bonus.mp3']);
  }

  @override
  void dispose() {
    voice.close();
    super.dispose();
  }
}
