import 'package:flutter/material.dart';

const cream = Color(0xFFFFF6EA),
    paper = Color(0xFFFFFBF2),
    ink = Color(0xFF264653),
    soft = Color(0xFF6C757D),
    coral = Color(0xFFF45E50),
    teal = Color(0xFF2A9D8F),
    amber = Color(0xFFF7C85E),
    orange = Color(0xFFF4A261),
    road = Color(0xFFFFD1DC),
    border = Color(0xFFEADBC8),
    lockedColor = Color(0xFFE4D9C8);
final shadows = {
  coral: const Color(0xFFC83E32),
  teal: const Color(0xFF1C756A),
  amber: const Color(0xFFCF8B21),
  orange: const Color(0xFFCF8B21)
};
BoxDecoration card([Color color = paper]) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: border, width: 2));
TextStyle title([double size = 20, Color color = ink]) => TextStyle(
    fontSize: size, color: color, fontWeight: FontWeight.bold, height: 1.35);
Widget tiger(double size, {bool celebrate = false}) => Image.asset(
    'assets/images/mascot_tiger_${celebrate ? "celebrate" : "wave"}.png',
    width: size,
    height: size,
    excludeFromSemantics: true);
Widget stars(int count) => Row(mainAxisSize: MainAxisSize.min, children: [
      for (int i = 0; i < 3; i++)
        Icon(Icons.star_rounded,
            size: 22, color: i < count ? amber : lockedColor)
    ]);

class Bubble extends StatelessWidget {
  final Color color;
  final double size;
  final Widget child;
  final VoidCallback onTap;
  const Bubble(this.color, this.size, this.child, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
        BoxShadow(color: shadows[color] ?? border, offset: const Offset(0, 6))
      ]),
      child: Material(
          shape: const CircleBorder(),
          color: color,
          child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Stack(alignment: Alignment.center, children: [
                Positioned(
                    left: size * .22,
                    top: size * .13,
                    child: Transform.rotate(
                        angle: -.45,
                        child: Container(
                            width: size * .19,
                            height: size * .07,
                            decoration: BoxDecoration(
                                color: Colors.white54,
                                borderRadius: BorderRadius.circular(20))))),
                child
              ]))));
}
