import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../core/paper.dart';
import '../../data/progress.dart';
import 'notebook.dart';
import 'tracing_engine.dart';

class Lesson extends StatefulWidget {
  final Progress p;
  final Letter letter;
  final ValueChanged<Letter> open;
  const Lesson(this.p, this.letter, this.open, {super.key});
  @override
  State<Lesson> createState() => _LessonState();
}

class _LessonState extends State<Lesson> with TickerProviderStateMixin {
  Progress get p => widget.p;
  Letter get l => widget.letter;
  late final engine = TracingEngine(l.paths);
  final lines = <List<Offset>>[];
  int mode = 0;
  int? pointer;
  late final pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 800))
    ..repeat(reverse: true);
  late final demo = AnimationController(
      vsync: this,
      duration: Duration(
          milliseconds:
              engine.strokes.fold<int>(0, (s, v) => s + v.length) * 15))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(() {});
    });
  @override
  void dispose() {
    pulse.dispose();
    demo.dispose();
    super.dispose();
  }

  void stop() {
    pointer = null;
    engine.end();
    demo.reset();
  }

  void finish() {
    final score = engine.stars;
    p.complete(l, score);
    p.play();
    showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
            scrollable: true,
            backgroundColor: paper,
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              tiger(152, celebrate: true),
              Text(p.t('တော်လိုက်တာ!', 'Great job!'), style: title(25)),
              stars(score),
              const SizedBox(height: 12),
              Container(
                  decoration: card(cream),
                  padding: const EdgeInsets.all(12),
                  child: Text('${l.emoji}  ${l.word}', style: title(24))),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (l.id < p.letters.length) widget.open(p.letters[l.id]);
                  },
                  child: Text(l.id == 33
                      ? p.t('ပြီးပါပြီ', 'Done')
                      : p.t('နောက်တစ်ခု', 'Next')))
            ])));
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
            final view = AnimatedBuilder(
                animation: Listenable.merge([pulse, demo]),
                builder: (_, __) => CustomPaint(
                    painter: Notebook(engine, board, lines, pulse.value,
                        demo.isAnimating ? demo.value : null),
                    size: Size.infinite));
            if (mode == 2) return view;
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
                        lines.add([grid(e)]);
                      } else {
                        engine.start(grid(e));
                      }
                      setState(() {});
                    },
                    onPointerMove: (e) {
                      if (pointer != e.pointer) return;
                      if (drawing) {
                        lines.last.add(grid(e));
                      } else if (engine.move(grid(e)) && engine.done) {
                        pointer = null;
                        finish();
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final modes = [
      p.t('လိုက်ရေးမယ်', 'Guided'),
      p.t('ကိုယ်တိုင်ရေး', 'Freehand'),
      p.t('ယှဉ်ကြည့်မယ်', 'Compare')
    ];
    return LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(children: [
              Row(children: [
                IconButton(
                    tooltip: p.t('အရင်တစ်ခု', 'Previous'),
                    onPressed: l.id == 1
                        ? null
                        : () => widget.open(p.letters[l.id - 2]),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded)),
                Expanded(
                    child: Center(
                        child: Container(
                            decoration: card(),
                            child: TextButton(
                                onPressed: () => p.play(l),
                                child: FittedBox(
                                    child: Text('${l.emoji}  ${l.word}  🔊',
                                        style: title(22))))))),
                IconButton(
                    tooltip: p.t('နောက်တစ်ခု', 'Next'),
                    onPressed:
                        l.id == 33 ? null : () => widget.open(p.letters[l.id]),
                    icon: Icon(l.id == 10 && !p.unlockedAll
                        ? Icons.lock_rounded
                        : Icons.arrow_forward_ios_rounded))
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (int i = 0; i < 3; i++)
                  Expanded(
                      child: TextButton(
                          style: TextButton.styleFrom(
                              backgroundColor: i == mode ? amber : null,
                              foregroundColor: ink,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4)),
                          onPressed: () => setState(() {
                                stop();
                                mode = i;
                              }),
                          child: FittedBox(
                              child: Text(modes[i], style: title(16)))))
              ]),
              const SizedBox(height: 10),
              if (mode == 2)
                Row(children: [
                  Expanded(child: canvas(Board.blank)),
                  const SizedBox(width: 6),
                  Expanded(child: canvas(Board.reference))
                ])
              else
                ConstrainedBox(
                    constraints: BoxConstraints(
                        maxWidth: max(270, (box.maxHeight - 208) * 400 / 360)),
                    child: canvas(mode == 0 ? Board.guided : Board.blank)),
              const SizedBox(height: 12),
              if (mode != 2)
                Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      if (mode == 0)
                        FilledButton.icon(
                            onPressed: () => setState(() {
                                  final was = demo.isAnimating;
                                  stop();
                                  if (!was) demo.forward();
                                }),
                            icon: Icon(demo.isAnimating
                                ? Icons.stop
                                : Icons.play_arrow_rounded),
                            label: Text(p.t('ရေးပြပါ', 'Demo'))),
                      IconButton.filledTonal(
                          tooltip: p.t('ပြန်ဖျက်', 'Undo'),
                          onPressed: () => setState(() {
                                stop();
                                if (mode == 0) {
                                  engine.undo();
                                } else if (lines.isNotEmpty) {
                                  lines.removeLast();
                                }
                              }),
                          icon: const Icon(Icons.undo_rounded)),
                      IconButton.filledTonal(
                          tooltip: p.t('အားလုံးဖျက်', 'Clear'),
                          onPressed: () => setState(() {
                                stop();
                                if (mode == 0) {
                                  engine.clear();
                                } else {
                                  lines.clear();
                                }
                              }),
                          icon: const Icon(Icons.delete_outline_rounded))
                    ])
              else
                TextButton.icon(
                    onPressed: () => setState(() => mode = 1),
                    icon: const Icon(Icons.edit_rounded),
                    label: Text(modes[1]))
            ])));
  }
}
