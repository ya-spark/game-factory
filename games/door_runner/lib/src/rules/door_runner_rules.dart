/// Door runner door choice and score: one right door among wrong ones, seeded. Pure Dart.
library;

import 'dart:math';

import 'package:game_core/engine/engine.dart';

const String doorRunnerId = 'door_runner';

class Door {
  const Door(this.label, this.correct);
  final String label;
  final bool correct;
}

/// The doors for one question: one correct option and wrong ones, in a random order.
/// Returns null when the item has too few options.
List<Door>? layoutDoors(ContentItem item, int doors, Random random) {
  final options = mcqOptions(item);
  final right = mcqCorrectIndexes(item);
  if (right.isEmpty || options.length < 2) return null;
  final correct = right.toList()..shuffle(random);
  final wrong = [
    for (var i = 0; i < options.length; i++)
      if (!right.contains(i)) i,
  ]..shuffle(random);
  final n = min(doors, options.length);
  final picked = <Door>[
    Door(options[correct.first], true),
    for (final i in wrong.take(n - 1)) Door(options[i], false),
  ]..shuffle(random);
  return picked.length < 2 ? null : picked;
}

/// The streak tier: 0 below a streak of 3, then 1 (3 in a row), 2 (5), 3 (8) and 4 (12 or more). When a right answer takes
/// the streak to a higher tier the screen celebrates it (a flame burst and a short shake); the score and the speed of
/// the doors do not depend on it.
int streakTier(int streak) => streak >= 12
    ? 4
    : streak >= 8
    ? 3
    : streak >= 5
    ? 2
    : streak >= 3
    ? 1
    : 0;

/// Score and streak of one run.
class DoorRunnerRun {
  DoorRunnerRun(this.level);
  final MiniGameLevel level;
  int score = 0;
  int streak = 0;
  int bestStreak = 0;
  int passed = 0;

  void right() {
    score += scoreForAnswer(streak: streak, older: level.older);
    streak++;
    passed++;
    if (streak > bestStreak) bestStreak = streak;
  }

  /// A wrong door or a timeout: the streak starts again; the score is never taken away.
  void miss() => streak = 0;
}
