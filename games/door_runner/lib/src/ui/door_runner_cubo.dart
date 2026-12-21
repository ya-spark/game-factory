import 'dart:math';

import 'package:flutter/material.dart';

import 'door_runner_style.dart';

/// Cubo, the runner: a chunky rounded number cube with a face, a "+" on its top, stubby arms and orange sneakers
/// (an object, no person or animal). Drawn in code in a 96 x 96 box (feet near y 88) so it stays sharp at any size
/// and takes each player's colour in a race. Every pose is worked out from the numbers passed in; nothing is kept
/// between frames.
///
/// Poses: run (legs and arms cycle with [phase]), hop (a quick squash and spring when it changes lane), rush (stretched
/// tall and leaning in, speed lines), happy (a one-second front flip, then a big grin, after a right door), finale
/// (three seconds of stunts when the round is complete), dazed (squashed flat, then pops back with spiral eyes and
/// circling stars for a moment after a wrong door, then runs on) and still (paused, or locked in a race).
class CuboPainter extends CustomPainter {
  CuboPainter({
    required this.phase,
    required this.speed,
    this.body = DrColors.mint,
    this.tint = DrColors.cyan,
    this.marker,
    this.dazed = false,
    this.dazeTime = 0,
    this.happyTime,
    this.rush = 0,
    this.hopTime,
    this.hopDir = 0,
    this.finaleTime,
  });

  /// Seconds into the end-of-round stunts (null: the round is still on).
  final double? finaleTime;

  /// Seconds of running (it grows faster with a streak); the stride follows it.
  final double phase;

  /// 1 running, 0 standing still (paused, locked in, a still screenshot).
  final double speed;

  /// The cube's colour (mint alone; a race gives each player their own).
  final Color body;

  /// The glow behind it.
  final Color tint;

  /// Race: 1 draws a circle badge over the runner, 2 a square one (colour is never the only cue).
  final int? marker;

  /// Dazed after a wrong door, [dazeTime] seconds ago (0 and reduced motion hold it still).
  final bool dazed;
  final double dazeTime;

  /// Seconds since a right door opened (null: none this question). The flip plays in the first [stuntTime].
  final double? happyTime;

  /// 0 to 1: how far a rush or zap up the lane has got.
  final double rush;

  /// Seconds since it started hopping to another lane (null: not hopping), and which way (-1 left, 1 right).
  final double? hopTime;
  final int hopDir;

  /// The right-door stunt (owner, 21 Dec 2026: "1 sec stunt for a right answer"), the end-of-round stunts ("3 sec
  /// stunt for completing round"), a lane jump, and how long it stays dizzy after a wrong door.
  static const double stuntTime = 1.0;
  static const double finaleLength = 3.0;
  static const double hopLength = 0.24;
  static const double dazeShow = 1.2;
  static const double squashTime = 0.22;

  static const _ink = Color(0xFF14123A);
  static const _shoe = Color(0xFFFF8A3D);
  static const _shoeDark = Color(0xFFC4561A);

  static Color _shade(Color c, double dl) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + dl).clamp(0.0, 1.0)).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96);
    _glow(canvas);

    final p = phase * 14;
    // The dizzy look lasts [dazeShow] after a wrong door; then it runs on (owner: the runner is continuous). Reduced
    // motion holds [dazeTime] at 0, so a still dazed face shows.
    final dizzy = dazed && dazeTime < dazeShow;
    final hap = dizzy ? null : happyTime;
    final fin = dizzy ? null : finaleTime;
    final happy = hap != null || fin != null;
    final moving = speed > 0 && !dizzy;
    final s = moving ? sin(p) : 0.0;

    // Body placement: lift (up is negative), squash/stretch about the feet, lean, spin (flips) and twirl (a turn on
    // the spot, drawn as a horizontal squeeze through edge-on).
    var lift = moving ? -sin(p).abs() * 3 : 0.0;
    var sy = 1.0, lean = moving ? 0.05 : 0.0, spin = 0.0, twirl = 1.0;
    final ht = hopTime;
    if (ht != null && ht < hopLength) {
      // A lane change is a jump: up in an arc, stretched, leaning the way it goes.
      final t = ht / hopLength;
      lift -= sin(t * pi) * 20;
      sy *= 1 + 0.16 * sin(t * pi);
      lean += hopDir * 0.22 * sin(t * pi);
    }
    if (rush > 0 && rush < 1) {
      sy *= 1.16;
      lean += 0.12;
    }
    void stunt(
      double u,
      double height,
      double turns, {
      bool spinOnSpot = false,
    }) {
      // Crouch, jump (a flip or a twirl in the air), land with a squash.
      const take = 0.14, land = 0.84;
      if (u < take) {
        sy *= 1 - 0.2 * sin(u / take * pi / 2);
      } else if (u < land) {
        final a = (u - take) / (land - take);
        lift -= sin(a * pi) * height;
        sy *= 1 + 0.1 * sin(a * pi);
        final turn = 2 * pi * turns * Curves.easeInOut.transform(a);
        if (spinOnSpot) {
          final c = cos(turn);
          twirl = c.sign * max(0.3, c.abs());
        } else {
          spin = -turn;
        }
      } else {
        sy *= 1 - 0.2 * sin((u - land) / (1 - land) * pi);
      }
      lean = 0;
    }

    if (fin != null && fin < finaleLength) {
      // End of the round: three stunts, one a second (a twirl, a back flip, a big double flip).
      final k = fin.floor().clamp(0, 2);
      final u = fin - k;
      switch (k) {
        case 0:
          stunt(u, 18, 1, spinOnSpot: true);
        case 1:
          stunt(u, 24, -1);
        default:
          stunt(u, 34, 2);
      }
    } else if (hap != null && hap < stuntTime) {
      // A right door: a one-second front flip.
      stunt(hap / stuntTime, 26, 1);
    }
    if (dizzy) {
      final t = dazeTime;
      if (t < squashTime) {
        final k = sin(t / squashTime * pi);
        sy *= 1 - 0.42 * k;
        lean = 0;
      } else if (t < squashTime + 0.35) {
        final u = (t - squashTime) / 0.35;
        sy *= 1 + 0.12 * sin(u * pi * 2) * (1 - u);
      }
      lean += sin(t * 6) * 0.06;
    }
    final sx = 1 / sqrt(sy);

    // Shadow on the floor: smaller the higher it is.
    final shadowK = (1 + lift / 40).clamp(0.45, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(48, 90),
        width: 50 * sx * twirl.abs().clamp(0.5, 1.0) * shadowK,
        height: 8 * shadowK,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );

    if (rush > 0 && rush < 1) _speedLines(canvas);

    canvas.save();
    canvas.translate(48, 86 + lift);
    canvas.rotate(lean);
    if (spin != 0) {
      canvas.translate(0, -36);
      canvas.rotate(spin);
      canvas.translate(0, 36);
    }
    canvas.scale(sx * twirl, sy);
    canvas.translate(-48, -86);
    _legs(canvas, moving ? s : 0);
    _arms(canvas, moving ? s : 0, raised: happy);
    _cube(canvas);
    _facePlate(canvas);
    _face(canvas, happy: happy, dizzy: dizzy);
    canvas.restore();

    if (dizzy) _daze(canvas);
    _marker(canvas);
  }

  void _glow(Canvas canvas) {
    const c = Offset(48, 52);
    canvas.drawCircle(
      c,
      44,
      Paint()
        ..shader = RadialGradient(
          colors: [tint.withValues(alpha: 0.45), tint.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: 44)),
    );
  }

  void _speedLines(Canvas canvas) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final (x, len) in [(30.0, 12.0), (48.0, 18.0), (66.0, 12.0)]) {
      canvas.drawLine(Offset(x, 92), Offset(x, 92 + len * 0.6), line);
    }
  }

  void _legs(Canvas canvas, double s) {
    final leg = Paint()
      ..color = _ink
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final shoe = Paint()..color = _shoe;
    final sole = Paint()..color = Colors.white;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _shoeDark;
    for (final (hip, k) in [(38.0, 1.0), (58.0, -1.0)]) {
      // One foot forward and up while the other pushes back.
      final swing = s * k;
      final foot = Offset(hip + swing * 5, 82 - max(0.0, swing) * 6);
      canvas.drawLine(Offset(hip, 70), foot, leg);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: foot + const Offset(1, 2),
          width: 15,
          height: 8,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(r, shoe);
      canvas.drawRect(
        Rect.fromLTWH(r.left + 1.5, r.bottom - 2.2, r.width - 3, 1.8),
        sole,
      );
      canvas.drawRRect(r, line);
    }
  }

  void _arms(Canvas canvas, double s, {required bool raised}) {
    final arm = Paint()
      ..color = _ink
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    final hand = Paint()..color = Colors.white;
    final handLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = _ink;
    for (final (x, k) in [(22.0, -1.0), (74.0, 1.0)]) {
      final from = Offset(x, 50);
      final to = raised
          ? Offset(x + k * 8, 30)
          : Offset(x + k * 6, 60 - s * k * 6);
      canvas.drawLine(from, to, arm);
      canvas.drawCircle(to, 4, hand);
      canvas.drawCircle(to, 4, handLine);
    }
  }

  void _cube(Canvas canvas) {
    final light = _shade(body, 0.16);
    final dark = _shade(body, -0.14);
    final edge = _shade(body, -0.34);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = edge;
    // Top and side faces behind the front, a quarter turn so it reads as a cube.
    final top = Path()
      ..moveTo(23, 26)
      ..lineTo(31, 17)
      ..lineTo(77, 17)
      ..lineTo(69, 26)
      ..close();
    final side = Path()
      ..moveTo(69, 26)
      ..lineTo(77, 17)
      ..lineTo(77, 63)
      ..lineTo(69, 72)
      ..close();
    canvas.drawPath(top, Paint()..color = light);
    canvas.drawPath(side, Paint()..color = dark);
    canvas.drawPath(top, outline);
    canvas.drawPath(side, outline);
    // The "+" on the top face, slanted with it.
    final plus = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(44, 21.5), const Offset(56, 21.5), plus);
    canvas.drawLine(const Offset(51.6, 18.8), const Offset(48.4, 24.2), plus);

    final front = RRect.fromRectAndRadius(
      const Rect.fromLTRB(21, 25, 70, 73),
      const Radius.circular(9),
    );
    canvas.drawRRect(
      front,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, body],
        ).createShader(front.outerRect),
    );
    // Shine in the top-left corner.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 29, 14, 5),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.drawRRect(front, outline);
  }

  /// Race: player 1 has a round face plate, player 2 a square one (shape as well as colour tells them apart).
  void _facePlate(Canvas canvas) {
    if (marker == null) return;
    final fill = Paint()..color = _shade(body, 0.26);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = _shade(body, -0.3);
    if (marker == 1) {
      const c = Offset(45.5, 50);
      canvas.drawCircle(c, 21, fill);
      canvas.drawCircle(c, 21, line);
    } else {
      final r = RRect.fromRectAndRadius(
        const Rect.fromLTRB(26, 31, 65, 69),
        const Radius.circular(4),
      );
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, line);
    }
  }

  void _face(Canvas canvas, {required bool happy, required bool dizzy}) {
    final ink = Paint()..color = _ink;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = _ink;
    final white = Paint()..color = Colors.white;
    const eyes = [Offset(37, 43), Offset(55, 43)];
    if (dizzy) {
      // Spiral eyes and a wobbly mouth.
      for (final e in eyes) {
        canvas.drawCircle(e, 7, white);
        final sp = Path()..moveTo(e.dx, e.dy);
        for (var i = 1; i <= 24; i++) {
          final a = i * 0.55 + dazeTime * 8;
          final r = i * 0.26;
          sp.lineTo(e.dx + cos(a) * r, e.dy + sin(a) * r);
        }
        canvas.drawPath(sp, stroke..strokeWidth = 1.6);
      }
      stroke.strokeWidth = 2.6;
      final m = Path()..moveTo(38, 60);
      for (var i = 1; i <= 4; i++) {
        m.quadraticBezierTo(38 + i * 4 - 2, i.isOdd ? 57 : 63, 38 + i * 4, 60);
      }
      canvas.drawPath(m, stroke);
    } else if (happy) {
      // Happy closed eyes and a big open grin.
      for (final e in eyes) {
        canvas.drawPath(
          Path()
            ..moveTo(e.dx - 5, e.dy + 2)
            ..quadraticBezierTo(e.dx, e.dy - 6, e.dx + 5, e.dy + 2),
          stroke,
        );
      }
      final mouth = Path()
        ..moveTo(36, 54)
        ..lineTo(56, 54)
        ..quadraticBezierTo(56, 66, 46, 66)
        ..quadraticBezierTo(36, 66, 36, 54)
        ..close();
      canvas.drawPath(mouth, ink);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(46, 62.5), width: 10, height: 5),
        Paint()..color = DrColors.pink,
      );
    } else {
      for (final e in eyes) {
        canvas.drawOval(
          Rect.fromCenter(center: e, width: 13, height: 15),
          white,
        );
        canvas.drawCircle(e + const Offset(1, -1), 4, ink);
        canvas.drawCircle(e + const Offset(2.4, -2.6), 1.4, white);
      }
      canvas.drawPath(
        Path()
          ..moveTo(39, 56)
          ..quadraticBezierTo(46, 63, 53, 56),
        stroke,
      );
    }
    // Cheeks.
    final cheek = Paint()
      ..color = const Color(0xFFFF7B9C).withValues(alpha: 0.85);
    canvas.drawCircle(const Offset(28, 54), 3.6, cheek);
    canvas.drawCircle(const Offset(64, 54), 3.6, cheek);
  }

  static final Path _star = () {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 1.0 : 0.45;
      final a = -pi / 2 + i * pi / 5;
      final pt = Offset(cos(a) * r, sin(a) * r);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }();

  void _daze(Canvas canvas) {
    final fill = Paint()..color = DrColors.gold;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.35
      ..color = const Color(0xFFB8860B);
    for (var k = 0; k < 3; k++) {
      final a = dazeTime * 9 + k * 2 * pi / 3;
      final back = sin(a) < 0;
      canvas.save();
      canvas.translate(48 + cos(a) * 26, 14 + sin(a) * 5);
      canvas.scale(back ? 5.0 : 7.5);
      canvas.drawPath(_star, fill);
      canvas.drawPath(_star, line);
      canvas.restore();
    }
  }

  void _marker(Canvas canvas) {
    if (marker == null) return;
    final badge = Paint()..color = tint;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = Colors.white;
    const at = Offset(48, 6);
    if (marker == 1) {
      canvas.drawCircle(at, 7, badge);
      canvas.drawCircle(at, 7, ring);
    } else {
      final r = Rect.fromCenter(center: at, width: 13, height: 13);
      canvas.drawRect(r, badge);
      canvas.drawRect(r, ring);
    }
  }

  @override
  bool shouldRepaint(CuboPainter old) =>
      old.phase != phase ||
      old.speed != speed ||
      old.body != body ||
      old.tint != tint ||
      old.marker != marker ||
      old.dazed != dazed ||
      old.dazeTime != dazeTime ||
      old.happyTime != happyTime ||
      old.rush != rush ||
      old.hopTime != hopTime ||
      old.hopDir != hopDir ||
      old.finaleTime != finaleTime;
}
