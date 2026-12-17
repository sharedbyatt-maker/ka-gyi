import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';

abstract interface class VoiceOutput {
  Stream<void> get completed;
  Future<void> start(String path);
  Future<void> stop();
  Future<void> dispose();
}

class DeviceVoice implements VoiceOutput {
  AudioPlayer? _player;
  AudioPlayer get _audio => _player ??= AudioPlayer();

  @override
  Stream<void> get completed => _audio.onPlayerComplete;

  @override
  Future<void> start(String path) => _audio.play(AssetSource(path));

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    await _player?.dispose();
  }
}

/// Serialize platform commands. A newer request invalidates all older
/// commands and any remaining parts of a multi-clip reward.
class VoiceDirector {
  VoiceDirector(this.assets, {VoiceOutput? output})
      : _output = output ?? DeviceVoice();

  final Set<String> assets;
  final VoiceOutput _output;
  Future<void> _tail = Future.value();
  StreamSubscription<void>? _listener;
  int _generation = 0;
  bool _closed = false;
  bool _busy = false;
  bool _foreground = true;
  final _clock = Stopwatch()..start();
  int _lastHint = -10000;
  final _random = Random();
  final _recent = <String, String>{};

  String pick(String group, List<String> choices) {
    final pool = choices.where((c) => c != _recent[group]).toList();
    final value = pool.isEmpty ? choices.first : pool[_random.nextInt(pool.length)];
    _recent[group] = value;
    return value;
  }

  Future<void> _serial(Future<void> Function() action) {
    _tail = _tail.then((_) async {
      try {
        await action();
      } catch (_) {
        _busy = false;
        // An unavailable audio device must never block a lesson.
      }
    });
    return _tail;
  }

  Future<void> _silence() async {
    // cancel() detaches immediately. Platform cleanup can complete later.
    unawaited(_listener?.cancel());
    _listener = null;
    await _output.stop();
  }

  Future<void> stop() {
    if (_closed) return Future.value();
    _generation++;
    _busy = false;
    return _serial(_silence);
  }

  void foreground(bool value) {
    _foreground = value;
    if (!value) stop();
  }

  Future<void> play(List<String> files, {bool gentle = false}) {
    if (_closed || !_foreground) return Future.value();
    final paths = files.where((f) => assets.contains('assets/$f')).toList();
    if (paths.isEmpty) return Future.value();
    if (gentle) {
      final now = _clock.elapsedMilliseconds;
      if (_busy || now - _lastHint < 6000) return Future.value();
      _lastHint = now;
    }
    final ticket = ++_generation;
    _busy = true;
    return _serial(() async {
      if (ticket != _generation) return;
      await _silence();
      await _part(paths, 0, ticket);
    });
  }

  Future<void> _part(List<String> paths, int index, int ticket) async {
    if (ticket != _generation) return;
    _listener = _output.completed.listen((_) {
      if (ticket != _generation) return;
      unawaited(_listener?.cancel());
      _listener = null;
      if (index + 1 == paths.length) {
        _busy = false;
      } else {
        _serial(() => _part(paths, index + 1, ticket));
      }
    }, onError: (Object _) {
      if (ticket == _generation) _busy = false;
    });
    await _output.start(paths[index]);
  }

  Future<void> close() {
    if (_closed) return _tail;
    _closed = true;
    _generation++;
    return _serial(() async {
      try {
        await _silence();
      } finally {
        await _output.dispose();
      }
    });
  }
}
