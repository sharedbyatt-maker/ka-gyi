import 'dart:math';
import 'garden.dart';
import 'package:flutter/material.dart';
import '../../core/paper.dart';
import '../../data/progress.dart';

class WorldMap extends StatelessWidget {
  final Progress p;
  final ValueChanged<Letter> open;
  const WorldMap(this.p, this.open, {super.key});
  @override
  Widget build(BuildContext context) => Sky(
          child: ListView(
              key: const PageStorageKey('map'),
              padding: const EdgeInsets.all(14),
              children: [
            Container(
                decoration: card(),
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  tiger(min(114, MediaQuery.sizeOf(context).width * .25)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Container(
                            decoration: card(cream),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            child: Text(
                                '${p.completed.length} / 33 ${p.t("ဗျည်း", "Consonants")}',
                                style: title(15))),
                        const SizedBox(height: 6),
                        Text(
                            p.completed.length == 33
                                ? p.t('အရမ်းတော်တယ်!', 'You did it!')
                                : p.t(
                                    'အတူတူ ရေးကြစို့!',
                                    'Let’s write together!',
                                  ),
                            style: title(19)),
                        const SizedBox(height: 9),
                        LinearProgressIndicator(
                            value: p.completed.length / 33,
                            minHeight: 11,
                            color: teal,
                            backgroundColor: border,
                            borderRadius: BorderRadius.circular(10))
                      ]))
                ])),
            const SizedBox(height: 12),
            FilledButton.icon(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: ink,
                    foregroundColor: paper),
                icon: const Icon(Icons.edit_rounded, color: amber),
                onPressed: () => open(p.next),
                label: Text(
                    '${p.stars(p.next) > 0 ? p.t("ပြန်လေ့ကျင့်မယ်", "Review") : p.t("ဆက်ရေးမယ်", "Continue")}  ·  ${p.next.name}',
                    style: title(19, paper))),
            const SizedBox(height: 6),
            for (final world in [1, 2]) ...[
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (world == 2 && !p.unlockedAll)
                          const Icon(Icons.lock_rounded, color: soft, size: 19),
                        Flexible(
                            child: FittedBox(
                                child: Text(
                                    ' ${p.t("ကမ္ဘာ", "World")} $world   •   ${world == 1 ? "က – ည" : "ဋ – အ"}',
                                    style: title(19, world == 1 ? teal : ink))))
                      ])),
              _trail(p.letters.where((l) => l.world == world).toList())
            ]
          ]));
  Widget _trail(List<Letter> letters) => CustomPaint(
      painter: _Trail(letters.length),
      child: Column(children: [
        for (final (i, l) in letters.indexed)
          SizedBox(
              height: 136,
              child: Stack(alignment: Alignment.center, children: [
                if (i.isOdd)
                  Align(
                      alignment: Alignment(i % 4 == 1 ? -.68 : .68, 0),
                      child: Opacity(
                          opacity: .56,
                          child: Text(l.emoji,
                              style: const TextStyle(
                                  fontFamily: 'Noto Color Emoji',
                                  fontFamilyFallback: ['Apple Color Emoji'],
                                  fontSize: 32)))),
                Align(
                    alignment: Alignment(_x(i), 0),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (l == p.next && p.stars(l) == 0)
                            _Start(p, () => open(l))
                          else
                            Bubble(
                                p.locked(l)
                                    ? lockedColor
                                    : i.isEven
                                        ? coral
                                        : teal,
                                76,
                                Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(l.glyph,
                                          style: title(
                                              p.locked(l) ? 26 : 36,
                                              p.locked(l)
                                                  ? soft
                                                  : Colors.white)),
                                      if (p.locked(l))
                                        const Icon(Icons.lock_rounded,
                                            color: soft, size: 18)
                                    ]),
                                () => open(l)),
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: paper.withAlpha(225),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: stars(p.stars(l)),
                          )
                        ]))
              ]))
      ]));
}

double _x(int i) => sin(i * pi / 2) * .58;

class _Trail extends CustomPainter {
  final int count;
  _Trail(this.count);
  @override
  void paint(Canvas canvas, Size size) {
    garden(canvas, size, count);
    double x(int i) => size.width / 2 + _x(i) * (size.width - 76) / 2;
    final path = Path()..moveTo(x(0), 56);
    for (int i = 1; i < count; i++) {
      final y = 56.0 + i * 136;
      path.cubicTo(x(i - 1), y - 68, x(i), y - 68, x(i), y);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 21
          ..color = const Color(0xFFECCEA4));
    for (final m in path.computeMetrics()) {
      for (double i = 0; i < m.length; i += 16) {
        canvas.drawCircle(
            m.getTangentForOffset(i)!.position, 3, Paint()..color = paper);
      }
    }
  }

  @override
  bool shouldRepaint(_Trail old) => old.count != count;
}

class _Start extends StatefulWidget {
  final Progress p;
  final VoidCallback tap;
  const _Start(this.p, this.tap);
  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 850))
    ..repeat(reverse: true);
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
      scale: Tween(begin: .95, end: 1.03).animate(pulse),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: card(amber),
            child: Text(widget.p.t('စတင်ပါ!', 'Start!'), style: title(14))),
        const SizedBox(height: 4),
        Bubble(
            amber, 76, Text(widget.p.next.glyph, style: title(38)), widget.tap)
      ]));
}
