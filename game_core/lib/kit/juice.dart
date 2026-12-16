/// Shared "game feel" parts for the mini games: a flat navy stage, chips, combo, hearts, a time bar,
/// stars, confetti and a result card. All drawn in code (no image files, no people or animals).
library;

import 'dart:math';

import 'package:flutter/material.dart';

abstract final class JuiceColors {
  static const night = Color(0xFF14213D);
  static const night2 = Color(0xFF22386B);
  static const cream = Color(0xFFFFF6DD);
  static const yellow = Color(0xFFFFD23F);
  static const gold = Color(0xFFFFC857);
  static const goldDark = Color(0xFFE0A62D);
  static const good = Color(0xFF2ECC71);
  static const bad = Color(0xFFFF6B6B);
  static const orange = Color(0xFFD9480F);
  static const sky = Color(0xFF5BC0EB);
}

/// The dark gradient behind a game.
class JuiceStage extends StatelessWidget {
  const JuiceStage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [JuiceColors.night, JuiceColors.night2],
      ),
    ),
    child: child,
  );
}

/// A burst of confetti from the middle, [t] 0..1.
class JuiceConfetti extends CustomPainter {
  JuiceConfetti(this.t, this.seed, {this.count = 26, this.spread = 1.0});
  final double t;
  final int seed;
  final int count;
  final double spread;

  static const _colors = [
    JuiceColors.yellow,
    JuiceColors.good,
    Color(0xFF3D8BFD),
    Color(0xFFFF6B9D),
    Color(0xFFA66CFF),
    Color(0xFFF2994A),
  ];

  @override
  void paint(Canvas c, Size s) {
    if (t <= 0 || t >= 1) return;
    final r = Random(seed);
    final origin = Offset(s.width / 2, s.height * 0.4);
    for (var i = 0; i < count; i++) {
      final a = -pi / 2 + (r.nextDouble() - 0.5) * pi * 1.5;
      final v = (60 + r.nextDouble() * 120) * spread;
      final rot = r.nextDouble() * pi * 2 + t * 6;
      final pos = Offset(
        origin.dx + cos(a) * v * t * 1.6,
        origin.dy + sin(a) * v * t * 1.6 + 220 * t * t * spread,
      );
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(
          alpha: (1 - t).clamp(0, 1),
        );
      c.save();
      c.translate(pos.dx, pos.dy);
      c.rotate(rot);
      c.drawRRect(
        RRect.fromLTRBR(-4, -2.5, 4, 2.5, const Radius.circular(1.5)),
        paint,
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(JuiceConfetti o) => o.t != t || o.seed != seed;
}

class JuiceStar extends CustomPainter {
  JuiceStar([this.color = JuiceColors.yellow]);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final path = Path();
    final cx = s.width / 2, cy = s.height / 2, r = s.width / 2;
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final pt = Offset(cx + cos(a) * rad, cy + sin(a) * rad);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(JuiceStar o) => o.color != color;
}

class JuiceFlame extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final outer = Path()
      ..moveTo(w * 0.5, 0)
      ..cubicTo(w * 0.62, h * 0.25, w * 0.95, h * 0.4, w * 0.9, h * 0.68)
      ..cubicTo(w * 0.86, h * 0.95, w * 0.62, h, w * 0.5, h)
      ..cubicTo(w * 0.35, h, w * 0.1, h * 0.92, w * 0.1, h * 0.65)
      ..cubicTo(w * 0.1, h * 0.45, w * 0.3, h * 0.35, w * 0.5, 0)
      ..close();
    c.drawPath(outer, Paint()..color = const Color(0xFFFF8A1F));
    final inner = Path()
      ..moveTo(w * 0.5, h * 0.45)
      ..cubicTo(w * 0.6, h * 0.6, w * 0.75, h * 0.68, w * 0.68, h * 0.84)
      ..cubicTo(w * 0.62, h * 0.97, w * 0.38, h * 0.97, w * 0.32, h * 0.84)
      ..cubicTo(w * 0.27, h * 0.7, w * 0.42, h * 0.62, w * 0.5, h * 0.45)
      ..close();
    c.drawPath(inner, Paint()..color = JuiceColors.yellow);
  }

  @override
  bool shouldRepaint(JuiceFlame o) => false;
}

class JuiceHeart extends CustomPainter {
  JuiceHeart(this.full);
  final bool full;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(w * 0.5, h * 0.92)
      ..cubicTo(w * 0.05, h * 0.6, w * 0.0, h * 0.2, w * 0.27, h * 0.12)
      ..cubicTo(w * 0.42, h * 0.08, w * 0.5, h * 0.22, w * 0.5, h * 0.3)
      ..cubicTo(w * 0.5, h * 0.22, w * 0.58, h * 0.08, w * 0.73, h * 0.12)
      ..cubicTo(w * 1.0, h * 0.2, w * 0.95, h * 0.6, w * 0.5, h * 0.92)
      ..close();
    c.drawPath(
      p,
      Paint()
        ..color = full ? JuiceColors.bad : Colors.white38
        ..style = full ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(JuiceHeart o) => o.full != full;
}

/// A small rounded label on the dark stage.
class JuiceChip extends StatelessWidget {
  const JuiceChip({
    super.key,
    required this.child,
    this.color = const Color(0x33FFFFFF),
  });
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}

TextStyle? juiceChipStyle(BuildContext context) =>
    Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700);

/// "Combo x3" with a flame; draws nothing under 2.
class JuiceCombo extends StatelessWidget {
  const JuiceCombo(this.combo, {super.key, this.calm = false});
  final int combo;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    if (combo < 2) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      key: ValueKey('combo$combo'),
      tween: Tween(begin: calm ? 1 : 1.5, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: JuiceChip(
        color: JuiceColors.orange,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CustomPaint(painter: JuiceFlame()),
            ),
            const SizedBox(width: 4),
            Text('Combo x$combo', style: juiceChipStyle(context)),
          ],
        ),
      ),
    );
  }
}

/// Tries left as hearts ([allowed] in all); nothing when [allowed] is 0.
class JuiceHearts extends StatelessWidget {
  const JuiceHearts({super.key, required this.allowed, required this.left});
  final int allowed;
  final int left;

  @override
  Widget build(BuildContext context) {
    if (allowed <= 0) return const SizedBox.shrink();
    return Semantics(
      label: '$left of $allowed tries left',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < allowed; i++)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CustomPaint(painter: JuiceHeart(i < left)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A time bar that shrinks; [label] is the "0:08 / 1:20" text (keyed by the caller).
class JuiceTimeBar extends StatelessWidget {
  const JuiceTimeBar({
    super.key,
    required this.seconds,
    required this.limit,
    required this.label,
  });
  final int seconds;
  final int limit;
  final Widget label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: (1 - seconds / limit).clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 900),
          builder: (_, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: Colors.white24,
              color: v > 0.25 ? JuiceColors.good : JuiceColors.bad,
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      label,
    ],
  );
}

/// Stars that pop in one after another.
class JuiceStarRow extends StatelessWidget {
  const JuiceStarRow(this.stars, {super.key, this.calm = false});
  final int stars;
  final bool calm;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (var i = 0; i < min(stars, 5); i++)
        TweenAnimationBuilder<double>(
          tween: Tween(begin: calm ? 1 : 0, end: 1),
          duration: Duration(milliseconds: 350 + i * 150),
          curve: Curves.elasticOut,
          builder: (_, v, _) => Transform.scale(
            scale: v,
            child: SizedBox(
              width: 34,
              height: 34,
              child: CustomPaint(painter: JuiceStar()),
            ),
          ),
        ),
      const SizedBox(width: 8),
      Text(
        '+$stars ${stars == 1 ? 'star' : 'stars'}',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: JuiceColors.night, fontWeight: FontWeight.w800),
      ),
    ],
  );
}

/// The white card after a round: title, best combo, explanation, stars, then [button]; confetti over it.
class JuiceResultCard extends StatelessWidget {
  const JuiceResultCard({
    super.key,
    required this.contentKey,
    required this.title,
    required this.explanation,
    required this.stars,
    required this.bestCombo,
    required this.party,
    required this.button,
    this.extra,
    this.calm = false,
    this.ok = true,
  });
  final bool ok;
  final Key contentKey;
  final String title;
  final String explanation;
  final int stars;
  final int bestCombo;
  final Animation<double> party;
  final Widget button;
  final String? extra;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            key: contentKey,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      ok ? Icons.check_circle : Icons.info,
                      color: ok ? JuiceColors.good : JuiceColors.orange,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: JuiceColors.night,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                if (extra != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    extra!,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: JuiceColors.night,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (bestCombo >= 2) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Best combo: x$bestCombo',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: JuiceColors.orange,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                if (explanation.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    explanation,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: JuiceColors.night,
                    ),
                  ),
                ],
                if (stars > 0) ...[
                  const SizedBox(height: 8),
                  JuiceStarRow(stars, calm: calm),
                ],
                const SizedBox(height: 10),
                button,
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: party,
              builder: (_, _) => CustomPaint(
                painter: JuiceConfetti(party.value, 77, count: 40),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A round of the end-of-game summary on a card with confetti over it.
class JuiceSummaryFrame extends StatelessWidget {
  const JuiceSummaryFrame({
    super.key,
    required this.party,
    required this.child,
  });
  final Animation<double> party;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Center(
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: child,
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: party,
            builder: (_, _) =>
                CustomPaint(painter: JuiceConfetti(party.value, 5, count: 50)),
          ),
        ),
      ),
    ],
  );
}
