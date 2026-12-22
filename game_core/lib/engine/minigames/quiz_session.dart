/// One round of any minigame: items from the selector, answers recorded per child, stars and
/// capped coins awarded the same way for every game. Pure Dart.
library;

import 'dart:math';

import '../content/mastery.dart';
import '../content/models.dart';
import '../content/progress.dart';
import '../rewards/rewards.dart';

/// What one answer earned.
class AnswerResult {
  const AnswerResult({
    required this.correct,
    required this.firstPass,
    required this.stars,
    required this.coins,
    required this.topicCompleted,
    required this.explanation,
    this.item,
    this.chosen,
    this.shown,
    this.expected,
    this.hinted = false,
    this.timedOut = false,
    this.timeMs,
  });
  final bool correct;

  /// The question that was answered (null when built by hand, as older games do for their own feedback).
  final PoolItem? item;

  /// What the child picked or typed, as text, when the game reports it (null: the game does not say).
  final String? chosen;

  /// The question as the game showed it, when it differs from the item's prompt (Judge bot shows a claim).
  final String? shown;

  /// The right answer as the game showed it, when it differs from the item's own answer (Judge bot: True or False).
  final String? expected;
  final bool hinted;
  final bool timedOut;

  /// Milliseconds from when the question was shown (the game's [QuizSession.markShown], else the previous answer or
  /// the start of the round) to the answer. Null when built by hand.
  final int? timeMs;

  /// The first time this child passed this item.
  final bool firstPass;
  final int stars;

  /// Coins to add to the wallet (already cut to the weekly cap).
  final int coins;
  final bool topicCompleted;
  final String explanation;
}

/// A round's summary.
class SessionReport {
  const SessionReport({
    required this.answered,
    required this.correct,
    required this.stars,
    required this.coins,
  });
  final int answered;
  final int correct;
  final int stars;
  final int coins;
}

/// More questions for an endless run: [count] items, none whose id is in [avoid] (the last questions asked).
/// Returns fewer (or none) when the pool has no more.
typedef SessionRefill = List<PoolItem> Function(int count, Set<String> avoid);

/// How many of the last questions a refill never repeats (the window of the pass rule).
const int kNoRepeatWindow = 10;

class QuizSession {
  QuizSession({
    required List<PoolItem> items,
    required this.progress,
    required Iterable<LoadedPack> packs,
    required this.rewardsConfig,
    required this.today,
    this.streakDays = 0,
    this.gameId,
    this.rules = SkillRules.ranger,
    this.refill,
  }) : items = List<PoolItem>.of(items),
       _topicSizes = _sizes(packs),
       _shownAt = clock();

  /// The clock for answer times (tests replace it).
  static DateTime Function() clock = DateTime.now;

  /// Starts a round, or returns null when fewer than [minPool] matching items are open.
  /// Exam-only items ([isExamOnly]) are left out unless [examItems] is true (pass the game's
  /// `MiniGame.examItems`).
  static QuizSession? start({
    required List<PoolItem> open,
    required ChildProgress progress,
    required Iterable<LoadedPack> packs,
    required RewardsConfig rewardsConfig,
    required String subject,
    required int year,
    required int today,
    required Random random,
    Set<ItemType>? types,
    bool Function(PoolItem item)? accepts,
    String? skillKey,
    SkillRules? rules,
    String? topic,
    int count = 10,
    int minPool = 4,
    int streakDays = 0,
    String? gameId,
    bool examItems = false,
  }) {
    final matching = [
      for (final p in open)
        if (p.subject == subject &&
            p.year == year &&
            (examItems || !isExamOnly(p.item)) &&
            (topic == null || p.topic == topic) &&
            (types == null || types.contains(p.item.type)) &&
            (accepts == null || accepts(p)) &&
            (skillKey == null || p.skillKey == skillKey))
          p,
    ];
    if (matching.length < minPool) return null;
    final picked = ItemSelector.select(
      open: matching,
      subject: subject,
      year: year,
      topic: topic,
      count: count,
      random: random,
      recent: progress.recent,
    );
    return QuizSession(
      items: picked,
      progress: progress,
      packs: packs,
      rewardsConfig: rewardsConfig,
      today: today,
      streakDays: streakDays,
      gameId: gameId,
      rules: rules ?? SkillRules.forYear(year),
    );
  }

  /// The advance rule of the app, used for skill evidence.
  final SkillRules rules;

  /// The minigame being played, for its per-game stats.
  final String? gameId;

  /// The questions of the round; grows when the run is endless (see [extend]).
  final List<PoolItem> items;

  /// Set by a container that wants the run to go on until the student passes (owner, 19 Dec 2026): [extend] asks it
  /// for more questions, never repeating one of the last [kNoRepeatWindow]. Null: the round is exactly [items].
  /// Settable so the container can point it at a new difficulty or activity mid-run.
  SessionRefill? refill;

  /// Counts how often the container moved the run (see [replaceQueue]); a game that keeps a window of the last answers
  /// starts it afresh when this changes.
  int queueEpoch = 0;

  /// True when the container can supply more questions.
  bool get endless => refill != null;

  /// Drops the questions not asked yet and asks the refill for new ones: the container moved the run to another
  /// difficulty or activity (the struggle ladder). Returns how many questions are queued now.
  int replaceQueue({int count = kNoRepeatWindow}) {
    queueEpoch++;
    if (_index < items.length) items.removeRange(_index, items.length);
    return extend(count: count);
  }

  /// Adds up to [count] more questions when the round is endless. Returns how many were added (0: none to add, or
  /// the round is not endless).
  int extend({int count = kNoRepeatWindow}) {
    final r = refill;
    if (r == null) return 0;
    final from = _index - kNoRepeatWindow < 0 ? 0 : _index - kNoRepeatWindow;
    // Oldest first, each id at its LATEST place (a small pool meets the same id twice), so a draw that has to let the old
    // ones go keeps the newest out and never repeats a question straight away.
    final avoid = <String>{};
    void note(String id) {
      avoid.remove(id);
      avoid.add(id);
    }

    for (final p in items.sublist(from, _index.clamp(0, items.length))) {
      note(p.id);
    }
    // Questions already queued but not asked yet are not repeated either.
    for (var i = _index; i < items.length; i++) {
      note(items[i].id);
    }
    final more = r(count, avoid);
    items.addAll(more);
    return more.length;
  }

  final RewardsConfig rewardsConfig;

  /// Local day number, for the daily and weekly goals.
  final int today;
  final int streakDays;
  final Map<String, int> _topicSizes;

  /// The child's progress including every answer so far. Save it after each answer.
  ChildProgress progress;

  int _index = 0;

  /// When the current question was shown: set by [markShown], else at the previous answer or the start of the round.
  DateTime _shownAt;

  /// A game calls this when it puts the current question on screen, so the answer time starts there (optional).
  void markShown() => _shownAt = clock();
  int _answered = 0;
  int _correct = 0;
  int _stars = 0;
  int _coins = 0;

  static Map<String, int> _sizes(Iterable<LoadedPack> packs) {
    final m = <String, int>{};
    for (final lp in packs) {
      final p = lp.pack;
      for (final it in p.items) {
        final k = topicKey(p.subject, p.year, it.topicOr(p.topic) ?? p.topic);
        m[k] = (m[k] ?? 0) + 1;
      }
    }
    return m;
  }

  int get index => _index;
  int get total => items.length;
  bool get finished => _index >= items.length;
  PoolItem? get current => finished ? null : items[_index];

  /// Records the answer to the current item and moves on. Throws when [finished].
  /// [truth] is whether the child really knew the answer, when the game scores something else
  /// (a younger level that never loses a round): skill evidence uses it, never the game's score.
  /// [skillEvidence] false adds no skill evidence for this answer (light-evidence games).
  /// [chosen], [shown] and [expected] are optional text for the student report (what was picked, the question and the
  /// right answer as the game showed them); they change nothing in the scoring.
  AnswerResult answer({
    required bool correct,
    bool? truth,
    bool hinted = false,
    bool timedOut = false,
    bool skillEvidence = true,
    String? chosen,
    String? shown,
    String? expected,
  }) {
    final p = current;
    if (p == null) throw StateError('The round is finished');
    final now = clock();
    final ms = now.difference(_shownAt).inMilliseconds;
    _shownAt = now;
    final firstPass = correct && !(progress.items[p.id]?.passed ?? false);
    final tk0 = topicKey(p.subject, p.year, p.topic);
    final newTopic = !progress.topics.containsKey(tk0);
    final earlier = progress.items[p.id];
    final revised =
        correct &&
        earlier != null &&
        (!earlier.lastCorrect || earlier.isDue(today));
    var next = progress.record(
      p,
      correct: correct,
      gameId: gameId,
      day: today,
      rules: rules,
      hinted: hinted,
      timedOut: timedOut,
    );
    if (truth != null && truth != correct) {
      // The item record and topic counts follow what the game scored, as before; the skill
      // evidence follows what the child really knew.
      next = next.copyWith(
        skills: progress
            .record(
              p,
              correct: truth,
              gameId: gameId,
              day: today,
              rules: rules,
              hinted: hinted,
              timedOut: timedOut,
            )
            .skills,
      );
    }
    // A game with light evidence (Judge bot: two choices) records the item as usual but adds no
    // skill evidence for this answer.
    if (!skillEvidence) next = next.copyWith(skills: progress.skills);
    var stars = 0;
    var coins = 0;
    var topicDone = false;
    if (firstPass) {
      final tk = topicKey(p.subject, p.year, p.topic);
      final size = _topicSizes[tk] ?? 0;
      topicDone = size > 0 && (next.topics[tk]?.passed ?? 0) >= size;
      final g = RewardsEngine.onFirstPass(
        next.rewards,
        rewardsConfig,
        day: today,
        topicKey: tk,
        topicDone: topicDone,
        streakDays: streakDays,
      );
      next = next.copyWith(rewards: g.state);
      stars = g.stars;
      coins = g.coins;
    }
    final c = RewardsEngine.onAnswer(
      next.rewards,
      rewardsConfig,
      day: today,
      newTopic: newTopic,
      revised: revised,
    );
    next = next.copyWith(rewards: c.state);
    coins += c.coins;
    progress = next;
    _index++;
    _answered++;
    if (correct) _correct++;
    _stars += stars;
    _coins += coins;
    return AnswerResult(
      correct: correct,
      firstPass: firstPass,
      stars: stars,
      coins: coins,
      topicCompleted: topicDone,
      explanation: p.item.explanation,
      item: p,
      chosen: chosen,
      shown: shown,
      expected: expected,
      hinted: hinted,
      timedOut: timedOut,
      timeMs: ms < 0 ? 0 : ms,
    );
  }

  SessionReport get report => SessionReport(
    answered: _answered,
    correct: _correct,
    stars: _stars,
    coins: _coins,
  );
}
