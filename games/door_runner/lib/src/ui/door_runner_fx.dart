import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Effects the screen asks for: a floating "+N", sparkles and a coin pop on a door that bursts open, a dazed runner
/// and a wobbling door after a wrong pick, a flame burst and a short shake when the streak multiplier goes up.
/// The field draws and ages them; nothing here touches the rules. Only a few small objects live at a time and none is
/// created while the field ages them (the painters reuse what they can).
class DoorRunnerFx extends ChangeNotifier {
  final List<FxText> texts = [];
  final List<FxBurst> bursts = [];
  final List<FxCoin> coins = [];
  final List<FxFlame> flames = [];
  double shake = 0;

  /// Seconds since the right door was slammed open, and which lane (null: none this question).
  double? openAge;
  int openLane = 0;

  /// Seconds since a wrong pick, and which lane: the runner is dazed (bounces off, stars circle) and the door wobbles.
  double? dazeAge;
  int dazeLane = 0;

  /// Seconds into the end-of-round stunts (null: the round is still on), and the runner's lane: a sparkle burst and a
  /// coin go up at each of the three stunts.
  double? finaleAge;
  int finaleLane = 0;
  static const double finaleTime = 3.0;

  /// How long the door takes to swing open, and how long the dazed bounce and wobble last.
  static const double openTime = 0.32;
  static const double dazeBounce = 0.5;
  static const double dazeWobble = 0.9;
  static const double shakeTime = 0.25;

  void floatText(String text, int lane, Color color, {double extra = 0}) {
    texts.add(FxText(text, lane, color, extra: extra));
    notifyListeners();
  }

  void burst(int lane, Color color) {
    bursts.add(FxBurst(lane, color));
    notifyListeners();
  }

  /// The runner slams the right door open: it swings open with sparkles and a coin pops out.
  void doorOpens(int lane, Color color) {
    openAge = 0;
    openLane = lane;
    bursts.add(FxBurst(lane, color));
    coins.add(FxCoin(lane));
    notifyListeners();
  }

  /// A wrong door: the runner bounces off dazed and the door wobbles.
  void dazed(int lane) {
    dazeAge = 0;
    dazeLane = lane;
    notifyListeners();
  }

  /// The streak multiplier went up: a flame burst at the runner and a short shake.
  void streakUp(int lane) {
    flames.add(FxFlame(lane));
    shake = shakeTime;
    notifyListeners();
  }

  void shakeScreen() {
    shake = shakeTime;
    notifyListeners();
  }

  /// The round is complete: three seconds of stunts before the results.
  void finale(int lane) {
    finaleAge = 0;
    finaleLane = lane;
    openAge = null;
    dazeAge = null;
    _finaleCheer(lane);
    notifyListeners();
  }

  void _finaleCheer(int lane) {
    bursts.add(FxBurst(lane, const Color(0xFFFFE066)));
    coins.add(FxCoin(lane));
  }

  /// A new question: the door of the last one is closed again, nobody is dazed.
  void newQuestion() {
    openAge = null;
    dazeAge = null;
  }

  /// Called every frame by the field (never while the game is paused).
  void age(double dt) {
    for (final t in texts) {
      t.age += dt;
    }
    for (final b in bursts) {
      b.age += dt;
    }
    for (final c in coins) {
      c.age += dt;
    }
    for (final f in flames) {
      f.age += dt;
    }
    texts.removeWhere((t) => t.age >= FxText.life);
    bursts.removeWhere((b) => b.age >= FxBurst.life);
    coins.removeWhere((c) => c.age >= FxCoin.life);
    flames.removeWhere((f) => f.age >= FxFlame.life);
    if (openAge != null) openAge = openAge! + dt;
    if (dazeAge != null) dazeAge = dazeAge! + dt;
    final f = finaleAge;
    if (f != null) {
      finaleAge = f + dt;
      // A cheer at the start of the second and third stunts.
      if (f.floor() != finaleAge!.floor() && finaleAge! < finaleTime) {
        _finaleCheer(finaleLane);
      }
    }
    if (shake > 0) shake = (shake - dt).clamp(0, 1).toDouble();
  }

  /// 0 (shut) to 1 (open) for the door that was slammed open; 1 without the animation (reduced motion, no fx).
  double doorOpen(int lane, {required bool animate}) {
    if (!animate) return 1;
    final a = openAge;
    if (a == null || lane != openLane) return 1;
    return (a / openTime).clamp(0.0, 1.0);
  }

  /// Wobble angle of the door of [lane] after a wrong pick (radians), 0 when still.
  double doorWobble(int lane) {
    final a = dazeAge;
    if (a == null || lane != dazeLane || a > dazeWobble) return 0;
    final decay = 1 - a / dazeWobble;
    return 0.085 * decay * decay * math.sin(a * 30);
  }

  /// How far down the dazed runner is bounced back (0 to 1 of the bounce height), 0 when still.
  double runnerBounce() {
    final a = dazeAge;
    if (a == null || a > dazeBounce) return 0;
    final t = a / dazeBounce;
    return math.sin(t * math.pi) * (1 - t * 0.4);
  }
}

class FxText {
  FxText(this.text, this.lane, this.color, {this.extra = 0});

  /// Extra height above the door, so two texts at once do not overlap.
  final double extra;
  final String text;
  final int lane;
  final Color color;
  double age = 0;
  static const life = 0.9;

  /// Laid out once, when first painted.
  TextPainter? painter;
}

class FxBurst {
  FxBurst(this.lane, this.color);
  final int lane;
  final Color color;
  double age = 0;
  static const life = 0.6;
}

/// A gold coin that pops out of the door and falls back.
class FxCoin {
  FxCoin(this.lane);
  final int lane;
  double age = 0;
  static const life = 0.8;
}

/// Flames rising round the runner when the streak multiplier goes up.
class FxFlame {
  FxFlame(this.lane);
  final int lane;
  double age = 0;
  static const life = 0.7;
}
