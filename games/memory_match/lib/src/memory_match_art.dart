import 'dart:math';

import 'package:flutter/material.dart';

/// Flat art for Memory match, drawn in code (no people or animals). Same look as Sort into bins.
abstract final class MatchPalette {
  static const night = Color(0xFF14213D);
  static const night2 = Color(0xFF22386B);
  static const cream = Color(0xFFFFF6DD);
  static const yellow = Color(0xFFFFD23F);
  static const good = Color(0xFF2ECC71);
  static const bad = Color(0xFFFF6B6B);
  static const orange = Color(0xFFD9480F);
}

/// A burst of confetti from the middle, [t] 0..1.
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.t, this.seed, {this.count = 26, this.spread = 1.0});
  final double t;
  final int seed;
  final int count;
  final double spread;

  static const _colors = [
    MatchPalette.yellow,
    MatchPalette.good,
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
  bool shouldRepaint(ConfettiPainter o) => o.t != t || o.seed != seed;
}

/// A flat five-point star.
class MatchStarPainter extends CustomPainter {
  MatchStarPainter(this.color);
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
  bool shouldRepaint(MatchStarPainter o) => o.color != color;
}

/// A flat flame for the combo chip.
class FlamePainter extends CustomPainter {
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
    c.drawPath(inner, Paint()..color = MatchPalette.yellow);
  }

  @override
  bool shouldRepaint(FlamePainter o) => false;
}

/// A flat heart.
class HeartPainter extends CustomPainter {
  HeartPainter(this.full);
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
        ..color = full ? MatchPalette.bad : Colors.white38
        ..style = full ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(HeartPainter o) => o.full != full;
}
