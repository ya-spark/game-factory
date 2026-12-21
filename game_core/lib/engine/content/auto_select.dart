/// Auto select and the difficulty pass rule (owner, 19 Dec 2026; docs/queue/progression-design.md in game-studio).
///
/// Pure Dart: no Flutter, Flame or browser imports. The container (the web shell) keeps one [AutoProgress] per
/// player, feeds it every answer and asks [AutoSelect.next] which activity and difficulty to play next.
///
/// Rules in short:
///  * An activity has three difficulties: easy, medium, hard (the `difficulty` of a question is 1, 2 or 3).
///  * A difficulty is complete when at least 8 of any 10 consecutive answers in it are right (a sliding window, so at
///    least 10 answers). A complete difficulty stays complete (no demotion).
///  * A game offers a difficulty of an activity only with at least [kDifficultyMinQuestions] questions in it; an
///    activity with fewer in easy is not offered at all (easy is where it starts).
///  * Auto select starts at the first activity (in activity order) whose easy is not complete, moves on when it is,
///    and when every activity is done at easy it circles back through them at medium, then at hard.
///  * A difficulty BELOW a completed one is no longer needed (owner, 21 Dec 2026: "if higher difficulty is cleared, the
///    lower difficulty greys out as it is not needed anymore"): it counts as settled, Auto select never sends the
///    player back to it and the marks show it grey ([ActivityProgress.covered]).
///  * A difficulty the player fixed in the selector is honoured: only it is walked, never easy first.
library;

import 'dart:convert';

/// The three difficulties, in the order they open.
enum Difficulty {
  easy,
  medium,
  hard;

  /// The `difficulty` number a question carries (1, 2 or 3).
  int get itemValue => index + 1;

  /// The word a player sees.
  String get label => name;

  /// The difficulty of a question's `difficulty` number, or null for a value outside 1..3.
  static Difficulty? fromItem(int value) =>
      value >= 1 && value <= 3 ? Difficulty.values[value - 1] : null;
}

/// What the player chose in the difficulty selector (owner, 19 Dec 2026): Auto select lets the game pick the difficulty
/// (easy first, then medium, then hard); easy, medium or hard fixes it for every activity until it is changed.
enum DifficultyMode {
  auto,
  easy,
  medium,
  hard;

  /// The fixed difficulty, or null for [auto].
  Difficulty? get fixed => switch (this) {
    DifficultyMode.auto => null,
    DifficultyMode.easy => Difficulty.easy,
    DifficultyMode.medium => Difficulty.medium,
    DifficultyMode.hard => Difficulty.hard,
  };

  /// The word the selector shows.
  String get label => this == DifficultyMode.auto ? 'Auto select' : name;

  /// The mode saved as [name]; anything else is [auto].
  static DifficultyMode parse(String? raw) {
    for (final m in values) {
      if (m.name == raw) return m;
    }
    return DifficultyMode.auto;
  }
}

/// Fewest questions a difficulty needs before a game offers it.
const int kDifficultyMinQuestions = 20;

/// The window the pass rule looks at, and how many right answers it needs.
const int kPassWindow = 10;
const int kPassNeeded = 8;

/// What one player did in one difficulty of one activity: the last [kPassWindow] answers and whether it is complete.
class DifficultyRecord {
  const DifficultyRecord({
    this.recent = const [],
    this.complete = false,
    this.answered = 0,
    this.struggling = false,
  });

  /// Oldest first, at most [kPassWindow] entries; true = right.
  final List<bool> recent;
  final bool complete;

  /// Every answer given in this difficulty (a complete one stops counting).
  final int answered;

  /// The student could not pass this difficulty after real effort (the struggle rule in `struggle.dart`), so the game
  /// moved on and will come back to it later. Shown apart from the green completed marks; cleared by a pass.
  final bool struggling;

  /// The same record marked (or unmarked) as struggling. A complete record is never struggling.
  DifficultyRecord withStruggling(bool value) => DifficultyRecord(
    recent: recent,
    complete: complete,
    answered: answered,
    struggling: value && !complete,
  );

  int get rightInWindow => recent.where((r) => r).length;

  /// Attempted but not yet passed.
  bool get started => answered > 0 && !complete;

  /// The record after one more answer. A complete record is returned unchanged (it never moves back).
  DifficultyRecord answer(bool correct) {
    if (complete) return this;
    final next = [...recent, correct];
    if (next.length > kPassWindow) {
      next.removeRange(0, next.length - kPassWindow);
    }
    final passed =
        next.length >= kPassWindow &&
        next.where((r) => r).length >= kPassNeeded;
    return DifficultyRecord(
      recent: next,
      complete: passed,
      answered: answered + 1,
      struggling: struggling && !passed,
    );
  }

  /// "1011011110" plus flags; see [AutoProgress.encode].
  Map<String, Object> toJson() => {
    'r': recent.map((r) => r ? '1' : '0').join(),
    if (complete) 'c': true,
    if (struggling && !complete) 's': true,
    'n': answered,
  };

  static DifficultyRecord fromJson(Object? j) {
    if (j is! Map) return const DifficultyRecord();
    final r = j['r'];
    final recent = <bool>[
      if (r is String)
        for (final ch in r.split('').take(kPassWindow))
          if (ch == '1' || ch == '0') ch == '1',
    ];
    final n = j['n'];
    final done = j['c'] == true;
    return DifficultyRecord(
      recent: recent,
      complete: done,
      answered: n is int && n >= 0 ? n : recent.length,
      struggling: j['s'] == true && !done,
    );
  }
}

/// The three records of one activity.
class ActivityProgress {
  const ActivityProgress({
    this.easy = const DifficultyRecord(),
    this.medium = const DifficultyRecord(),
    this.hard = const DifficultyRecord(),
  });
  final DifficultyRecord easy;
  final DifficultyRecord medium;
  final DifficultyRecord hard;

  DifficultyRecord of(Difficulty d) => switch (d) {
    Difficulty.easy => easy,
    Difficulty.medium => medium,
    Difficulty.hard => hard,
  };

  /// Complete when all three difficulties are.
  bool get complete => easy.complete && medium.complete && hard.complete;

  /// Difficulties passed so far (0 to 3).
  int get passed => Difficulty.values.where((d) => of(d).complete).length;

  /// Attempted something and not complete yet.
  bool get started =>
      !complete && Difficulty.values.any((d) => of(d).answered > 0);

  ActivityProgress answer(Difficulty d, bool correct) =>
      _with(d, of(d).answer(correct));

  /// Marks (or unmarks) one difficulty as struggling.
  ActivityProgress markStruggling(Difficulty d, bool value) =>
      _with(d, of(d).withStruggling(value));

  /// True when [d] is not complete but a HARDER difficulty of this activity is: it is no longer needed (shown grey).
  bool covered(Difficulty d) =>
      !of(d).complete &&
      Difficulty.values.skip(d.index + 1).any((h) => of(h).complete);

  /// Nothing left to do in [d]: complete, or [covered] by a harder one.
  bool settled(Difficulty d) => of(d).complete || covered(d);

  /// Any difficulty is marked struggling.
  bool get struggling => Difficulty.values.any((d) => of(d).struggling);

  ActivityProgress _with(Difficulty d, DifficultyRecord r) => ActivityProgress(
    easy: d == Difficulty.easy ? r : easy,
    medium: d == Difficulty.medium ? r : medium,
    hard: d == Difficulty.hard ? r : hard,
  );
}

/// The progress of one player, by activity key (any stable string, for example `maths/7/act_0001`).
class AutoProgress {
  const AutoProgress([this.byActivity = const {}]);
  final Map<String, ActivityProgress> byActivity;

  ActivityProgress of(String key) =>
      byActivity[key] ?? const ActivityProgress();

  AutoProgress answer(String key, Difficulty d, bool correct) =>
      AutoProgress({...byActivity, key: of(key).answer(d, correct)});

  /// Marks [d] of activity [key] as struggling (the game moved on after real effort and will retry it later).
  AutoProgress markStruggling(String key, Difficulty d) =>
      AutoProgress({...byActivity, key: of(key).markStruggling(d, true)});

  /// True when [d] of [key] is marked struggling.
  bool isStruggling(String key, Difficulty d) => of(key).of(d).struggling;

  static const int version = 1;

  /// `{"v":1,"a":{"maths/7/act_0001":{"e":{"r":"1011","n":4},"m":{...},"h":{...}}}}`. An empty activity is left out.
  String encode() => jsonEncode({
    'v': version,
    'a': {
      for (final e in byActivity.entries)
        if (e.value.easy.answered +
                e.value.medium.answered +
                e.value.hard.answered >
            0)
          e.key: {
            if (e.value.easy.answered > 0) 'e': e.value.easy.toJson(),
            if (e.value.medium.answered > 0) 'm': e.value.medium.toJson(),
            if (e.value.hard.answered > 0) 'h': e.value.hard.toJson(),
          },
    },
  });

  /// Tolerant: bad JSON, a wrong version or odd values give an empty progress, never an error.
  factory AutoProgress.parse(String? raw) {
    if (raw == null || raw.isEmpty) return const AutoProgress();
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['v'] != version || j['a'] is! Map) {
        return const AutoProgress();
      }
      final out = <String, ActivityProgress>{};
      (j['a'] as Map).forEach((k, v) {
        if (k is! String || v is! Map) return;
        out[k] = ActivityProgress(
          easy: DifficultyRecord.fromJson(v['e']),
          medium: DifficultyRecord.fromJson(v['m']),
          hard: DifficultyRecord.fromJson(v['h']),
        );
      });
      return AutoProgress(out);
    } on Object {
      return const AutoProgress();
    }
  }
}

/// One activity as Auto select sees it: its key and how many questions it has in each difficulty (for the game
/// being played, so the count is of questions that game accepts).
class ActivityOffer {
  const ActivityOffer(
    this.key, {
    required this.easy,
    required this.medium,
    required this.hard,
  });
  final String key;
  final int easy;
  final int medium;
  final int hard;

  int count(Difficulty d) => switch (d) {
    Difficulty.easy => easy,
    Difficulty.medium => medium,
    Difficulty.hard => hard,
  };

  /// Offered when it has [kDifficultyMinQuestions] or more in that difficulty, and (for any difficulty) in easy too.
  bool offers(Difficulty d) =>
      count(Difficulty.easy) >= kDifficultyMinQuestions &&
      count(d) >= kDifficultyMinQuestions;
}

/// What to play next.
class AutoStep {
  const AutoStep(this.activityKey, this.difficulty);
  final String activityKey;
  final Difficulty difficulty;

  @override
  bool operator ==(Object other) =>
      other is AutoStep &&
      other.activityKey == activityKey &&
      other.difficulty == difficulty;

  @override
  int get hashCode => Object.hash(activityKey, difficulty);

  @override
  String toString() => 'AutoStep($activityKey, ${difficulty.name})';
}

abstract final class AutoSelect {
  /// Whether [d] of [offer] is open to play: offered, and the difficulty below it (when offered) is complete.
  static bool isOpen(ActivityOffer offer, ActivityProgress p, Difficulty d) {
    if (!offer.offers(d)) return false;
    if (d == Difficulty.easy) return true;
    final below = Difficulty.values[d.index - 1];
    return !offer.offers(below) || p.settled(below);
  }

  /// The next activity and difficulty, or null when nothing is left (every offered difficulty is complete, or
  /// nothing is offered). [activities] are in activity order. The circle: the first activity whose easy is not
  /// complete; when all easy are complete, the first whose medium is not; then hard.
  ///
  /// [only] fixes the difficulty (the player hard-set it): only that difficulty is walked, in activity order, and a
  /// harder one is open without passing the one below (the player asked for it). Null: the circle above.
  ///
  /// A difficulty below a completed one is settled ([ActivityProgress.covered]): it is never offered again.
  ///
  /// A step marked struggling is passed over until nothing else is left, then it is offered again (the retry).
  /// [exclude] leaves out whole activities (the one the student just gave up on).
  static AutoStep? next(
    List<ActivityOffer> activities,
    AutoProgress progress, {
    Difficulty? only,
    Set<String> exclude = const {},
  }) {
    // Struggling steps wait: the circle first plays everything else, then comes back to them (owner, 19 Dec 2026).
    for (final retry in const [false, true]) {
      for (final d in only == null ? Difficulty.values : [only]) {
        for (final a in activities) {
          if (exclude.contains(a.key)) continue;
          final p = progress.of(a.key);
          final open = only == null ? isOpen(a, p, d) : a.offers(d);
          if (!open || p.settled(d)) continue;
          if (!retry && p.of(d).struggling) continue;
          return AutoStep(a.key, d);
        }
      }
    }
    return null;
  }

  /// The difficulty to play for a hand-picked activity: [fixed] when the player hard-set one (null when the offer
  /// does not have it), else the lowest offered difficulty not yet settled (easy first; one below a completed harder
  /// difficulty is skipped); when all offered ones are settled, the highest offered (practice). Null when [offer]
  /// offers nothing.
  static Difficulty? currentDifficulty(
    ActivityOffer offer,
    ActivityProgress p, {
    Difficulty? fixed,
  }) {
    if (fixed != null) return offer.offers(fixed) ? fixed : null;
    Difficulty? last;
    for (final d in Difficulty.values) {
      if (!offer.offers(d)) continue;
      last = d;
      if (!p.settled(d)) return d;
    }
    return last;
  }

  /// True when [only] (or any difficulty, when null) has nothing left to play in [activities].
  static bool finished(
    List<ActivityOffer> activities,
    AutoProgress progress, {
    Difficulty? only,
  }) =>
      !nothingOffered(activities) &&
      next(activities, progress, only: only) == null;

  /// True when no activity is offered at all (Auto select has nothing to run in this year or game).
  static bool nothingOffered(List<ActivityOffer> activities) =>
      !activities.any((a) => a.offers(Difficulty.easy));

  /// Per difficulty: how many of the offered activities are settled in it (complete, or below a completed harder
  /// difficulty), and how many are offered.
  static ({int done, int total}) tally(
    List<ActivityOffer> activities,
    AutoProgress progress,
    Difficulty d,
  ) {
    var done = 0, total = 0;
    for (final a in activities) {
      if (!a.offers(d)) continue;
      total++;
      if (progress.of(a.key).settled(d)) done++;
    }
    return (done: done, total: total);
  }
}
