/// Small shared pieces of the game-like results and pop-ups (owner, 19 Dec 2026): a burst of sparkles behind a badge, a
/// coin that pops, a bounce-in. One animation controller per screen, no repeating animation (a test can settle), cheap
/// painters (one reused paint, shared unit paths) and reduced motion: nothing moves, the final state is simply there.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../../host/game_host.dart';

/// True when the player (or the container) asked for less motion.
bool celebrateReduced(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    GameHostScope.of(context).reduceMotion(context);

/// A glow and a ring of sparkles that fly out once from the middle of [child], then fade. [size] is the box it paints
/// in (bigger than the child, so the sparkles have room). Not interactive.
class CelebrationBurst extends StatefulWidget {
  const CelebrationBurst({
    super.key,
    required this.child,
    this.size = 220,
    this.color = const Color(0xFFFFC740),
    this.delay = 0.0,
    this.seconds = 1.2,
  });
  final Widget child;
  final double size;
  final Color color;

  /// Seconds to wait before the burst goes off (the child is there from the start).
  final double delay;
  final double seconds;

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: ((widget.delay + widget.seconds) * 1000).round(),
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (celebrateReduced(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BurstPainter(
                  _c,
                  widget.color,
                  widget.delay / (widget.delay + widget.seconds),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    ),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.anim, this.color, this.from) : super(repaint: anim);
  final Animation<double> anim;
  final Color color;

  /// The part of the animation (0 to 1) before the burst starts.
  final double from;

  static final Path _spark = Path()
    ..moveTo(0, -1)
    ..quadraticBezierTo(0.14, -0.14, 1, 0)
    ..quadraticBezierTo(0.14, 0.14, 0, 1)
    ..quadraticBezierTo(-0.14, 0.14, -1, 0)
    ..quadraticBezierTo(-0.14, -0.14, 0, -1)
    ..close();
  static final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final t = ((anim.value - from) / (1 - from)).clamp(0.0, 1.0);
    final c = size.center(Offset.zero);
    final reach = size.shortestSide / 2;
    final out = Curves.easeOutCubic.transform(t);
    final settled = anim.isCompleted;
    // A soft glow that blooms and stays a little.
    final glow = settled ? 0.22 : sin(t * pi).clamp(0.0, 1.0) * 0.55 + 0.1 * t;
    _p.shader = RadialGradient(
      colors: [
        color.withValues(alpha: glow),
        color.withValues(alpha: 0),
      ],
    ).createShader(Rect.fromCircle(center: c, radius: reach * 0.9));
    canvas.drawCircle(c, reach * 0.9, _p);
    _p.shader = null;
    if (t <= 0 || settled) return;
    for (var i = 0; i < 14; i++) {
      final ring = i.isEven ? 1.0 : 0.66;
      final a = i * 2 * pi / 14 + 0.3 + t * 0.5 * ring;
      final r = (0.2 + 0.8 * out) * reach * 0.95 * ring;
      _p.color = (i % 3 == 0 ? Colors.white : color).withValues(
        alpha: (1 - t).clamp(0.0, 1.0),
      );
      canvas.save();
      canvas.translate(c.dx + cos(a) * r, c.dy + sin(a) * r);
      canvas.rotate(a + t * 2);
      canvas.scale(3 + 7 * (1 - t) * ring);
      canvas.drawPath(_spark, _p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.color != color || old.from != from;
}

/// A gold coin that pops: it rises, turns over once and settles. Drawn by hand (no image); [t] is 0 to 1.
class CoinPop extends StatelessWidget {
  const CoinPop({super.key, required this.t, this.size = 28});
  final Animation<double> t;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: t,
    builder: (context, _) {
      final v = t.value;
      final up = sin(v.clamp(0.0, 1.0) * pi) * size * 0.9;
      final spin = v >= 1 ? 1.0 : cos(v * 3 * pi).abs().clamp(0.2, 1.0);
      return Transform.translate(
        offset: Offset(0, -up),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(spin, 1, 1),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFF1A6), Color(0xFFFFC740)],
              ),
              border: Border.all(color: const Color(0xFFB8860B), width: 2),
            ),
            child: Icon(
              Icons.star_rounded,
              size: size * 0.6,
              color: const Color(0xFFB8860B),
            ),
          ),
        ),
      );
    },
  );
}

/// A bounce-in: the child grows from nothing with a little overshoot while [parent] runs through [begin] to [end]
/// (0 to 1 of the parent). With the parent already complete (reduced motion) it simply is there.
class BounceIn extends StatelessWidget {
  const BounceIn({
    super.key,
    required this.parent,
    required this.child,
    this.begin = 0,
    this.end = 1,
  });
  final Animation<double> parent;
  final double begin;
  final double end;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: parent,
      curve: Interval(begin, end, curve: Curves.elasticOut),
    );
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: parent,
        curve: Interval(begin, min(end, begin + (end - begin) * 0.3)),
      ),
      child: ScaleTransition(scale: curved, child: child),
    );
  }
}

/// The short lines that pull the player back after a run (kind, never scolding, no people or animals). One is picked by
/// the situation and varied with [seed], so the same round does not always end the same way.
abstract final class ResultsLines {
  static const newBest = [
    'New best! Can you beat it?',
    'That is your best yet. Go again?',
    'A new high. One more run?',
  ];
  static const warmStreak = [
    'Your streak is warm. Keep it going?',
    'That streak is glowing. One more run?',
    'You are in the groove. Again?',
  ];
  static const smooth = [
    'Smooth run. One more?',
    'Clean all the way. Again?',
    'That felt easy. Try for a bigger streak?',
  ];
  static const gentle = [
    'Good practice. Try another run?',
    'Nearly there. One more go?',
    'Every run warms you up. Again?',
  ];
  static const plain = [
    'One more run?',
    'Ready for another go?',
    'Keep rolling?',
  ];

  static String pick({
    required bool newBest,
    required int streak,
    required int stars,
    required int seed,
  }) {
    final list = newBest
        ? ResultsLines.newBest
        : streak >= 5
        ? warmStreak
        : stars >= 3
        ? smooth
        : stars <= 1
        ? gentle
        : plain;
    return list[seed.abs() % list.length];
  }
}
