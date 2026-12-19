import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'package:game_core/kit/keys/key_labels.dart';

import '../door_runner_ids.dart';
import 'door_runner_fx.dart';
import 'door_runner_style.dart';
import 'door_runner_view.dart';

/// Where things sit in the perspective view: a floor that narrows toward the horizon, one lane
/// per door. Pure maths so the painter and the widgets agree (and tests can check it).
class DoorRunnerGeometry {
  DoorRunnerGeometry(this.size, this.lanes)
    : horizon = size.height * (size.width < 500 ? 0.2 : 0.27),
      runnerLine = size.height - (size.width < 500 ? 92 : 104);
  final Size size;
  final int lanes;
  final double horizon;

  /// Where the doors' feet are when they reach the runner.
  final double runnerLine;

  double get cx => size.width / 2;
  double get _h0 => size.width * 0.15;
  double get _hb => size.width / 2;

  /// Half the floor width at depth [s] (0 horizon, 1 runner line, above 1 in front).
  double halfWidth(double s) => _h0 + (_hb - _h0) * s;
  double yAt(double s) => horizon + (runnerLine - horizon) * s;
  double get sMax => (size.height - horizon) / (runnerLine - horizon);
  double laneCenter(int i, double s) =>
      cx - halfWidth(s) + (2 * halfWidth(s) / lanes) * (i + 0.5);

  /// The lane under x (field coordinates) for a field [width] with [lanes] lanes: the lane rectangles of the field
  /// (each [width] / [lanes] wide, centred on the lane), clamped to the edges.
  static int laneAt(double x, double width, int lanes) {
    if (lanes <= 0 || width <= 0) return 0;
    return (x / (width / lanes)).floor().clamp(0, lanes - 1);
  }

  /// Depth of the doors for an approach of 0 (far) to 1 (at the runner).
  static double depth(double approach) => 0.2 + 0.8 * approach.clamp(0.0, 1.0);

  /// The rectangle of the door in [lane] when the doors have come [approach] of the way (the foot is the bottom edge).
  Rect doorRect(int lane, double approach) {
    final s = depth(approach);
    final laneW = 2 * halfWidth(s) / lanes;
    final w = min(laneW * 0.86, 160.0);
    final h = w * 260 / 160;
    return Rect.fromLTWH(laneCenter(lane, s) - w / 2, yAt(s) - h + 2, w, h);
  }

  /// How much depth a door covers for one unit of approach: the floor lines use the same rate.
  static const double depthPerApproach = 0.8;

  /// Number of cross lines on the floor and the depth span they repeat over (the horizon to a little past the runner).
  static const int floorLines = 8;
  static const double floorSpan = 1.12;

  /// Depth of floor line [k] after the doors have travelled [travel] (the state's `travel`). The lines move down the
  /// floor by exactly [depthPerApproach] per unit of door travel, so a line and a door at the same depth move together.
  static double floorLineDepth(int k, double travel) =>
      (k * floorSpan / floorLines + depthPerApproach * travel) % floorSpan;
}

/// The scene: sky details, floor, lanes and the doors coming down them, the runner at the
/// bottom, and effects. Draws [view] only. Tapping a door zaps it.
class DoorRunnerField extends StatefulWidget {
  const DoorRunnerField({
    super.key,
    required this.view,
    required this.onZap,
    this.fx,
    this.reduceMotion = false,
    this.interactive = true,
  });
  final DoorRunnerView view;

  /// False in the race: doors are not tappable (two players share one keyboard).
  final bool interactive;
  final void Function(int doorIndex) onZap;
  final DoorRunnerFx? fx;
  final bool reduceMotion;

  @override
  State<DoorRunnerField> createState() => _DoorRunnerFieldState();
}

class _DoorRunnerFieldState extends State<DoorRunnerField>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _time = 0;

  /// Seconds of running at the nominal pace: it grows with the runner's speed and sprint (animation only), so the stride
  /// never jumps when the pace changes, and it stands still when paused.
  double _runPhase = 0;

  @override
  void initState() {
    super.initState();
    loadRunnerArt(() {
      if (mounted) setState(() {});
    });
    if (!widget.reduceMotion) _ticker.start();
  }

  @override
  void didUpdateWidget(DoorRunnerField old) {
    super.didUpdateWidget(old);
    if (widget.reduceMotion && _ticker.isActive) _ticker.stop();
    if (!widget.reduceMotion && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration d) {
    final dt = _last == Duration.zero ? 0.0 : (d - _last).inMicroseconds / 1e6;
    _last = d;
    final v = widget.view;
    // Paused: every animation stands still (twinkle, stride, effects).
    if (!v.paused) {
      _time += dt;
      _runPhase += dt * v.speed * _sprint(v);
      widget.fx?.age(dt);
    }
    setState(() {});
  }

  /// The runner's legs go a little faster as the streak grows: up to 1.7 times at a streak of 10. Animation only; the
  /// doors, the score and the time to answer are the rules' and do not change.
  static double _sprint(DoorRunnerView v) => 1 + 0.07 * min(10, v.streak ?? 0);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final n = v.doors.length;
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final g = DoorRunnerGeometry(size, n);
        final approach = widget.reduceMotion ? 1.0 : v.approach;
        final shake = widget.fx == null || widget.fx!.shake <= 0
            ? Offset.zero
            : Offset(sin(_time * 90) * 5, cos(_time * 70) * 4) *
                  (widget.fx!.shake / DoorRunnerFx.shakeTime);
        final rs = size.width < 500 ? 72.0 : 84.0;
        return Transform.translate(
          offset: shake,
          child: Stack(
            key: DoorRunnerIds.field,
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: ScenePainter(
                    g: g,
                    active: v.lane,
                    time: _time,
                    travel: v.travel,
                    world: v.world,
                  ),
                ),
              ),
              for (var i = 0; i < n; i++)
                Positioned.fromRect(
                  key: DoorRunnerIds.lane(i),
                  rect: Rect.fromLTWH(
                    g.laneCenter(i, 1.0) - size.width / n / 2,
                    0,
                    size.width / n,
                    size.height,
                  ),
                  child: const IgnorePointer(),
                ),
              for (var i = 0; i < n; i++) _doorAt(g, approach, i, v),
              // Trail behind each runner, then the runner. In a race two runners (circle and
              // square marker) share the field and stand side by side when they share a lane.
              for (final r in _runners(v, g, rs)) ..._runner(g, r, rs, n),
              if (widget.fx != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: FxPainter(widget.fx!, g, approach),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  List<_Runner> _runners(DoorRunnerView v, DoorRunnerGeometry g, double rs) {
    if (!v.race) {
      return [
        _Runner(
          g.laneCenter(v.lane, 1.0),
          rs,
          null,
          DrColors.cyan,
          false,
          v.lane,
        ),
      ];
    }
    final size = rs * 0.8;
    final shared = v.lane == v.lane2;
    final off = shared ? size * 0.3 : 0.0;
    return [
      _Runner(
        g.laneCenter(v.lane, 1.0) + off,
        size,
        1,
        const Color(0xFFFFC740),
        v.locked1,
        v.lane,
      ),
      _Runner(
        g.laneCenter(v.lane2!, 1.0) - off,
        size,
        2,
        const Color(0xFF59CC9E),
        v.locked2,
        v.lane2!,
      ),
    ];
  }

  List<Widget> _runner(DoorRunnerGeometry g, _Runner r, double rs, int n) {
    final v = widget.view;
    final dur = widget.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final sz = r.size;
    // A rush carries the runner (and its trail) up the lane to the foot of its door.
    final up = widget.reduceMotion
        ? 0.0
        : (g.runnerLine - g.yAt(DoorRunnerGeometry.depth(v.approach))) *
              v.rush.clamp(0.0, 1.0);
    final fx = widget.fx;
    final animate = fx != null && !widget.reduceMotion;
    // A wrong door bounces the runner back down and around (dazed); a still, dazed runner with reduced motion.
    final dazed = v.dazed && r.player == null;
    final bounce = dazed && animate ? fx.runnerBounce() * sz * 0.5 : 0.0;
    // The door is further up the lane, so narrower: the rush also slides the runner sideways to the foot of its door.
    final dx = widget.reduceMotion
        ? 0.0
        : (g.laneCenter(r.lane, DoorRunnerGeometry.depth(v.approach)) -
                  g.laneCenter(r.lane, 1.0)) *
              v.rush.clamp(0.0, 1.0);
    final dy = bounce - up;
    Widget lift(Widget c) => dy == 0 && dx == 0
        ? c
        : Transform.translate(offset: Offset(dx, dy), child: c);
    return [
      for (final (dy, a, t) in [
        (sz * 0.62, 0.28, sz * 0.5),
        (sz * 0.92, 0.14, sz * 0.36),
      ])
        AnimatedPositioned(
          duration: dur,
          left: r.x - t / 2,
          top: g.runnerLine + sz * 0.5 + dy - t / 2,
          width: t,
          height: t,
          child: lift(
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: r.tint.withValues(alpha: a),
              ),
            ),
          ),
        ),
      AnimatedPositioned(
        duration: dur,
        curve: Curves.easeOut,
        left: r.x - sz / 2,
        top: g.runnerLine + 4,
        width: sz,
        height: sz,
        child: lift(
          Opacity(
            opacity: r.locked ? 0.4 : 1,
            child: Semantics(
              label: r.player == null
                  ? 'Runner in lane ${r.lane + 1} of $n'
                  : 'Player ${r.player} in lane ${r.lane + 1} of $n${r.locked ? ', locked out' : ''}',
              child: CustomPaint(
                key: r.player == null
                    ? DoorRunnerIds.runner
                    : (r.player == 1
                          ? DoorRunnerIds.runner1
                          : DoorRunnerIds.runner2),
                painter: RunnerPainter(
                  time: _runPhase,
                  dazed: dazed,
                  dazeTime: animate ? (fx.dazeAge ?? 0) : 0,
                  speed: v.paused || r.locked ? 0 : 1,
                  tint: r.tint,
                  marker: r.player,
                  art: runnerArt,
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _doorAt(
    DoorRunnerGeometry g,
    double approach,
    int i,
    DoorRunnerView v,
  ) {
    final rect = g.doorRect(i, approach);
    final door = v.doors[i];
    final fx = widget.fx;
    final animate = fx != null && !widget.reduceMotion;
    // The right door has been slammed open (swinging in [DoorRunnerFx.openTime]); a wrong one wobbles.
    final open = door.mark == DoorMark.right
        ? (fx?.doorOpen(i, animate: animate) ?? 1.0)
        : 0.0;
    final wobble = animate && door.mark == DoorMark.wrong
        ? fx.doorWobble(i)
        : 0.0;
    final can =
        widget.interactive &&
        !v.answered &&
        !v.paused &&
        door.mark != DoorMark.wrong;
    return Positioned.fromRect(
      rect: rect,
      child: DoorWidget(
        key: DoorRunnerIds.door(i),
        door: door,
        open: open,
        wobble: wobble,
        index: i,
        enabled: can,
        onZap: () => widget.onZap(i),
      ),
    );
  }
}

/// One door: painted arch and panel with a label plaque and its key number. Drawn at 160 by 260
/// and scaled to fit.
class DoorWidget extends StatelessWidget {
  const DoorWidget({
    super.key,
    required this.door,
    required this.index,
    required this.enabled,
    required this.onZap,
    this.open = 0,
    this.wobble = 0,
  });
  final DoorView door;

  /// 0 shut to 1 swung open (the right door after the runner slammed it); [wobble] is a small tilt in radians.
  final double open;
  final double wobble;
  final int index;
  final bool enabled;
  final VoidCallback onZap;

  @override
  Widget build(BuildContext context) {
    final off = door.mark == DoorMark.wrong;
    final right = door.mark == DoorMark.right;
    final status = off
        ? ', not this door'
        : right
        ? ', the right door'
        : '';
    return Semantics(
      button: true,
      excludeSemantics: true,
      enabled: enabled,
      label: 'Door ${index + 1}: ${door.label}$status',
      onTap: enabled ? onZap : null,
      child: FocusableActionDetector(
        enabled: enabled,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onZap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onZap : null,
          child: _wobbled(
            FittedBox(
              child: SizedBox(
                width: 160,
                height: 260,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(80),
                    ),
                    boxShadow: off
                        ? null
                        : drGlow(
                            right ? DrColors.mint : DrColors.lilac,
                            alpha: right ? 0.6 + 0.3 * open : 0.5,
                            blur: right ? 28 + 16 * open : 28,
                          ),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: DoorPainter(door.mark, open),
                        ),
                      ),
                      Positioned(
                        left: 22,
                        top: 100,
                        width: 116,
                        height: 46,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(
                              alpha: (off ? 0.18 : 0.3) * (1 - 0.85 * open),
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(
                                alpha: 0.35 * (1 - open),
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                door.label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white.withValues(
                                    alpha: (off ? 0.6 : 1) * (1 - 0.7 * open),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (keyHintsVisible(context))
                        Positioned(
                          left: 16,
                          top: 212,
                          width: 28,
                          height: 28,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (off)
                        const Positioned(
                          right: 14,
                          top: 212,
                          child: Icon(
                            Icons.block,
                            color: Colors.white70,
                            size: 30,
                          ),
                        ),
                      if (right)
                        const Positioned(
                          right: 14,
                          top: 212,
                          child: Icon(
                            Icons.check_circle,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The door tilts a little about its foot (the wobble after a wrong pick).
  Widget _wobbled(Widget child) => wobble == 0
      ? child
      : Transform.rotate(
          angle: wobble,
          alignment: Alignment.bottomCenter,
          child: child,
        );
}

/// The door art: stone arch, glowing panel, grooves, knob. 160 by 260.
class DoorPainter extends CustomPainter {
  DoorPainter(this.mark, [this.open = 0]);
  final DoorMark mark;

  /// 0 shut to 1 swung open: the leaf squeezes to the hinge and warm light shows behind it.
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final (frame, panel) = switch (mark) {
      DoorMark.idle => (
        const [Color(0xFF8F78E8), Color(0xFF3A2A80)],
        const [Color(0xFF9A7BFF), Color(0xFF5A3FD0)],
      ),
      DoorMark.wrong => (
        const [Color(0xFF4A4468), Color(0xFF2C2750)],
        const [Color(0xFF3B3560), Color(0xFF2A2548)],
      ),
      DoorMark.right => (
        const [Color(0xFF7DF5C4), Color(0xFF1B7F58)],
        const [Color(0xFF58F0B0), Color(0xFF16A36B)],
      ),
    };
    Path arch(double inset) {
      final r = 76.0 - inset;
      return Path()
        ..moveTo(4 + inset, 256 - inset)
        ..lineTo(4 + inset, 84)
        ..arcToPoint(
          Offset(156 - inset, 84),
          radius: Radius.circular(r),
          clockwise: true,
        )
        ..lineTo(156 - inset, 256 - inset)
        ..close();
    }

    Shader grad(List<Color> c) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: c,
    ).createShader(Offset.zero & size);
    canvas.drawPath(arch(0), Paint()..shader = grad(frame));
    canvas.drawPath(
      arch(0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF231760),
    );
    if (open > 0) {
      // Warm light behind the opened door, then the leaf swung to the hinge (a squeeze about x = 16).
      canvas.drawPath(
        arch(12),
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, 0.2),
            radius: 0.9,
            colors: [Color(0xFFFFF6C2), Color(0xFFFFC740), Color(0xFF7A4A10)],
            stops: [0, 0.5, 1],
          ).createShader(Offset.zero & size),
      );
      final sx = 1 - 0.84 * open;
      canvas.save();
      canvas.clipPath(arch(12));
      canvas.translate(16, 160);
      canvas.scale(sx, 1 - (1 - sx) * 0.1);
      canvas.translate(-16, -160);
      canvas.drawPath(arch(12), Paint()..shader = grad(panel));
      canvas.restore();
    } else {
      canvas.drawPath(arch(12), Paint()..shader = grad(panel));
    }
    canvas.drawPath(
      arch(12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    if (open > 0) return;
    final groove = Paint()
      ..color = Colors.black.withValues(alpha: 0.10)
      ..strokeWidth = 3;
    canvas.drawLine(const Offset(80, 22), const Offset(80, 250), groove);
    canvas.drawLine(const Offset(30, 190), const Offset(130, 190), groove);
    canvas.drawCircle(
      const Offset(132, 170),
      8,
      Paint()..color = DrColors.gold,
    );
    canvas.drawCircle(
      const Offset(132, 170),
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFB8860B),
    );
    canvas.save();
    canvas.translate(60, 40);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 52, height: 20),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(DoorPainter old) => old.mark != mark || old.open != open;
}

/// Stars, moon, hills, towers, the perspective floor, lanes, the moving cross lines and the
/// runner line. The sky gradient itself is the frame's backdrop.
class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.g,
    required this.active,
    required this.time,
    required this.travel,
    required this.world,
  });
  final DoorRunnerGeometry g;
  final int active;
  final double time;
  final double travel;
  final int world;

  static final List<(double, double, double)> _stars = () {
    final r = Random(11);
    return [
      for (var i = 0; i < 46; i++)
        (r.nextDouble(), r.nextDouble(), r.nextDouble()),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, hz = g.horizon;
    final star = Paint();
    for (final (x, y, ph) in _stars) {
      final a = 0.3 + 0.6 * (0.5 + 0.5 * sin(time * 0.8 + ph * 6.28));
      star.color = Colors.white.withValues(alpha: a);
      canvas.drawCircle(Offset(x * w, y * (hz - 10)), 0.7 + ph * 1.3, star);
    }
    final moon = Offset(w * 0.8, hz * 0.42);
    canvas.drawCircle(
      moon,
      hz * 0.36,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE9A8).withValues(alpha: 0.5),
            const Color(0x00FFE9A8),
          ],
        ).createShader(Rect.fromCircle(center: moon, radius: hz * 0.36)),
    );
    canvas.drawCircle(
      moon,
      min(26, hz * 0.15),
      Paint()..color = const Color(0xFFFFE08A),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(g.cx, hz),
        width: w * 1.1,
        height: hz * 0.9,
      ),
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFFFFB86B).withValues(alpha: 0.7),
                const Color(0x00FFB86B),
              ],
            ).createShader(
              Rect.fromCenter(
                center: Offset(g.cx, hz),
                width: w * 1.1,
                height: hz * 0.9,
              ),
            ),
    );
    // Far hills and castle towers.
    final hills = Path()
      ..moveTo(0, hz)
      ..lineTo(0, hz * 0.84)
      ..cubicTo(w * 0.12, hz * 0.7, w * 0.22, hz * 0.9, w * 0.34, hz * 0.8)
      ..cubicTo(w * 0.46, hz * 0.7, w * 0.6, hz * 0.66, w * 0.72, hz * 0.86)
      ..cubicTo(w * 0.8, hz * 0.95, w * 0.92, hz * 0.72, w, hz * 0.88)
      ..lineTo(w, hz)
      ..close();
    canvas.drawPath(
      hills,
      Paint()..color = const Color(0xFF3A2A8A).withValues(alpha: 0.75),
    );
    for (final (tx, th, tw) in const [
      (0.14, 0.30, 0.05),
      (0.2, 0.22, 0.04),
      (0.62, 0.34, 0.055),
      (0.68, 0.24, 0.04),
      (0.4, 0.18, 0.035),
    ]) {
      final x = w * tx, tww = w * tw, h = hz * th * 1.6, c = hz * 0.04;
      canvas.drawPath(
        Path()
          ..moveTo(x, hz)
          ..lineTo(x, hz - h)
          ..relativeLineTo(tww * 0.25, 0)
          ..relativeLineTo(0, -c)
          ..relativeLineTo(tww * 0.2, 0)
          ..relativeLineTo(0, c)
          ..relativeLineTo(tww * 0.2, 0)
          ..relativeLineTo(0, -c)
          ..relativeLineTo(tww * 0.2, 0)
          ..relativeLineTo(0, c)
          ..relativeLineTo(tww * 0.15, 0)
          ..lineTo(x + tww, hz)
          ..close(),
        Paint()..color = const Color(0xFF2A1B6B),
      );
    }
    // Floor.
    final sm = g.sMax;
    final floor = Path()
      ..moveTo(g.cx - g.halfWidth(0), hz)
      ..lineTo(g.cx + g.halfWidth(0), hz)
      ..lineTo(g.cx + g.halfWidth(sm), size.height)
      ..lineTo(g.cx - g.halfWidth(sm), size.height)
      ..close();
    canvas.drawPath(
      floor,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A1F7A), Color(0xFF120A38)],
        ).createShader(Offset.zero & size),
    );
    double lt(int k) =>
        g.cx - g.halfWidth(0) + (2 * g.halfWidth(0) / g.lanes) * k;
    double lb(int k) =>
        g.cx - g.halfWidth(sm) + (2 * g.halfWidth(sm) / g.lanes) * k;
    canvas.drawPath(
      Path()
        ..moveTo(lt(active), hz)
        ..lineTo(lt(active + 1), hz)
        ..lineTo(lb(active + 1), size.height)
        ..lineTo(lb(active), size.height)
        ..close(),
      Paint()..color = DrColors.cyan.withValues(alpha: 0.13),
    );
    // Cross lines travel with the doors: same depth rate as a door, from the same `travel` number (never a clock of
    // their own), so the floor does not slide under the doors and the runner.
    for (var k = 0; k < DoorRunnerGeometry.floorLines; k++) {
      final s = DoorRunnerGeometry.floorLineDepth(k, travel);
      final y = g.yAt(s);
      if (y > size.height || s < 0.02) continue;
      canvas.drawLine(
        Offset(g.cx - g.halfWidth(s), y),
        Offset(g.cx + g.halfWidth(s), y),
        Paint()
          ..color = DrColors.lilac.withValues(alpha: 0.1 + 0.2 * s.clamp(0, 1))
          ..strokeWidth = 1 + 2 * s,
      );
    }
    final lane = Paint()
      ..strokeWidth = 3
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          DrColors.lilac.withValues(alpha: 0.2),
          DrColors.lilac.withValues(alpha: 0.75),
        ],
      ).createShader(Offset.zero & size);
    for (var k = 0; k <= g.lanes; k++) {
      canvas.drawLine(Offset(lt(k), hz), Offset(lb(k), size.height), lane);
    }
    // Runner line, dashed and cyan.
    final dash = Paint()
      ..color = DrColors.cyan.withValues(alpha: 0.8)
      ..strokeWidth = 3;
    final x0 = g.cx - g.halfWidth(1), x1 = g.cx + g.halfWidth(1);
    for (var x = x0; x < x1; x += 24) {
      canvas.drawLine(
        Offset(x, g.runnerLine),
        Offset(min(x + 14, x1), g.runnerLine),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(ScenePainter old) => true;
}

/// A round friendly critter (no person): halo, feet that bob, body, eyes, cheeks, smile.
/// The runner's artwork (`assets/runner/runner_256.png`), loaded once. Stays null when it cannot be
/// loaded, and [RunnerPainter] then draws the original vector runner.
ui.Image? runnerArt;
Future<void>? _runnerArtLoading;

/// Loads [runnerArt]; safe to call often. Calls [onLoaded] when the image arrives.
Future<void> loadRunnerArt([VoidCallback? onLoaded]) {
  if (runnerArt != null) {
    onLoaded?.call();
    return Future.value();
  }
  return _runnerArtLoading ??=
      () async {
        try {
          final data = await rootBundle.load(
            'packages/game_door_runner/assets/runner/runner_256.png',
          );
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
          );
          runnerArt = (await codec.getNextFrame()).image;
        } catch (_) {
          runnerArt = null;
        }
      }().then((_) {
        if (runnerArt != null) onLoaded?.call();
      });
}

class RunnerPainter extends CustomPainter {
  RunnerPainter({
    required this.time,
    required this.speed,
    this.tint = DrColors.cyan,
    this.marker,
    this.art,
    this.dazed = false,
    this.dazeTime = 0,
  });
  final double time;

  /// Dazed after a wrong door: three stars circle over its head ([dazeTime] seconds since the pick turns them; 0 and
  /// reduced motion hold them still).
  final bool dazed;
  final double dazeTime;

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
  static final Paint _starFill = Paint()..color = DrColors.gold;
  static final Paint _starLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.35
    ..color = const Color(0xFFB8860B);

  void _daze(Canvas canvas) {
    if (!dazed) return;
    for (var k = 0; k < 3; k++) {
      final a = dazeTime * 9 + k * 2 * pi / 3;
      // An ellipse over the head; the star behind the head is smaller and fainter.
      final back = sin(a) < 0;
      canvas.save();
      canvas.translate(48 + cos(a) * 27, 11 + sin(a) * 6);
      canvas.scale(back ? 5.0 : 7.5);
      canvas.drawPath(_star, _starFill);
      canvas.drawPath(_star, _starLine);
      canvas.restore();
    }
  }

  /// The artwork to draw instead of the vector runner (null: vector fallback).
  final ui.Image? art;
  final double speed;

  /// The glow colour (a race gives each player their own).
  final Color tint;

  /// Race: 1 draws a circle badge over the runner, 2 a square one (colour is never the only cue).
  final int? marker;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 96;
    canvas.scale(k);
    const c = Offset(48, 48);
    canvas.drawCircle(
      c,
      46,
      Paint()
        ..shader = RadialGradient(
          colors: [tint.withValues(alpha: 0.55), tint.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: 46)),
    );
    if (art != null) {
      final wave = sin(time * 14 * speed) * (speed > 0 ? 1 : 0);
      canvas.save();
      canvas.translate(48, 90);
      canvas.rotate(wave * 0.07);
      canvas.translate(-48, -90);
      canvas.drawImageRect(
        art!,
        Rect.fromLTWH(0, 0, art!.width.toDouble(), art!.height.toDouble()),
        Rect.fromLTWH(7, 7 + (speed > 0 ? wave.abs() * -2 : 0), 82, 82),
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      _daze(canvas);
      _marker(canvas);
      return;
    }
    final stride = sin(time * 14 * speed) * 3 * (speed > 0 ? 1 : 0);
    final foot = Paint()..color = DrColors.gold;
    final footLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFB8860B);
    for (final (x, dy) in [(36.0, stride), (60.0, -stride)]) {
      final r = Rect.fromCenter(
        center: Offset(x, 80 + dy),
        width: 18,
        height: 10,
      );
      canvas.drawOval(r, foot);
      canvas.drawOval(r, footLine);
    }
    final bob = speed > 0 ? sin(time * 14 * speed).abs() * -2 : 0.0;
    final body = Offset(48, 46 + bob);
    canvas.drawCircle(
      body,
      28,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9BF7FF), Color(0xFF3F8BFF)],
        ).createShader(Rect.fromCircle(center: body, radius: 28)),
    );
    canvas.drawCircle(
      body,
      28,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF1B3E9C),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: body + const Offset(-10, -14),
        width: 18,
        height: 10,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
    for (final dx in [-10.0, 10.0]) {
      canvas.drawCircle(
        body + Offset(dx, 0),
        7.5,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        body + Offset(dx + 1, -2),
        3.6,
        Paint()..color = DrColors.ink,
      );
    }
    for (final dx in [-18.0, 18.0]) {
      canvas.drawCircle(
        body + Offset(dx, 10),
        4,
        Paint()..color = const Color(0xFFFF7BAC).withValues(alpha: 0.6),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(body.dx - 6, body.dy + 12)
        ..quadraticBezierTo(body.dx, body.dy + 17, body.dx + 6, body.dy + 12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1B3E9C),
    );
    _daze(canvas);
    _marker(canvas);
  }

  void _marker(Canvas canvas) {
    if (marker != null) {
      final badge = Paint()..color = tint;
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white;
      const at = Offset(48, 8);
      if (marker == 1) {
        canvas.drawCircle(at, 8, badge);
        canvas.drawCircle(at, 8, ring);
      } else {
        final r = Rect.fromCenter(center: at, width: 15, height: 15);
        canvas.drawRect(r, badge);
        canvas.drawRect(r, ring);
      }
    }
  }

  @override
  bool shouldRepaint(RunnerPainter old) =>
      old.time != time ||
      old.speed != speed ||
      old.tint != tint ||
      old.marker != marker ||
      old.dazed != dazed ||
      old.dazeTime != dazeTime ||
      old.art != art;
}

/// Floating "+N", sparkles and a coin pop where a door bursts open, and flames round the runner when the streak
/// multiplier goes up. Cheap on purpose: shared unit paths and two reused paints, no list or path built while painting.
class FxPainter extends CustomPainter {
  FxPainter(this.fx, this.g, this.approach) : super(repaint: fx);
  final DoorRunnerFx fx;
  final DoorRunnerGeometry g;
  final double approach;

  static final Path _spark = Path()
    ..moveTo(0, -1)
    ..quadraticBezierTo(0.12, -0.12, 1, 0)
    ..quadraticBezierTo(0.12, 0.12, 0, 1)
    ..quadraticBezierTo(-0.12, 0.12, -1, 0)
    ..quadraticBezierTo(-0.12, -0.12, 0, -1)
    ..close();
  static final Path _flame = Path()
    ..moveTo(0, -1)
    ..cubicTo(0.9, -0.2, 0.8, 0.8, 0, 1)
    ..cubicTo(-0.8, 0.8, -0.9, -0.2, 0, -1)
    ..close();
  static final Paint _p = Paint();
  static final Paint _rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in fx.bursts) {
      final t = b.age / FxBurst.life;
      final door = g.doorRect(b.lane, approach);
      final c = door.center;
      final reach = door.width * 1.1;
      final out = Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
      final alpha = (1 - t).clamp(0.0, 1.0);
      // Two rings of four-point sparkles flying out of the door, one gold, one in the door's colour.
      for (var i = 0; i < 12; i++) {
        final ring = i.isEven ? 1.0 : 0.62;
        final a = i * pi / 6 + 0.2 + t * 0.6 * ring;
        final r = (0.25 + 0.75 * out) * reach * ring;
        _p.color = (i % 3 == 0 ? DrColors.gold : b.color).withValues(
          alpha: alpha,
        );
        canvas.save();
        canvas.translate(c.dx + cos(a) * r, c.dy + sin(a) * r);
        canvas.rotate(a + t * 2);
        canvas.scale(4 + 11 * (1 - t) * ring);
        canvas.drawPath(_spark, _p);
        canvas.restore();
      }
    }
    for (final k in fx.coins) {
      final t = k.age / FxCoin.life;
      final door = g.doorRect(k.lane, approach);
      // Pops up out of the door, turns over and falls back.
      final y = door.top - 6 - (door.height * 0.5) * (4 * t * (1 - t)) * 1.5;
      final x = door.center.dx + door.width * 0.18 * t;
      final spin = cos(t * 16).abs().clamp(0.18, 1.0);
      final r = max(11.0, door.width * 0.2);
      final alpha = t > 0.8 ? (1 - t) / 0.2 : 1.0;
      final rect = Rect.fromCenter(
        center: Offset(x, y),
        width: 2 * r * spin,
        height: 2 * r,
      );
      _p.color = DrColors.gold.withValues(alpha: alpha);
      canvas.drawOval(rect, _p);
      _rim.color = const Color(0xFFB8860B).withValues(alpha: alpha);
      canvas.drawOval(rect, _rim);
      _p.color = Colors.white.withValues(alpha: 0.55 * alpha);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x - r * 0.25 * spin, y - r * 0.3),
          width: r * 0.5 * spin,
          height: r * 0.7,
        ),
        _p,
      );
    }
    for (final f in fx.flames) {
      final t = f.age / FxFlame.life;
      // Round the runner, which stands at the foot of its door.
      final door = g.doorRect(f.lane, approach);
      final c = Offset(door.center.dx, door.bottom + 40);
      final alpha = (1 - t).clamp(0.0, 1.0);
      for (var i = 0; i < 9; i++) {
        final spread = (i - 4) / 4; // -1 .. 1
        final rise =
            (6 + 60 * Curves.easeOut.transform(t.clamp(0.0, 1.0))) *
            (1 - 0.25 * spread.abs());
        final x = c.dx + spread * 40;
        final y = c.dy - rise;
        _p.color = Color.lerp(
          const Color(0xFFFFD84D),
          const Color(0xFFFF6A2A),
          t,
        )!.withValues(alpha: alpha * 0.9);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(spread * 0.35);
        canvas.scale(9 * (1 - 0.5 * t), 20 * (1 - 0.4 * t));
        canvas.drawPath(_flame, _p);
        canvas.restore();
      }
    }
    for (final t in fx.texts) {
      final tp = t.painter ??= TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(
            color: t.color,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            shadows: drTextShadow,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final door = g.doorRect(t.lane, approach);
      final c = Offset(door.center.dx, door.top - 14 - t.extra - 46 * t.age);
      final a = (1 - t.age / FxText.life).clamp(0.0, 1.0);
      // Fade by layer opacity of the shared painter (no new text layout per frame).
      _p.color = Color.fromRGBO(0, 0, 0, a);
      canvas.saveLayer(
        Rect.fromCenter(
          center: c,
          width: tp.width + 24,
          height: tp.height + 24,
        ),
        _p,
      );
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FxPainter old) => true;
}

/// Where a runner stands and how it looks (private to the field).
class _Runner {
  const _Runner(
    this.x,
    this.size,
    this.player,
    this.tint,
    this.locked,
    this.lane,
  );
  final double x;
  final double size;
  final int? player;
  final Color tint;
  final bool locked;
  final int lane;
}
