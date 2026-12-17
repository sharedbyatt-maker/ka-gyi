import 'dart:convert';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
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

  Map<String, int> _loadCompleted() {
    try {
      return Map<String, int>.from(
        jsonDecode(prefs.getString('completed') ?? '{}'),
      );
    } on FormatException {
      return {};
    } on TypeError {
      // Valid JSON or a stored preference with the wrong type.
      return {};
    }
  }

  Progress(this.prefs, this.letters, this.clips);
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

  int get level => (prefs.getInt('level') ?? 0).clamp(0, 3);
  void setLevel(int value) {
    prefs.setInt('level', value);
    notifyListeners();
  }

  bool get unlockedAll => prefs.getBool('unlockedAll') ?? false;
  bool get soundEnabled => prefs.getBool('soundEnabled') ?? true;
  int get quizScore => prefs.getInt('quizScore') ?? 0;
  String get locale => prefs.getString('locale') ?? 'my';
  String t(String my, String en) => locale == 'my' ? my : en;
  bool locked(Letter l) => l.world == 2 && !unlockedAll;
  int stars(Letter l) => completed['${l.id}'] ?? 0;
  Letter get next => letters.firstWhere((l) => !locked(l) && stars(l) == 0,
      orElse: () => letters.first);
  void complete(Letter l, int score) {
    if (locked(l)) return;
    completed['${l.id}'] = max(score, stars(l));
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
    if (!value) _player?.stop();
    notifyListeners();
  }

  AudioPlayer? _player;
  Future<void> play([Letter? l]) async {
    if (!soundEnabled) return;
    final file = l == null && !clips.contains('assets/audio/win.mp3')
        ? 'audio/chime.wav'
        : 'audio/${l?.id ?? "win"}.mp3';
    try {
      if (clips.contains('assets/$file')) {
        await (_player ??= AudioPlayer()).play(AssetSource(file));
        return;
      }
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {
      // Devices without an audio service retain all visual feedback.
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }
}
