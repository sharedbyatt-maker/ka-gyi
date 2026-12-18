import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

// Calendar days in the device's timezone, independent of DST day lengths.
int calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

int _number(Object? value, [int limit = 1000000]) =>
    value is int && value >= 0 && value <= limit ? value : 0;

class LetterPractice {
  int writings = 0, lastWritten = 0, lastQuiz = 0, stage = 0;
  int questions = 0, correct = 0;
  final writing = <int>[];
  final answers = <int>[];

  bool get hardWriting => writing.isNotEmpty &&
      (writing.last <= 1 || writing.where((s) => s < 3).length >= 2);
  bool get hardQuiz => answers.isNotEmpty &&
      (answers.last == 0 || answers.where((s) => s == 0).length >= 2);
  bool get needsHelp => hardWriting || hardQuiz;
  bool get confident => stage >= 3 && !needsHelp &&
      answers.where((s) => s == 1).length >= 2;
  int get due => lastWritten + const [1, 1, 3, 7, 14][stage];
  bool dueOn(int today) => lastWritten > 0 && today >= due;
  double get assistance => hardWriting ? 3.0 : confident ? -1.0 : 0.0;

  void write(int stars, int day) {
    if (stars < 3) {
      stage = 0;
    } else if (lastWritten != day) {
      stage = min(4, stage + 1);
    }
    lastWritten = day;
    writings++;
    writing.add(stars);
    if (writing.length > 3) writing.removeAt(0);
  }

  void answer(bool right, int day) {
    questions++;
    if (right) correct++;
    lastQuiz = day;
    answers.add(right ? 1 : 0);
    if (answers.length > 5) answers.removeAt(0);
  }

  LetterPractice();

  LetterPractice.read(Map data) {
    writings = _number(data['w']);
    lastWritten = _number(data['day']);
    lastQuiz = _number(data['quizDay']);
    stage = _number(data['stage'], 4);
    questions = _number(data['q']);
    correct = _number(data['ok'], questions);
    final scores = data['scores'], recent = data['recent'];
    if (scores is List) {
      writing.addAll(scores.whereType<int>().where((v) => v >= 1 && v <= 3).take(3));
    }
    if (recent is List) {
      answers.addAll(recent.whereType<int>().where((v) => v == 0 || v == 1).take(5));
    }
  }

  Map<String, Object> toJson() => {
    'w': writings, 'day': lastWritten, 'quizDay': lastQuiz,
    'stage': stage, 'q': questions, 'ok': correct,
    'scores': writing, 'recent': answers,
  };
}

class PracticeDay {
  final written = <int>{};
  int rounds = 0, attempts = 0, correct = 0, writings = 0;
  bool get done => written.length >= 2 && rounds >= 3;
  PracticeDay();
  PracticeDay.read(Map data) {
    final ids = data['ids'];
    if (ids is List) {
      written.addAll(ids.whereType<int>().where((i) => i >= 1 && i <= 33));
    }
    writings = max(written.length, _number(data['writes']));
    rounds = _number(data['rounds']);
    attempts = _number(data['attempts']);
    correct = _number(data['ok'], attempts);
  }

  Map<String, Object> toJson() => {
    'ids': written.toList(), 'rounds': rounds, 'attempts': attempts,
    'ok': correct, 'writes': writings,
  };
}

class Learning {
  static const key = 'learning.v1';
  final String prefix;
  final SharedPreferences prefs;
  final DateTime Function() clock;
  final _letters = <int, LetterPractice>{};
  final _days = <int, PracticeDay>{};
  int get today => calendarDay(clock());
  PracticeDay day(int date) => _days[date] ?? PracticeDay();
  PracticeDay get daily => day(today);
  LetterPractice stats(int id) => _letters[id] ?? LetterPractice();

  Learning(this.prefs, {this.prefix="", DateTime Function()? now}) : clock = now ?? DateTime.now {
    final raw = prefs.get(prefix+key);
    if (raw is! String) return;
    try {
      final state = jsonDecode(raw);
      if (state is! Map) throw const FormatException();
      final letters = state['letters'], days = state['days'];
      if (letters is Map) {
        for (var id = 1; id <= 33; id++) {
          final record = letters['$id'];
          if (record is Map) _letters[id] = LetterPractice.read(record);
        }
      }
      if (days is Map) {
        for (final entry in days.entries) {
          final date = int.tryParse(entry.key.toString());
          if (date != null && date >= today - 29 && date <= today && entry.value is Map) {
            _days[date] = PracticeDay.read(entry.value);
          }
        }
      }
    } on FormatException {
      if (!prefs.containsKey('${prefix}learning.recovery')) {
        prefs.setString('${prefix}learning.recovery', raw);
      }
    }
  }

  void _save() {
    final now = today;
    _days.removeWhere((d, _) => d < now - 29 || d > now);
    prefs.setString(prefix+key, jsonEncode({
      'letters': {for (final e in _letters.entries) '${e.key}': e.value.toJson()},
      'days': {for (final e in _days.entries) '${e.key}': e.value.toJson()},
    }));
  }

  void write(int id, int stars) {
    final date = today;
    final record = _days.putIfAbsent(date, PracticeDay.new);
    record.written.add(id);
    record.writings++;
    _letters.putIfAbsent(id, LetterPractice.new).write(stars, date);
    _save();
  }

  // A retry can finish a round, but cannot change first-try accuracy.
  void answer(int id, {required bool right, required bool first}) {
    if (!first && !right) return;
    final date = today;
    final record = _days.putIfAbsent(date, PracticeDay.new);
    if (first) {
      record.attempts++;
      if (right) record.correct++;
      _letters.putIfAbsent(id, LetterPractice.new).answer(right, date);
    }
    if (right) record.rounds++;
    _save();
  }

  int priority(int id, int best) {
    final stat = stats(id);
    if (stat.lastWritten == today) return 0;
    if (stat.needsHelp) return 5;
    if (stat.dueOn(today)) return 4;
    if (best == 0) return 3;
    if (stat.writings == 0) return 2;
    return 1;
  }

  int quizWeight(int id) {
    final stat = stats(id);
    if (stat.hardQuiz) return 6;
    if (stat.hardWriting || stat.dueOn(today)) return 4;
    if (stat.lastQuiz != today) return 2;
    return 1;
  }
}
