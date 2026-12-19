/// What to propose after a round that was passed (owner, 19 Dec 2026): the NEXT ACTIVITY (topic) in the same game
/// when the game can run one, and only when it cannot, an activity in another game. One rule for every web game
/// (SH1): a game never decides this itself, it only reports `correct` and `total` to the shared results screen
/// (`RoundResults`), and the container (the web shell) answers with a [NextUp] through `RoundFlow.nextUp`.
///
/// Pure Dart: no Flutter, no browser imports. The container supplies the facts (the activities in activity order,
/// which are done, which game can run which activity); this file only holds the rule, so it is testable on the VM.
library;

/// Most right answers in a round that still counts as not passed: 8 of 10 passes (owner, 19 Dec 2026). A round
/// of other lengths passes on the same share (80 percent) once at least [kRoundPassMinAnswered] were answered.
const int kRoundPassNeeded = 8;
const int kRoundPassOf = 10;
const int kRoundPassMinAnswered = 5;

/// True when a round counts as passed: at least 8 right in 10 (the same share for a round of another length, from
/// 5 answered, so a round cut short by hearts does not pass by luck).
bool roundPassed({required int correct, required int total}) =>
    total >= kRoundPassMinAnswered &&
    correct * kRoundPassOf >= total * kRoundPassNeeded;

/// An activity (topic) as the rule needs it: a stable key and the name the player sees.
class NextUpActivity {
  const NextUpActivity(this.key, this.title);
  final String key;
  final String title;
}

/// A game that could take the player on: its id and the title the player sees.
class NextUpGame {
  const NextUpGame(this.id, this.title);
  final String id;
  final String title;
}

/// The proposal: [activity] in [game]. [sameGame] is true when the player stays in the game they are playing.
class NextUp {
  const NextUp({
    required this.activity,
    required this.game,
    required this.sameGame,
  });
  final NextUpActivity activity;
  final NextUpGame game;
  final bool sameGame;

  @override
  String toString() =>
      'NextUp(${activity.key} in ${game.id}, sameGame: $sameGame)';
}

/// Proposes what comes after a passed round of [current] in [game].
///
/// 1. The next activity in [order] (after [current], wrapping, never [current] itself) that is not [done] and that
///    [game] can run (`canRun(game.id, activity.key)`): the player stays in the same game.
/// 2. Only when there is none: the first such activity (same order) that some other game of [others] can run, with
///    the first of [others] that can run it. The player then moves to that game.
/// 3. Null when nothing is left (every other activity is done, or nothing can run them).
///
/// [order] is the activities of the player's year in activity order (the Order column of the hierarchy, the key
/// order of topics.yaml). [current] is not in [order] when the round was a mixed one; then the search starts at the top.
NextUp? proposeNextUp({
  required NextUpGame game,
  required NextUpActivity? current,
  required List<NextUpActivity> order,
  required bool Function(String activityKey) done,
  required bool Function(String gameId, String activityKey) canRun,
  Iterable<NextUpGame> others = const [],
}) {
  final start = current == null
      ? -1
      : order.indexWhere((a) => a.key == current.key);
  final candidates = <NextUpActivity>[
    for (var n = 1; n <= order.length; n++)
      if (order[(start + n) % order.length].key != current?.key &&
          !done(order[(start + n) % order.length].key))
        order[(start + n) % order.length],
  ];
  for (final a in candidates) {
    if (canRun(game.id, a.key)) {
      return NextUp(activity: a, game: game, sameGame: true);
    }
  }
  for (final a in candidates) {
    for (final g in others) {
      if (g.id != game.id && canRun(g.id, a.key)) {
        return NextUp(activity: a, game: g, sameGame: false);
      }
    }
  }
  return null;
}
