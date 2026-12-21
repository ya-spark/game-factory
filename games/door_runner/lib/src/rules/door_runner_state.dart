/// Door runner rules for one round: lanes, doors coming down, steering, zap, slow, pause. There are no hearts: a wrong
/// door counts as wrong and the run goes on (the run ends on the shared pass rule, 8 of the last 10).
/// Pure Dart (no Flutter, no timers): the screen feeds it time with [DoorRunnerState.tick] and
/// maps keys and touches to the commands. Door choice and scoring are in `door_runner_rules.dart`
/// ([layoutDoors], [DoorRunnerRun]); the engine (`game_core`) supplies the level and the session.
library;

import 'dart:math';

import 'package:game_core/engine/engine.dart';

import 'door_runner_rules.dart';

/// Numbers per level.
class DoorRunSettings {
  const DoorRunSettings({
    required this.doors,
    required this.approachSeconds,
    required this.retry,
    required this.rampPerStreak,
    required this.rampCap,
  });

  /// Doors, and lanes, per question.
  final int doors;

  /// Seconds the doors take to come from the horizon to the runner at normal speed.
  final double approachSeconds;

  /// A wrong door is greyed out and the child tries another (younger level).
  final bool retry;

  /// The doors speed up by this much per right answer in a row, up to [rampCap].
  final double rampPerStreak;
  final double rampCap;

  /// Speed while Down is held.
  static const double slowFactor = 0.4;

  factory DoorRunSettings.forLevel(MiniGameLevel l) {
    if (!l.older) {
      return const DoorRunSettings(
        doors: 2,
        approachSeconds: 6,
        retry: true,
        rampPerStreak: 0,
        rampCap: 1,
      );
    }
    return DoorRunSettings(
      doors: l.harder ? 4 : 3,
      approachSeconds: l.harder ? 8 : 12,
      retry: false,
      rampPerStreak: 0.05,
      rampCap: 1.3,
    );
  }
}

enum DoorPhase { idle, approaching, answered }

enum DoorOutcome {
  /// The right door.
  right,

  /// A wrong door that ends the question (older level).
  wrong,

  /// A wrong door that only greys that door out (younger level).
  retry,
}

/// What one pick did.
class DoorPick {
  const DoorPick({
    required this.outcome,
    required this.index,
    required this.correctIndex,
    required this.gained,
    required this.clean,
    this.timedOut = false,
  });
  final DoorOutcome outcome;
  final int index;
  final int correctIndex;

  /// Score earned by this pick.
  final int gained;

  /// Right with no wrong try before it (the evidence counts only these as right).
  final bool clean;

  /// The question ended because the doors reached the runner, not because the player picked a door.
  final bool timedOut;
}

class DoorRunnerState {
  DoorRunnerState({
    required this.settings,
    required this.level,
    this.doorsWait = false,
    this.startLane,
  }) : run = DoorRunnerRun(level);

  /// The lane the runner was in when the last round ended (null: the middle lane). The first question starts there,
  /// kept inside its row of doors (owner, 21 Dec 2026: "Runner starts where it is left from last round").
  final int? startLane;
  bool _placed = false;

  final DoorRunSettings settings;
  final MiniGameLevel level;

  /// Doors never arrive by themselves: reduced motion, or the younger level.
  final bool doorsWait;

  /// Score and streak of the round.
  final DoorRunnerRun run;

  List<Door> doors = const [];
  int lane = 0;

  /// 0 at the horizon, 1 at the runner.
  double approach = 0;

  /// Everything [approach] has moved since the run began (never reset between questions). The floor lines of the scene
  /// are drawn from this one number, so they travel exactly as fast as the doors: same speed, same ramp, same slow
  /// zone, and they stand still whenever the doors do (paused, rushing, answered).
  double travel = 0;
  bool slow = false;
  bool paused = false;
  DoorPhase phase = DoorPhase.idle;
  int wrongTries = 0;

  /// Questions of this run answered wrong (older level: a wrong door; younger: not clean). The race tie-break and
  /// the results use it.
  int wrongAnswers = 0;

  /// Wrong doors already tried (younger level).
  final Set<int> disabled = {};

  /// The wrong door picked when the question ended (older level), for the view.
  int? missedIndex;

  /// Seconds a runner takes to rush to a tapped door; a zap (swipe up) is the short one.
  static const double rushSeconds = 0.4;
  static const double zapSeconds = 0.12;

  /// The door the runner is rushing to (null when not rushing), how far it has gone (0 at the
  /// runner line, 1 at the door) and how long the whole rush takes. A rush ends in a pick of that
  /// door; the doors hold still while it runs. The view keeps [rush] at 1 until the next question.
  int? rushIndex;
  double rush = 0;
  double _rushFor = rushSeconds;

  bool get waits => doorsWait || settings.retry;
  int get correctIndex => doors.indexWhere((d) => d.correct);
  bool get _live => phase == DoorPhase.approaching && !paused;

  /// 1 normally; faster with a streak (older), slower while Down is held.
  double get speed {
    final ramp = min(1 + settings.rampPerStreak * run.streak, settings.rampCap);
    return ramp * (slow ? DoorRunSettings.slowFactor : 1);
  }

  /// Starts a question with [newDoors] (one right door). The runner is continuous (owner, 21 Dec 2026): it stays in
  /// the lane it was in after the last door (kept inside the new row); the first question of a round starts in
  /// [startLane], or the middle lane.
  void startQuestion(List<Door> newDoors) {
    doors = newDoors;
    final last = newDoors.length - 1;
    lane = (_placed ? lane : (startLane ?? last ~/ 2)).clamp(0, last);
    _placed = true;
    approach = 0;
    slow = false;
    wrongTries = 0;
    missedIndex = null;
    rushIndex = null;
    rush = 0;
    disabled.clear();
    phase = DoorPhase.approaching;
  }

  bool get rushing => rushIndex != null;

  void moveLeft() {
    if (_live && !rushing) lane = max(0, lane - 1);
  }

  void moveRight() {
    if (_live && !rushing) lane = min(doors.length - 1, lane + 1);
  }

  /// Puts the runner in lane [i] (a tap on a lane). Nothing happens while rushing or paused.
  void goToLane(int i) {
    if (_live && !rushing && i >= 0 && i < doors.length) lane = i;
  }

  /// The runner moves to door [i]'s lane and rushes up to the door; the pick happens on arrival
  /// (in [tick]). [fast] is the zap (swipe up on a lane). Returns false when it cannot start
  /// (paused, already rushing, no such door, a greyed-out door).
  bool rushTo(int i, {bool fast = false}) {
    if (!_live ||
        rushing ||
        i < 0 ||
        i >= doors.length ||
        disabled.contains(i)) {
      return false;
    }
    lane = i;
    rushIndex = i;
    rush = 0;
    _rushFor = fast ? zapSeconds : rushSeconds;
    return true;
  }

  void setSlow(bool held) => slow = held;

  void pause() => paused = true;
  void resume() => paused = false;

  /// Zap: picks door [index], or the door in the runner's lane, at once (a rush in progress ends).
  DoorPick? zap([int? index]) {
    if (!_live) return null;
    final i = index ?? lane;
    rushIndex = null;
    rush = 0;
    final p = _pick(i);
    if (p != null && p.outcome != DoorOutcome.retry) {
      lane = i; // the runner stands at the door it zapped
      rush = 1;
    }
    return p;
  }

  /// Moves the doors by [dt] seconds. At the older level a door arriving at the runner is picked.
  DoorPick? tick(double dt) {
    if (!_live) return null;
    final to = rushIndex;
    if (to != null) {
      rush = min(1.0, rush + dt / _rushFor);
      if (rush < 1) return null;
      rushIndex = null;
      final p = _pick(to);
      if (p == null || p.outcome == DoorOutcome.retry) rush = 0;
      return p;
    }
    final before = approach;
    approach = min(1.0, approach + dt * speed / settings.approachSeconds);
    travel += approach - before;
    if (approach >= 1 && !waits) return _pick(lane, timedOut: true);
    return null;
  }

  DoorPick? _pick(int i, {bool timedOut = false}) {
    if (!_live || i < 0 || i >= doors.length || disabled.contains(i)) {
      return null;
    }
    final right = correctIndex;
    if (doors[i].correct) {
      final before = run.score;
      final clean = wrongTries == 0;
      if (!clean) wrongAnswers++;
      run.right();
      phase = DoorPhase.answered;
      return DoorPick(
        outcome: DoorOutcome.right,
        index: i,
        correctIndex: right,
        gained: run.score - before,
        clean: clean,
      );
    }
    if (settings.retry) {
      disabled.add(i);
      wrongTries++;
      return DoorPick(
        outcome: DoorOutcome.retry,
        index: i,
        correctIndex: right,
        gained: 0,
        clean: false,
      );
    }
    run.miss();
    wrongAnswers++;
    missedIndex = i;
    phase = DoorPhase.answered;
    return DoorPick(
      outcome: DoorOutcome.wrong,
      index: i,
      correctIndex: right,
      gained: 0,
      clean: false,
      timedOut: timedOut,
    );
  }
}
