/// The struggle ladder (owner, 19 Dec 2026): when a student keeps playing one activity at one difficulty and is still
/// well short of a pass, the game first offers the next lower difficulty (hard to medium to easy); when even easy is
/// not passed after the same effort it moves to a different activity and marks the one it left as struggling (kept in
/// [AutoProgress], retried later in the Auto select circle). Every step is announced by a short, kind toast.
///
/// Pure Dart: no Flutter, no browser imports. One copy for every game (SH1): a game only reports its answers (through
/// the container), the container owns a [StruggleLadder] per run and does what the returned [StruggleAction] says.
library;

import 'auto_select.dart';

/// Answers at one difficulty, in one run, before the game judges whether the student is struggling ("about 20
/// questions": the same size as the 20 questions a difficulty holds).
const int kStruggleAfter = 20;

/// At the check, a student with this many right in the last [kPassWindow] is "close": no change, the next check
/// comes [kPassWindow] answers later. Below it the student is well short of the pass (8 of 10).
const int kStruggleClose = 6;

/// What the ladder asks the container to do after an answer.
enum StruggleKind {
  /// Nothing yet.
  none,

  /// Offer (or go to) the next lower difficulty, [StruggleAction.to].
  lower,

  /// Even easy is not passed: mark the activity struggling and move to a different activity.
  giveUp,
}

class StruggleAction {
  const StruggleAction(this.kind, [this.to]);
  final StruggleKind kind;

  /// The lower difficulty, for [StruggleKind.lower].
  final Difficulty? to;

  static const none = StruggleAction(StruggleKind.none);

  bool get isNone => kind == StruggleKind.none;

  @override
  String toString() => 'StruggleAction($kind, $to)';
}

/// Follows one run on one activity: the answers at the current difficulty since it began.
class StruggleLadder {
  StruggleLadder(this.difficulty);

  /// The difficulty being played now.
  Difficulty difficulty;

  DifficultyRecord _run = const DifficultyRecord();
  int _nextCheck = kStruggleAfter;

  /// Answers given at the current difficulty in this run.
  int get answered => _run.answered;

  /// Right answers among the last [kPassWindow] at the current difficulty in this run.
  int get rightInWindow => _run.rightInWindow;

  /// Records one answer and says what to do. A pass ends the question: [StruggleAction.none].
  StruggleAction answer(bool correct) {
    _run = _run.answer(correct);
    if (_run.complete) return StruggleAction.none;
    if (_run.answered < _nextCheck) return StruggleAction.none;
    if (_run.rightInWindow >= kStruggleClose) {
      _nextCheck =
          _run.answered +
          kPassWindow; // close: ten more answers, then look again
      return StruggleAction.none;
    }
    if (difficulty.index > 0) {
      return StruggleAction(
        StruggleKind.lower,
        Difficulty.values[difficulty.index - 1],
      );
    }
    return const StruggleAction(StruggleKind.giveUp);
  }

  /// The container moved to [d] (lower): a fresh count there.
  void moveTo(Difficulty d) {
    difficulty = d;
    restart();
  }

  /// A fresh count at the same difficulty (the container moved to a new activity, or the student kept going).
  void restart() {
    _run = const DifficultyRecord();
    _nextCheck = kStruggleAfter;
  }

  /// The student kept the difficulty (hard-set, or declined the offer): ask again after [kStruggleAfter] more answers.
  void snooze() {
    _nextCheck = _run.answered + kStruggleAfter;
  }
}

/// The words of the toasts (plain and kind, never scolding). One place, so every game says the same.
abstract final class StruggleWords {
  /// The game lowered the difficulty by itself (the game picks the difficulty).
  static String lowered(Difficulty to) => to == Difficulty.easy
      ? "Let's try a bit easier"
      : "Let's try a bit easier: ${to.label}";

  /// The student set the difficulty: offered, not forced.
  static String offerLower(Difficulty to) =>
      'Would an easier set help? Try ${to.label}';

  /// The action button of [offerLower].
  static String offerLowerAction(Difficulty to) => 'Go to ${to.label}';

  /// Auto select moved to a new activity and marked the old one.
  static const String comeBackLater =
      "Let's come back to this later and try a new topic";

  /// Not in Auto select (a chosen topic): marked, but the student stays.
  static const String marked =
      "This one is tricky. We'll save it to come back to";
}
