/// What the web container offers after a round (B-20 point 5, owner 2026-12-16): a "Next game", a "Play again", and a
/// place to keep the stars. A game never imports web code: it reads [RoundFlowScope] (null in the apps and in tests, so
/// nothing changes there) and draws the shared [RoundResults].
library;

import 'package:flutter/widgets.dart';

import '../../engine/content/next_topic.dart';

/// The container side of the results screen. The web shell implements it (it knows the games list, the child's year
/// and where the browser keeps the stars); a game only asks.
abstract class RoundFlow extends ChangeNotifier {
  /// Title of the game "Next game" opens, or null while none is known (the button is then left out).
  String? get nextGameTitle;

  /// True when the container can start another round of this same game ("Play again") by itself. A game that restarts
  /// in place passes its own `onAgain` to [RoundResults] instead.
  bool get canPlayAgain;

  /// Opens the next game, for the child's year.
  void playNext();

  /// The next-topic proposal of a round in which a difficulty was just passed (owner, 19 Dec 2026): the next
  /// topic of this game, or when the game is done, the next topic in another game or Learn. Null when nothing was
  /// passed or the container has no topics (the puzzle games, the apps): the results then offer [nextGameTitle].
  NextTopicProposal? get proposal => null;

  /// The countdown of the proposal ran out, or "Go now": the container starts the proposed topic.
  void proposalGo() {}

  /// "Stop" on the proposal: the container keeps the player here (it does not go on by itself).
  void proposalStop() {}

  /// The results screen drew the proposal (once per round): the container then knows the player saw it and does not
  /// show its own next-topic screen when they leave the results.
  void proposalShown() {}

  /// True when this round was started by the next-topic countdown (or "Go now"): the game then skips its own intro
  /// ("Start") and begins at once, so that with no action the countdown really leads to the next round (owner,
  /// 19 Dec 2026). A game calls [startAtOnceIfAsked] once when it appears.
  bool get startAtOnce => false;

  /// The results screen left the screen (a new round, or the player left): a container may then hide what it shows
  /// only between rounds.
  void resultsClosed() {}

  /// Starts another round of this game.
  void playAgain();

  /// Keeps the result of a finished round ([stars] 1 to 3, [score] when the game has one) and returns the streak line
  /// to show ("3 days in a row"), or null. Called once per results screen.
  String? recordRound({required String gameId, required int stars, int? score});
}

/// Provides the container's [RoundFlow] to the games below it.
class RoundFlowScope extends InheritedWidget {
  const RoundFlowScope({super.key, required this.flow, required super.child});
  final RoundFlow flow;

  /// The flow above [context], or null (apps, tests): the game then keeps its own results.
  static RoundFlow? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RoundFlowScope>()?.flow;

  @override
  bool updateShouldNotify(RoundFlowScope old) => old.flow != flow;
}

/// Stars (1 to 3) for a round of questions: 3 from 90 percent right, 2 from 60 percent, otherwise 1 (finishing earns one).
int roundStars({required int correct, required int total}) {
  if (total <= 0) return 1;
  final f = correct / total;
  if (f >= 0.9) return 3;
  if (f >= 0.6) return 2;
  return 1;
}

/// Turns a game's own star count (0 to 3, from its thresholds) into the 1 to 3 the web shows: a finished round never shows none.
int atLeastOneStar(int stars) => stars < 1 ? 1 : (stars > 3 ? 3 : stars);

/// A game with an intro ("Start") calls this once, from `didChangeDependencies`: when the container started the round
/// from the next-topic countdown ([RoundFlow.startAtOnce]) and [canStart] still says the intro is on screen, [start]
/// runs after the first frame, as if the player had pressed Start. Nothing happens in the apps or in tests (no flow).
void startAtOnceIfAsked(
  BuildContext context,
  bool Function() canStart,
  VoidCallback start,
) {
  final flow = RoundFlowScope.maybeOf(context);
  if (flow == null || !flow.startAtOnce) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted && canStart()) start();
  });
}
