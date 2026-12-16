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
    fontFamilyFallback: const ['Noto Color Emoji', 'Apple Color Emoji'],
    fontSize: size,
    color: color,
    fontWeight: FontWeight.bold,
    height: 1.35);
Widget tiger(double size, {bool celebrate = false}) => _Tiger(
    celebrate: celebrate,
    child: Image.asset(
        'assets/images/mascot_tiger_${celebrate ? "celebrate" : "wave"}.png',
        width: size,
        height: size,
        excludeFromSemantics: true));
Widget stars(int count) => Row(mainAxisSize: MainAxisSize.min, children: [
      for (int i = 0; i < 3; i++)
        Icon(Icons.star_rounded,
            size: 22, color: i < count ? amber : lockedColor)
    ]);

class Bubble extends StatefulWidget {
  final Color color;
  final double size;
  final Widget child;
  final VoidCallback onTap;
  const Bubble(this.color, this.size, this.child, this.onTap, {super.key});
  @override
  State<Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<Bubble> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final Bubble(:size, :color, :child, :onTap) = widget;
    return AnimatedScale(
        scale: pressed ? 0.88 : 1,
        curve: pressed ? Curves.easeOut : Curves.elasticOut,
        duration: Duration(milliseconds: pressed ? 85 : 380),
        child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
              BoxShadow(
                  color: shadows[color] ?? border, offset: const Offset(0, 6))
            ]),
            child: Material(
                shape: const CircleBorder(),
                color: color,
                child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTap,
                    onHighlightChanged: (down) {
                      if (mounted) setState(() => pressed = down);
                    },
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
                                      borderRadius:
                                          BorderRadius.circular(20))))),
                      child
                    ])))));
  }
}

class _Tiger extends StatefulWidget {
  final Widget child;
  final bool celebrate;
  const _Tiger({required this.child, required this.celebrate});
  @override
  State<_Tiger> createState() => _TigerState();
}

class _TigerState extends State<_Tiger> with SingleTickerProviderStateMixin {
  late final bounce = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.celebrate ? 550 : 1450))
    ..repeat(reverse: true);
  @override
  void dispose() {
    bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: bounce,
      child: widget.child,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(bounce.value);
        return Transform.translate(
            offset: Offset(0, -t * (widget.celebrate ? 10 : 3)),
            child: Transform.rotate(
                angle: (t - .5) * (widget.celebrate ? 0.18 : .065),
                alignment: Alignment.bottomCenter,
                child: child));
      });
}
