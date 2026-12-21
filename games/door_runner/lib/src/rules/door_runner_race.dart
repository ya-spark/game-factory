/// Door runner, race: two players run the same doors and each locks in one answer; the right door
/// is shown only once both have locked in (owner, 21 Dec 2026). Pure Dart, no
/// Flutter, no timers: the screen feeds time with [DoorRaceState.tick]. Door layout is
/// [layoutDoors]; the doors' count and pace are [DoorRunSettings]. Nothing here touches a quiz
/// session: a race records no progress.
library;

import 'dart:math';

import 'package:game_core/engine/engine.dart';

import 'door_runner_rules.dart';
import 'door_runner_state.dart';

/// Right answers needed to win the race.
int raceTarget(MiniGameLevel level) => level.harder ? 7 : 5;

/// What a pick did to the player who made it.
enum RaceOutcome {
  /// The choice is locked in; nothing is shown about it until both players have locked in.
  locked,

  /// Shown at the reveal: the right door, a point.
  right,

  /// Shown at the reveal: a wrong door, a wrong answer for the tie-break.
  wrong,
}

class RacePick {
  const RacePick(this.player, this.index, this.outcome);
  final int player;
  final int index;
  final RaceOutcome outcome;
}

class DoorRaceState {
  DoorRaceState({
    required this.settings,
    required this.level,
    this.doorsWait = false,
    int? target,
  }) : target = target ?? raceTarget(level);

  final DoorRunSettings settings;
  final MiniGameLevel level;

  /// Doors never arrive by themselves: reduced motion, or the younger level.
  final bool doorsWait;

  /// Points needed to win.
  final int target;

  List<Door> doors = const [];
  final Map<int, int> _lane = {1: 0, 2: 0};
  final Map<int, int> _points = {1: 0, 2: 0};
  final Map<int, int> _wrongs = {1: 0, 2: 0};
  final Map<int, int> _choice = {};
  final Set<int> _scored = {};
  final Set<int> _wrongDoors = {};

  /// 0 at the horizon, 1 at the runner line.
  double approach = 0;

  /// Everything [approach] has moved since the race began: the floor lines are drawn from it (same speed as the doors).
  double travel = 0;
  bool paused = false;
  DoorPhase phase = DoorPhase.idle;

  bool get waits => doorsWait || settings.retry;
  bool get _live => phase == DoorPhase.approaching && !paused;
  int get correctIndex => doors.indexWhere((d) => d.correct);

  int laneOf(int player) => _lane[player]!;
  int pointsOf(int player) => _points[player]!;

  /// Wrong doors this player picked in the race (the tie-break: fewer wrong answers wins when points are level).
  int wrongOf(int player) => _wrongs[player]!;

  /// This player has locked in their answer for the question (their runner stops; no right or wrong is shown yet).
  bool isLocked(int player) => _choice.containsKey(player);

  /// The door this player locked in, or null.
  int? choiceOf(int player) => _choice[player];

  /// The players who scored on the question that just ended (both when both were right).
  Set<int> get scorers => Set.unmodifiable(_scored);

  /// Wrong doors the players locked in, known only after the reveal (empty while the question is open).
  Set<int> get wrongDoors => Set.unmodifiable(_wrongDoors);

  bool get questionOver => phase == DoorPhase.answered;

  /// The player who took the race, or null. Two players level at or past the target play on.
  int? get winner {
    final a = _points[1]!, b = _points[2]!;
    if (max(a, b) < target || a == b) return null;
    return a > b ? 1 : 2;
  }

  bool get isOver => winner != null;

  /// When the questions run out: more points wins; level points are broken by fewer wrong answers (owner, 19 Dec
  /// 2026, no hearts any more); still level is a draw (0).
  int decideWhenOut() {
    final a = _points[1]!, b = _points[2]!;
    if (a != b) return a > b ? 1 : 2;
    final wa = _wrongs[1]!, wb = _wrongs[2]!;
    return wa == wb ? 0 : (wa < wb ? 1 : 2);
  }

  /// Starts a question with [newDoors] (one right door). Player 2 starts in the first lane and
  /// player 1 in the last, each on their own side.
  void startQuestion(List<Door> newDoors) {
    doors = newDoors;
    _lane[2] = 0;
    _lane[1] = newDoors.length - 1;
    approach = 0;
    _choice.clear();
    _results = const [];
    _scored.clear();
    _wrongDoors.clear();
    phase = DoorPhase.approaching;
  }

  void moveLeft(int player) {
    if (_live && !isLocked(player)) _lane[player] = max(0, _lane[player]! - 1);
  }

  void moveRight(int player) {
    if (_live && !isLocked(player)) {
      _lane[player] = min(doors.length - 1, _lane[player]! + 1);
    }
  }

  void pause() => paused = true;
  void resume() => paused = false;

  /// Zap: [player] locks in door [index], or the door in their lane. Returns a
  /// [RaceOutcome.locked] pick; when this was the second lock the question is revealed at once
  /// ([questionOver], [scorers], [results]).
  RacePick? zap(int player, [int? index]) =>
      _pick(player, index ?? _lane[player]!);

  /// The reveal of the question that just ended: one pick per player, right or wrong (empty while open).
  List<RacePick> get results => List.unmodifiable(_results);
  List<RacePick> _results = const [];

  /// Moves the doors by [dt] seconds. When they reach the line (and do not wait) every player who
  /// has not locked in takes the door in their lane, and the question is revealed: returns the
  /// [results]. Both on the right door both score.
  List<RacePick> tick(double dt) {
    if (!_live) return const [];
    final before = approach;
    approach = min(1.0, approach + dt / settings.approachSeconds);
    travel += approach - before;
    if (approach < 1 || waits) return const [];
    for (final p in [1, 2]) {
      _choice.putIfAbsent(p, () => _lane[p]!);
    }
    return _reveal();
  }

  RacePick? _pick(int player, int i) {
    if (!_live || isLocked(player) || i < 0 || i >= doors.length) return null;
    _choice[player] = i;
    if (_choice.length == 2) _reveal();
    return RacePick(player, i, RaceOutcome.locked);
  }

  /// Both players have locked in (or the doors reached the line): score the right ones, count
  /// the wrong ones, and end the question.
  List<RacePick> _reveal() {
    final picks = <RacePick>[];
    for (final p in [1, 2]) {
      final i = _choice[p]!;
      if (doors[i].correct) {
        _points[p] = _points[p]! + 1;
        _scored.add(p);
        picks.add(RacePick(p, i, RaceOutcome.right));
      } else {
        _wrongs[p] = _wrongs[p]! + 1;
        _wrongDoors.add(i);
        picks.add(RacePick(p, i, RaceOutcome.wrong));
      }
    }
    _results = picks;
    phase = DoorPhase.answered;
    return picks;
  }
}
