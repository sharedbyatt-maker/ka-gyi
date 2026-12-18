import 'dart:async';
import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../core/celebration.dart';
import '../../core/paper.dart';
import '../../data/progress.dart';
import 'notebook.dart';
import 'skill.dart';
import 'tracing_engine.dart';

class Lesson extends StatefulWidget {
  final Progress p;
  final Letter letter;
  final ValueChanged<Letter> open;
  final bool active;
  final VoidCallback? onHome;
  const Lesson(this.p, this.letter, this.open,
      {super.key, this.active = true, this.onHome});
  @override
  State<Lesson> createState() => _LessonState();
}

class _LessonState extends State<Lesson> with TickerProviderStateMixin {
  Progress get p => widget.p;
  Letter get l => widget.letter;
  late Skill level = Skill.values[p.level];
  TracingEngine makeEngine() =>
      TracingEngine(l.paths, skill: level, best: p.stars(l), assistance: p.learning.stats(l.id).assistance);
  late TracingEngine engine = makeEngine();
  final inkCache = InkCache();
  final lines = <List<Offset>>[];
  final widths = <double>[];
  int mode = 0;
  int? pointer;
  bool hint = false;
  Timer? timer;
  ShapeResult? result;
  bool get master => mode == 0 && level == Skill.master;
  late final pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000))
    ..repeat(reverse: true);
  late final demo = AnimationController(
      vsync: this,
      duration: Duration(
          milliseconds:
              engine.strokes.fold<int>(0, (s, v) => s + v.length) * 18))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {});
        scheduleHint();
      }
    });
  @override
  void initState() {
    super.initState();
    if (widget.active && p.hasVoice(l)) p.play(l);
    scheduleHint();
  }

  @override
  void didUpdateWidget(Lesson oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      stop();
      if (widget.active) {
        if (engine.done) engine = makeEngine();
        p.play(l);
        scheduleHint();
      }
    }
  }

  void guide() {
    final key = switch (engine.correction) {
      Correction.start || Correction.returnToDot => 'retry',
      Correction.slowDown => 'slow',
      Correction.reverse => 'arrow',
      null => switch (level) {
        Skill.beginner => engine.previous == 0 ? 'start' : 'road',
        Skill.intermediate => 'dots',
        Skill.advanced => 'follow',
        Skill.master => 'master',
      },
    };
    p.say(key, gentle: true);
  }

  void scheduleHint() {
    timer?.cancel();
    hint = false;
    if (!widget.active || mode != 0 || master || demo.isAnimating || engine.done) {
      return;
    }
    timer = Timer(Duration(seconds: engine.assistance > 0 ? 3 : 5), () {
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true) {
        setState(() => hint = true);
        if (pointer == null) guide();
      } else {
        scheduleHint();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    pulse.dispose();
    demo.dispose();
    super.dispose();
  }

  void stop() {
    pointer = null;
    engine.end();
    demo.reset();
    timer?.cancel();
    hint = false;
  }

  void changeMode(int next) {
    setState(() {
      stop();
      mode = next;
      if (next == 0) {
        p.play(l);
      } else {
        p.say(next == 1 ? 'free' : 'compare');
      }
      scheduleHint();
    });
  }

  Future<void> chooseLevel() async {
    p.voice.stop();
    setState(stop);
    final selected = await showModalBottomSheet<Skill>(
        context: context,
        backgroundColor: cream,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(p.t('လေ့ကျင့်မှုအဆင့်', 'Practice level'),
                      style: title(22)),
                  for (final skill in Skill.values)
                    ListTile(
                        leading: CircleAvatar(
                            backgroundColor: skill == level ? teal : paper,
                            foregroundColor:
                                skill == level ? Colors.white : ink,
                            child: Text('${skill.index + 1}')),
                        title: Text(p.t(skill.my, skill.en), style: title(18)),
                        subtitle: Text([
                          p.t('လမ်းကျယ်အတိုင်း လိုက်ရေးပါ',
                              'Follow a wide path'),
                          p.t('အစက်လေးတွေ ဆက်ရေးပါ', 'Join the dots'),
                          p.t('အစမှတ်ကနေ ရေးပါ', 'Start from a single dot'),
                          p.t('ကိုယ်တိုင်ရေးပြီး စစ်ကြည့်ပါ',
                              'Write from memory and check')
                        ][skill.index]),
                        trailing: skill == level
                            ? const Icon(Icons.check_circle, color: teal)
                            : null,
                        onTap: () => Navigator.pop(ctx, skill))
                ]))));
    if (!mounted) return;
    if (selected != null && selected != level) {
      setState(() {
        stop();
        level = selected;
        p.setLevel(level.index);
        engine = makeEngine();
        p.say(switch (level) {
          Skill.master => 'master',
          Skill.advanced => 'start',
          Skill.intermediate => 'dots',
          Skill.beginner => 'road',
        });
        result = null;
      });
    }
    scheduleHint();
  }

  void finish(int score) {
    timer?.cancel();
    hint = false;
    final milestone = _award(score);
    final next = l.id < p.letters.length ? p.letters[l.id] : null;
    final atGate = next != null && p.locked(next);
    _showResult(score, milestone, next, atGate);
  }

  bool _award(int score) {
    final wasIncomplete = l.world == 1 && !p.worldOneDone;
    final first = p.stars(l) == 0;
    p.complete(l, score);
    final milestone = wasIncomplete && p.worldOneDone;
    p.celebrate(score, first: first, milestone: milestone);
    return milestone;
  }

  void _showResult(int score, bool milestone, Letter? next, bool atGate) {
    showDialog<void>(
        context: context,
        builder: (ctx) => Celebration(
            child: AlertDialog(
                scrollable: true,
                backgroundColor: paper,
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  tiger(152, celebrate: true),
                  Text(p.t('တော်လိုက်တာ!', 'Great job!'), style: title(25)),
                  stars(score),
                if (milestone)
                  Text(p.t('ကမ္ဘာ ၁ ပြီးပြီ!', 'World 1 complete!'),
                      style: title(20, ink)),
                  if (master && result != null)
                    Text(
                        '${result!.score}%  ${p.t("ပုံစံတူညီမှု", "Shape match")}',
                        style: title(17, teal)),
                  const SizedBox(height: 12),
                  Container(
                      decoration: card(cream),
                      padding: const EdgeInsets.all(12),
                      child: Text('${l.emoji}  ${l.word}', style: title(24))),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: Icon(atGate ? Icons.lock_rounded : Icons.arrow_forward_rounded),
                    onPressed: () {
                      Navigator.pop(ctx);
                      if (next != null) {
                        widget.open(next);
                      } else {
                        widget.onHome?.call();
                      }
                    },
                    label: Text(next == null
                        ? p.t('ပြီးပါပြီ', 'Done')
                        : atGate
                            ? p.t('မိဘနဲ့ ဖွင့်မယ်', 'Open with parent')
                            : p.t('နောက်တစ်ခု', 'Next'))),
                  Wrap(alignment: WrapAlignment.center, children: [
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        reset(true);
                      },
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(p.t('ထပ်ရေးမယ်', 'Again'))),
                    if (widget.onHome != null)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          widget.onHome!();
                        },
                        icon: const Icon(Icons.home_rounded),
                        label: Text(p.t('ပင်မ', 'Home'))),
                  ])
                ]))));
  }

  void check() {
    if (pointer != null) return;
    final match = checkShape(engine.strokes, lines);
    setState(() => result = match);
    if (!match.passed) {
      p.say(p.voice.pick('retry', ['again', 'gentle', 'practice']), gentle: true);
    }
    if (match.passed) {
      finish(match.score >= 90
          ? 3
          : match.score >= 78
              ? 2
              : 1);
    }
  }

  void reset(bool all) {
    p.voice.stop();
    setState(() {
      stop();
      result = null;
      if (mode == 0 && !master) {
        if (all) {
          engine.clear();
          engine = makeEngine();
        } else {
          engine.undo();
        }
      } else if (all) {
        lines.clear();
        widths.clear();
      } else if (lines.isNotEmpty) {
        lines.removeLast();
        widths.removeLast();
      }
      scheduleHint();
    });
  }

  Widget canvas(Board board) => AspectRatio(
      aspectRatio: 400 / 360,
      child: Container(
          decoration: card(),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(builder: (_, box) {
            Offset grid(PointerEvent e) => Offset(
                e.localPosition.dx * 400 / box.maxWidth,
                e.localPosition.dy * 360 / box.maxHeight);
            final drawing = board == Board.blank;
            Widget paint() => CustomPaint(
                painter: Notebook(engine, board, lines, pulse.value,
                    demo.isAnimating ? demo.value : null,
                    hint: hint, retry: result?.retryStroke, widths: widths, cache: inkCache),
                size: Size.infinite);
            if (mode == 2) return paint();
            final view = RepaintBoundary(
                child: (drawing || engine.done) && !demo.isAnimating
                    ? paint()
                    : AnimatedBuilder(
                        animation: Listenable.merge([pulse, demo]),
                        builder: (_, __) => paint()));
            return RawGestureDetector(
                gestures: {
                  EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                          EagerGestureRecognizer>(
                      EagerGestureRecognizer.new, (_) {})
                },
                child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (pointer != null || demo.isAnimating) return;
                      pointer = e.pointer;
                      if (drawing) {
                        result = null;
                        lines.add([grid(e)]);
                        widths.add(e.kind == PointerDeviceKind.stylus
                            ? 7 + 6 * e.pressure.clamp(0, 1)
                            : 13);
                      } else {
                        if (!engine.start(grid(e))) guide();
                        scheduleHint();
                      }
                      setState(() {});
                    },
                    onPointerMove: (e) {
                      if (pointer != e.pointer) return;
                      if (drawing) {
                        final point = grid(e);
                        if ((point - lines.last.last).distance < .8) return;
                        lines.last.add(point);
                        if (e.kind == PointerDeviceKind.stylus) {
                          widths.last = widths.last * .8 +
                              .2 * (7 + 6 * e.pressure.clamp(0, 1));
                        }
                      } else {
                        final before = (engine.stroke, engine.previous);
                        final accepted = engine.move(grid(e));
                        if (accepted && engine.done) {
                          pointer = null;
                          finish(engine.stars);
                        } else if (!accepted && engine.correction != null) {
                          guide();
                        } else if (before != (engine.stroke, engine.previous)) {
                          scheduleHint();
                        }
                      }
                      setState(() {});
                    },
                    onPointerUp: end,
                    onPointerCancel: end,
                    child: Stack(fit: StackFit.expand, children: [
                      view,
                      if (!drawing)
                        Positioned(
                            bottom: 0,
                            right: 0,
                            child: IgnorePointer(
                                child: tiger(min(54, box.maxWidth * .13))))
                    ])));
          })));
  void end(PointerEvent e) {
    if (e.pointer == pointer) {
      pointer = null;
      engine.end();
      setState(() {});
    }
  }

  String get prompt {
    if (demo.isAnimating) return p.t('လက်ကလေးကို ကြည့်ပါ', 'Watch the hand');
    if (master) {
      if (result?.retryStroke != null) {
        return lines.length != engine.strokes.length
            ? p.t('စုစုပေါင်း ${engine.strokes.length} ကြောင်း ရေးပါ',
                'Draw ${engine.strokes.length} strokes in all')
            : p.t('မျဉ်း ${result!.retryStroke! + 1} ကို ပြန်ရေးပါ',
                'Try stroke ${result!.retryStroke! + 1} again');
      }
      return p.t('ရေးပြီးရင် စစ်ကြည့်ပါ', 'Write, then check');
    }
    if (hint) return p.t('လက်ကလေးနောက် လိုက်ရေးပါ', 'Follow the hand');
    return switch (engine.correction) {
      Correction.start => p.t('စက်ဝိုင်းလေးမှာ ပြန်စပါ', 'Restart at the dot'),
      Correction.reverse => p.t('မြှားအတိုင်း ရေးပါ', 'Follow the arrow'),
      Correction.returnToDot =>
        p.t('အစက်လေးဆီ ပြန်သွားပါ', 'Return to the dot'),
      Correction.slowDown => p.t('ဖြည်းဖြည်း ရေးပါ', 'Go slowly'),
      null => engine.done
          ? p.t('ပြီးပါပြီ', 'Done')
          : p.t('မျဉ်း ${engine.stroke + 1} / ${engine.strokes.length}',
              'Stroke ${engine.stroke + 1} / ${engine.strokes.length}')
    };
  }

  Widget get header => Row(children: [
        IconButton(
            tooltip: p.t('အရင်တစ်ခု', 'Previous'),
            onPressed:
                l.id == 1 ? null : () => widget.open(p.letters[l.id - 2]),
            icon: const Icon(Icons.arrow_back_ios_new_rounded)),
        Expanded(
            child: Center(
                child: Container(
                    decoration: card(),
                    child: TextButton(
                        onPressed: p.hasVoice(l) && p.soundEnabled ? () => p.play(l) : null,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('${l.glyph} · ${l.name}',
                                      style: title(21)),
                                  Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('${l.emoji} ${l.word}',
                                            style: title(17)),
                                        const SizedBox(width: 8),
                                        Icon(
                                            p.soundEnabled && p.hasVoice(l)
                                                ? Icons.volume_up_rounded
                                                : Icons.volume_off_rounded,
                                            color: teal,
                                            size: 21)
                                      ])
                                ])))))),
        IconButton(
            tooltip: p.t('နောက်တစ်ခု', 'Next'),
            onPressed: l.id == 33 ? null : () => widget.open(p.letters[l.id]),
            icon: Icon(l.id == 10 && !p.unlockedAll
                ? Icons.lock_rounded
                : Icons.arrow_forward_ios_rounded))
      ]);

  Widget get modes => Container(
      decoration: card(),
      child: Row(children: [
        for (final (i, label) in [
          p.t('လိုက်ရေးမယ်', 'Guided'),
          p.t('ကိုယ်တိုင်ရေး', 'Freehand'),
          p.t('ယှဉ်ကြည့်မယ်', 'Compare')
        ].indexed)
          Expanded(
              child: TextButton(
                  style: TextButton.styleFrom(
                      backgroundColor: i == mode ? amber : null,
                      foregroundColor: ink,
                      padding: const EdgeInsets.symmetric(horizontal: 4)),
                  onPressed: () => changeMode(i),
                  child: FittedBox(child: Text(label, style: title(16)))))
      ]));
  Widget get guidance => Row(children: [
        Flexible(
            child: TextButton.icon(
                onPressed: chooseLevel,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: FittedBox(
                    child: Text(p.t(level.my, level.en),
                        style: title(16, teal))))),
        Expanded(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(prompt,
                    style: title(
                        15,
                        engine.correction == null
                            ? ink
                            : const Color(0xFF9D4828)))))
      ]);
  Widget get actions => mode == 2
      ? TextButton.icon(
          onPressed: () => changeMode(1),
          icon: const Icon(Icons.edit_rounded),
          label: Text(p.t('ကိုယ်တိုင်ရေး', 'Freehand')))
      : Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 5,
          children: [
              if (mode == 0)
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => setState(() {
                          p.voice.stop();
                          final was = demo.isAnimating;
                          stop();
                          if (!was) {
                            p.say('follow');
                            demo.forward();
                          } else {
                            scheduleHint();
                          }
                        }),
                    icon: Icon(demo.isAnimating
                        ? Icons.stop
                        : Icons.play_arrow_rounded),
                    label: Text(p.t('ရေးပြပါ', 'Demo'))),
              if (master)
                IconButton.filled(
                    tooltip: p.t('စစ်မယ်', 'Check'),
                    onPressed: lines.isEmpty ||
                            demo.isAnimating ||
                            result?.passed == true
                        ? null
                        : check,
                    icon: const Icon(Icons.check_rounded)),
              IconButton.filledTonal(
                  tooltip: p.t('ပြန်ဖျက်', 'Undo'),
                  onPressed: () => reset(false),
                  icon: const Icon(Icons.undo_rounded)),
              IconButton.filledTonal(
                  tooltip: p.t('အားလုံးဖျက်', 'Clear'),
                  onPressed: () => reset(true),
                  icon: const Icon(Icons.delete_outline_rounded))
            ]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final wide = box.maxWidth >= 730 && mode != 2;
        final board = mode == 2
            ? Row(children: [
                Expanded(child: canvas(Board.blank)),
                const SizedBox(width: 6),
                Expanded(child: canvas(Board.reference))
              ])
            : ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: max(
                        260, (box.maxHeight - (wide ? 28 : 244)) * 400 / 360)),
                child:
                    canvas(mode == 0 && !master ? Board.guided : Board.blank));
        final controls = [
          header,
          const SizedBox(height: 6),
          modes,
          if (mode == 0) guidance
        ];
        return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: wide
                ? Row(children: [
                    SizedBox(
                        width: 276,
                        child: Column(children: [
                          tiger(98),
                          ...controls,
                          const SizedBox(height: 12),
                          actions
                        ])),
                    const SizedBox(width: 20),
                    Expanded(child: Center(child: board))
                  ])
                : Column(children: [
                    ...controls,
                    board,
                    const SizedBox(height: 10),
                    actions
                  ]));
      });
}
