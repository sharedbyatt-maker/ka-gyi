import 'package:flutter/material.dart';
import '../../data/progress.dart';
import '../../core/paper.dart';

class Album extends StatelessWidget {
  final Progress p;
  final ValueChanged<Letter> open;
  const Album(this.p, this.open, {super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          tiger(62, celebrate: true),
          Flexible(
              child: FittedBox(
                  child: Text(
                      ' ${p.t("ဆုလာဘ်", "Stickers")}  ${p.completed.length}/33',
                      style: title())))
        ]),
        Expanded(
            child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 136),
                itemCount: p.letters.length,
                itemBuilder: (_, i) {
                  final l = p.letters[i];
                  final earned = p.stars(l) > 0;
                  return GestureDetector(
                      onTap: () => open(l),
                      child: Container(
                          decoration: card(earned ? paper : cream),
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Opacity(
                                    opacity: earned ? 1 : .38,
                                    child: Text(l.emoji,
                                        style: const TextStyle(fontSize: 34))),
                                Text(l.glyph,
                                    style: title(24, earned ? teal : soft)),
                                FittedBox(child: Text(l.word)),
                                earned
                                    ? stars(p.stars(l))
                                    : const Icon(Icons.lock_rounded,
                                        color: soft, size: 18)
                              ])));
                }))
      ]);
}
