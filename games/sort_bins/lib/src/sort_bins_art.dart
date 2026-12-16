import 'dart:math';

import 'package:flutter/material.dart';

/// Flat art for Sort into bins, all drawn in code (no image files, no people or animals).
/// Same flat, rounded look as the topic badges: a robot sorter, a conveyor belt, bins, confetti.
abstract final class SortPalette {
  static const night = Color(0xFF14213D);
  static const night2 = Color(0xFF22386B);
  static const belt = Color(0xFF2B2D42);
  static const crate = Color(0xFFFFC857);
  static const crateDark = Color(0xFFE0A62D);
  static const yellow = Color(0xFFFFD23F);
  static const robot = Color(0xFF5BC0EB);
  static const robotDark = Color(0xFF3A9BC8);
  static const good = Color(0xFF2ECC71);
  static const bad = Color(0xFFFF6B6B);

  /// One colour per bin.
  static const bins = [
    Color(0xFF3D8BFD),
    Color(0xFFF2994A),
    Color(0xFF2ECC71),
    Color(0xFFA66CFF),
  ];
}

enum RobotMood { calm, happy, sad }

/// The sorter robot: a toy robot head with an antenna.
class RobotPainter extends CustomPainter {
  RobotPainter(this.mood, this.wiggle);
  final RobotMood mood;

  /// 0..1, the antenna bounce.
  final double wiggle;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final fill = Paint()..isAntiAlias = true;
    // antenna
    final tip = Offset(w * 0.5 + sin(wiggle * pi * 4) * w * 0.05, h * 0.07);
    c.drawLine(
      Offset(w * 0.5, h * 0.25),
      tip,
      Paint()
        ..color = SortPalette.robotDark
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(tip, w * 0.07, fill..color = SortPalette.yellow);
    // ears
    fill.color = SortPalette.robotDark;
    c.drawRRect(
      RRect.fromLTRBR(
        w * 0.02,
        h * 0.45,
        w * 0.14,
        h * 0.72,
        Radius.circular(w * 0.05),
      ),
      fill,
    );
    c.drawRRect(
      RRect.fromLTRBR(
        w * 0.86,
        h * 0.45,
        w * 0.98,
        h * 0.72,
        Radius.circular(w * 0.05),
      ),
      fill,
    );
    // head
    final head = RRect.fromLTRBR(
      w * 0.1,
      h * 0.25,
      w * 0.9,
      h * 0.92,
      Radius.circular(w * 0.2),
    );
    c.drawRRect(head, fill..color = SortPalette.robotDark);
    c.drawRRect(
      head.shift(Offset(0, -h * 0.03)),
      fill..color = SortPalette.robot,
    );
    // face plate
    c.drawRRect(
      RRect.fromLTRBR(
        w * 0.2,
        h * 0.36,
        w * 0.8,
        h * 0.78,
        Radius.circular(w * 0.14),
      ),
      fill..color = SortPalette.night,
    );
    // eyes and mouth
    final eye = Paint()
      ..color = Colors.white
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final ey = h * 0.52;
    if (mood == RobotMood.happy) {
      for (final x in [0.36, 0.64]) {
        c.drawArc(
          Rect.fromCenter(
            center: Offset(w * x, ey + h * 0.02),
            width: w * 0.14,
            height: h * 0.12,
          ),
          pi,
          pi,
          false,
          eye,
        );
      }
      c.drawArc(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.62),
          width: w * 0.28,
          height: h * 0.16,
        ),
        0,
        pi,
        false,
        eye..color = SortPalette.yellow,
      );
    } else {
      final dy = mood == RobotMood.sad ? h * 0.02 : 0.0;
      for (final x in [0.36, 0.64]) {
        c.drawCircle(
          Offset(w * x, ey + dy),
          w * 0.065,
          fill..color = Colors.white,
        );
        c.drawCircle(
          Offset(w * x, ey + dy + h * 0.015),
          w * 0.03,
          fill..color = SortPalette.night,
        );
      }
      if (mood == RobotMood.sad) {
        c.drawArc(
          Rect.fromCenter(
            center: Offset(w * 0.5, h * 0.72),
            width: w * 0.2,
            height: h * 0.1,
          ),
          pi,
          pi,
          false,
          eye..color = SortPalette.bad,
        );
      } else {
        c.drawLine(
          Offset(w * 0.42, h * 0.67),
          Offset(w * 0.58, h * 0.67),
          eye..color = Colors.white,
        );
      }
    }
  }

  @override
  bool shouldRepaint(RobotPainter o) => o.mood != mood || o.wiggle != wiggle;
}

/// The conveyor belt; [offset] 0..1 slides the stripes along.
class BeltPainter extends CustomPainter {
  BeltPainter(this.offset);
  final double offset;

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromLTRBR(
      0,
      0,
      s.width,
      s.height,
      Radius.circular(s.height / 2),
    );
    c.drawRRect(r, Paint()..color = SortPalette.belt);
    c.save();
    c.clipRRect(r);
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = s.height * 0.18;
    const gap = 36.0;
    final shift = offset * gap * 2;
    for (var x = -s.height + shift % gap; x < s.width + s.height; x += gap) {
      c.drawLine(Offset(x, s.height), Offset(x + s.height * 0.6, 0), stripe);
    }
    c.restore();
    for (final x in [s.height / 2, s.width - s.height / 2]) {
      c.drawCircle(
        Offset(x, s.height / 2),
        s.height * 0.28,
        Paint()..color = SortPalette.night2,
      );
      c.drawCircle(
        Offset(x, s.height / 2),
        s.height * 0.1,
        Paint()..color = SortPalette.yellow,
      );
    }
  }

  @override
  bool shouldRepaint(BeltPainter o) => o.offset != offset;
}

/// A bin with a lid. [open] 0..1 lifts the lid.
class BinPainter extends CustomPainter {
  BinPainter(this.color, this.open);
  final Color color;
  final double open;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Paint()..isAntiAlias = true;
    final dark = Color.lerp(color, Colors.black, 0.28)!;
    // inside
    c.drawOval(
      Rect.fromLTRB(w * 0.1, h * 0.2, w * 0.9, h * 0.42),
      p..color = dark,
    );
    // body
    final body = Path()
      ..moveTo(w * 0.1, h * 0.32)
      ..lineTo(w * 0.9, h * 0.32)
      ..lineTo(w * 0.8, h * 0.96)
      ..quadraticBezierTo(w * 0.79, h, w * 0.74, h)
      ..lineTo(w * 0.26, h)
      ..quadraticBezierTo(w * 0.21, h, w * 0.2, h * 0.96)
      ..close();
    c.drawPath(body, p..color = color);
    // ribs
    final rib = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;
    for (final x in [0.36, 0.5, 0.64]) {
      c.drawLine(Offset(w * x, h * 0.5), Offset(w * x, h * 0.88), rib);
    }
    // rim
    c.drawRRect(
      RRect.fromLTRBR(
        w * 0.06,
        h * 0.28,
        w * 0.94,
        h * 0.37,
        Radius.circular(h * 0.045),
      ),
      p..color = dark,
    );
    // lid, hinged on the left
    c.save();
    c.translate(w * 0.06, h * 0.26);
    c.rotate(-open * 1.05);
    c.drawRRect(
      RRect.fromLTRBR(0, -h * 0.09, w * 0.88, 0, Radius.circular(h * 0.045)),
      p..color = Color.lerp(color, Colors.white, 0.25)!,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(BinPainter o) => o.open != open || o.color != color;
}

/// A burst of confetti from the middle, [t] 0..1.
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.t, this.seed, {this.count = 26, this.spread = 1.0});
  final double t;
  final int seed;
  final int count;
  final double spread;

  static const _colors = [
    SortPalette.yellow,
    SortPalette.good,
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
class FlatStarPainter extends CustomPainter {
  FlatStarPainter(this.color);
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
  bool shouldRepaint(FlatStarPainter o) => o.color != color;
}
