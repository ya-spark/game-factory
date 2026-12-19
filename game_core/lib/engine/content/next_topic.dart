/// What to propose after a passed difficulty, tied to the game being played (owner, 19 Dec 2026;
/// docs/queue/auto-select-per-game.md in game-studio). One rule for every game (SH1): a game only reports its answers,
/// the container keeps the [AutoProgress] and asks [planNextTopic].
///
///  * The proposal stays in the game: the next activity this game supports (its [ActivityOffer]s), in activity order,
///    easy for all first, then medium, then hard (or only the hard-set difficulty).
///  * When the game has no activity left at the difficulty it STAYS and moves up (that is the circle of
///    [AutoSelect.next]). When it has nothing left at all, [NextTopicProposal.gameDone] is true (the screen says "you
///    have done all the excitement in this game") and the proposal moves to another game, Learn last.
///  * Progress is keyed by activity and difficulty, never by game: a difficulty passed in one game counts in all.
///
/// Pure Dart: no Flutter, no browser imports.
library;

import 'auto_select.dart';

/// One game as the rule sees it: its id, the title the player sees and the activities it supports in activity
/// order, each with the number of questions this game accepts per difficulty.
class GameOffers {
  const GameOffers(this.gameId, this.title, this.offers);
  final String gameId;
  final String title;
  final List<ActivityOffer> offers;
}

/// What the next-topic screen shows and does.
class NextTopicProposal {
  const NextTopicProposal({
    this.step,
    this.activityTitle,
    this.gameId,
    this.gameTitle,
    this.sameGame = true,
    this.gameDone = false,
    this.passed,
    this.passedTitle,
  });

  /// The activity and difficulty to play next, or null when nothing is left anywhere.
  final AutoStep? step;
  final String? activityTitle;

  /// The game that plays it (the current game, or another one when this game is done).
  final String? gameId;
  final String? gameTitle;
  final bool sameGame;

  /// Everything the current game supports is done (at the difficulty in force): "you have done all the excitement
  /// in this game".
  final bool gameDone;

  /// The difficulty just passed (for the headline "Easy passed!") and the activity it was passed in.
  final Difficulty? passed;
  final String? passedTitle;

  /// True when the player has nothing left to do in any game.
  bool get everythingDone => step == null;

  NextTopicProposal withPassed(Difficulty? d, String? title) =>
      NextTopicProposal(
        step: step,
        activityTitle: activityTitle,
        gameId: gameId,
        gameTitle: gameTitle,
        sameGame: sameGame,
        gameDone: gameDone,
        passed: d,
        passedTitle: title,
      );

  @override
  String toString() =>
      'NextTopicProposal($step in $gameId, sameGame: $sameGame, gameDone: $gameDone)';
}

/// Plans what comes after a passed difficulty (or when Auto select starts).
///
/// [current] is the game being played; [others] the games the player could be moved to, in the order to try them
/// (the shell puts Learn last). [mode] is the difficulty selector: Auto select walks the circle, a fixed difficulty
/// stays on it. [titleOf] gives the name of an activity key.
NextTopicProposal planNextTopic({
  required GameOffers current,
  required AutoProgress progress,
  required String Function(String activityKey) titleOf,
  Iterable<GameOffers> others = const [],
  DifficultyMode mode = DifficultyMode.auto,
}) {
  final only = mode.fixed;
  final here = AutoSelect.next(current.offers, progress, only: only);
  if (here != null) {
    return NextTopicProposal(
      step: here,
      activityTitle: titleOf(here.activityKey),
      gameId: current.gameId,
      gameTitle: current.title,
    );
  }
  final done = !AutoSelect.nothingOffered(current.offers);
  for (final g in others) {
    if (g.gameId == current.gameId) continue;
    final s = AutoSelect.next(g.offers, progress, only: only);
    if (s != null) {
      return NextTopicProposal(
        step: s,
        activityTitle: titleOf(s.activityKey),
        gameId: g.gameId,
        gameTitle: g.title,
        sameGame: false,
        gameDone: done,
      );
    }
  }
  return NextTopicProposal(gameDone: done);
}

/// The ids of the games in [order] (other than [except]) that support [activityKey], by `supports` (game id to the
/// activity keys it can run). Drives the "Also plays this topic" row.
List<String> gamesSupporting(
  String activityKey,
  Map<String, Set<String>> supports, {
  required Iterable<String> order,
  String? except,
}) => [
  for (final id in order)
    if (id != except && (supports[id]?.contains(activityKey) ?? false)) id,
];
