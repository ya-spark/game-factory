/// Per-child progress, daily release of built-in content, which items are open, and the item
/// selector. Pure Dart; the clock (as a day number) and the `Random` are passed in.
library;

import 'dart:math';

import '../rewards/rewards.dart';
import 'mastery.dart';
import 'models.dart';
import 'skills.dart';

/// A pack ready to play: [previewOnly] is true for the free part of an extra pack.
class LoadedPack {
  const LoadedPack(this.pack, {this.previewOnly = false});
  final ContentPack pack;
  final bool previewOnly;
}

/// One item with the pack facts the selector needs.
class PoolItem {
  const PoolItem({
    required this.item,
    required this.packId,
    required this.subject,
    required this.year,
    required this.topic,
    this.skillKey,
  });
  final ContentItem item;
  final String packId;
  final String subject;
  final int year;
  final String topic;

  /// Key of the skill (rung) this item belongs to, when the app has skills.
  final String? skillKey;
  String get id => item.id;

  /// The same item with its skill looked up in [skills] (unchanged when it has none).
  PoolItem withSkill(SkillMap skills) {
    final s = skills.skillOf(subject, year, topic, item);
    return s == null
        ? this
        : PoolItem(
            item: item,
            packId: packId,
            subject: subject,
            year: year,
            topic: topic,
            skillKey: s.key,
          );
  }
}

/// `content.daily_release` in `app.config.yaml`.
class ReleaseConfig {
  const ReleaseConfig({
    this.initialPerSubject = 10,
    this.perDayPerSubject = 2,
    this.requirePassed = true,
  });
  final int initialPerSubject;
  final int perDayPerSubject;
  final bool requirePassed;
}

/// What one child has opened for one subject and year.
class ReleaseState {
  const ReleaseState({this.openIds = const {}, this.lastReleaseDay = -1});
  final Set<String> openIds;

  /// Day number (local date) of the last release; -1 before the first.
  final int lastReleaseDay;

  Map<String, Object?> toJson() => {
    'open': openIds.toList()..sort(),
    'day': lastReleaseDay,
  };
  factory ReleaseState.fromJson(Map<String, Object?> j) => ReleaseState(
    openIds: {...?(j['open'] as List?)?.cast<String>()},
    lastReleaseDay: (j['day'] as num?)?.toInt() ?? -1,
  );
}

/// Correct answers in a row that clear an item from the mistakes notebook.
const int mistakeClearStreak = 2;

/// Items in one "Today's review" round.
const int mistakeRoundSize = 10;

/// Days an answered item waits, by box (0 to 4), before it is due again.
const List<int> reviewLadder = [1, 3, 7, 21, 45];

/// The highest box.
const int reviewTopBox = 4;

/// The Home count of "Today's review" never shows more than this.
const int reviewCountCap = 20;

/// Result of one item for one child.
class ItemResult {
  const ItemResult({
    this.attempts = 0,
    this.passes = 0,
    this.lastCorrect = false,
    this.streak = 0,
    this.lastSeenDay,
    this.box = 0,
  });
  final int attempts;
  final int passes;
  final bool lastCorrect;

  /// Correct answers in a row (reset to 0 by a wrong answer). Saved as `cs`.
  final int streak;

  /// Day number (the daily-release clock) of the last answer; null in old saves. Saved as `ls`.
  final int? lastSeenDay;

  /// Spaced-review box, 0 to 4 (not the streak). A right answer moves it up one box, a wrong
  /// one drops it to 0; it moves at most once a day. Saved as `bx`.
  final int box;

  /// True when the item was answered before and `today - lastSeenDay` has reached the wait of
  /// its box ([reviewLadder]). Items with no day (old saves) are never due; a clock moved back
  /// makes nothing due.
  bool isDue(int today) =>
      lastSeenDay != null &&
      today - lastSeenDay! >= reviewLadder[box.clamp(0, reviewTopBox)];

  /// Days past the due day (negative while not yet due); null without a `lastSeenDay`.
  int? overdueDays(int today) => lastSeenDay == null
      ? null
      : today - lastSeenDay! - reviewLadder[box.clamp(0, reviewTopBox)];
  bool get passed => passes > 0;

  /// True while the item sits in the mistakes notebook: it was answered wrongly at some point
  /// and has not yet been answered right [mistakeClearStreak] times in a row since.
  bool get isMistake =>
      !lastCorrect || (attempts > passes && streak < mistakeClearStreak);

  Map<String, Object?> toJson() => {
    'a': attempts,
    'p': passes,
    'ok': lastCorrect,
    'cs': streak,
    if (lastSeenDay != null) 'ls': lastSeenDay,
    'bx': box,
  };

  /// Old saves have no `cs`: an item last answered right counts as cleared (streak at the
  /// clear level), one last answered wrong starts at 0.
  factory ItemResult.fromJson(Map<String, Object?> j) {
    final ok = j['ok'] as bool? ?? false;
    return ItemResult(
      attempts: (j['a'] as num?)?.toInt() ?? 0,
      passes: (j['p'] as num?)?.toInt() ?? 0,
      lastCorrect: ok,
      streak: (j['cs'] as num?)?.toInt() ?? (ok ? mistakeClearStreak : 0),
      lastSeenDay: (j['ls'] as num?)?.toInt(),
      box: legacyBox(j),
    );
  }

  /// The box of a saved result: `bx`, or for saves before version 6 derived from the answers:
  /// last answer wrong 0, passed 1, otherwise 0.
  static int legacyBox(Map<String, Object?> j) {
    final bx = (j['bx'] as num?)?.toInt();
    if (bx != null) return bx.clamp(0, reviewTopBox);
    final ok = j['ok'] as bool? ?? false;
    final passes = (j['p'] as num?)?.toInt() ?? 0;
    return ok && passes > 0 ? 1 : 0;
  }
}

/// Items attempted and passed (distinct items) in one topic.
class TopicResult {
  const TopicResult({
    this.attempted = 0,
    this.passed = 0,
    this.answers = 0,
    this.correct = 0,
  });
  final int attempted;
  final int passed;

  /// Every answer given in the topic, and how many were right (for accuracy).
  final int answers;
  final int correct;

  /// Correct over answers given, 0..1; null before the first answer.
  double? get accuracy => answers == 0 ? null : correct / answers;

  Map<String, Object?> toJson() => {
    'a': attempted,
    'p': passed,
    'n': answers,
    'c': correct,
  };
  factory TopicResult.fromJson(Map<String, Object?> j) => TopicResult(
    attempted: (j['a'] as num?)?.toInt() ?? 0,
    passed: (j['p'] as num?)?.toInt() ?? 0,
    answers: (j['n'] as num?)?.toInt() ?? 0,
    correct: (j['c'] as num?)?.toInt() ?? 0,
  );
}

/// What one child did with one topic's lesson. Reading a lesson earns nothing.
class LessonState {
  const LessonState({
    this.seen = 0,
    this.skipped = false,
    this.lastSection = 0,
  });

  /// The lesson version read to the end (0: not finished).
  final int seen;
  final bool skipped;
  final int lastSection;

  /// A topic opens the lesson first until it was read to the end or skipped once.
  bool get opensFirst => seen == 0 && !skipped;

  /// True when the child read an earlier version to the end and the lesson has changed since
  /// (a small "Lesson updated" dot; it never forces the lesson open again).
  bool updatedFor(int version) => seen > 0 && version > seen;

  LessonState copyWith({int? seen, bool? skipped, int? lastSection}) =>
      LessonState(
        seen: seen ?? this.seen,
        skipped: skipped ?? this.skipped,
        lastSection: lastSection ?? this.lastSection,
      );

  Map<String, Object?> toJson() => {
    'v': seen,
    if (skipped) 's': true,
    'l': lastSection,
  };
  factory LessonState.fromJson(Map<String, Object?> j) => LessonState(
    seen: (j['v'] as num?)?.toInt() ?? 0,
    skipped: j['s'] == true,
    lastSection: (j['l'] as num?)?.toInt() ?? 0,
  );
}

/// What one child did in one minigame: distinct-by-answer passes and the best score.
class GameStat {
  const GameStat({this.passed = 0, this.best = 0});
  final int passed;
  final int best;

  Map<String, Object?> toJson() => {'p': passed, 'b': best};
  factory GameStat.fromJson(Map<String, Object?> j) => GameStat(
    passed: (j['p'] as num?)?.toInt() ?? 0,
    best: (j['b'] as num?)?.toInt() ?? 0,
  );
}

/// Mastery of a topic. Rule (design/tokens.json, `mastery`): Mastered when at least 90% of the
/// items are passed and at least 80% of answers are right; Learning when under 40% are passed;
/// Getting there otherwise.
enum Mastery { learning, gettingThere, mastered }

Mastery masteryOf({
  required int passed,
  required int total,
  required int answers,
  required int correct,
}) {
  if (total <= 0) return Mastery.learning;
  final passedShare = passed / total;
  final accuracy = answers == 0 ? 0.0 : correct / answers;
  if (passedShare >= 0.9 && accuracy >= 0.8) return Mastery.mastered;
  if (passedShare < 0.4) return Mastery.learning;
  return Mastery.gettingThere;
}

String releaseKey(String subject, int year) => '$subject/$year';
String topicKey(String subject, int year, String topic) =>
    '$subject/$year/$topic';

/// Everything learned about one child.
class ChildProgress {
  const ChildProgress({
    this.items = const {},
    this.topics = const {},
    this.release = const {},
    this.recent = const [],
    this.rewards = const RewardState(),
    this.games = const {},
    this.skills = const {},
    this.lessons = const {},
  });

  /// Lesson state per topic key (`subject/year/topic`). Missing means never seen.
  final Map<String, LessonState> lessons;

  /// What this child has done on each skill, by skill key (`subject/year/id`).
  final Map<String, SkillProgress> skills;

  /// Per-minigame stats, by game id.
  final Map<String, GameStat> games;

  /// Stars and capped coins earned by this child.
  final RewardState rewards;

  final Map<String, ItemResult> items;
  final Map<String, TopicResult> topics;
  final Map<String, ReleaseState> release;

  /// Item ids seen lately, oldest first; the selector avoids them.
  final List<String> recent;

  static const int recentLimit = 40;

  Set<String> get passedIds => {
    for (final e in items.entries)
      if (e.value.passed) e.key,
  };

  /// The mistakes notebook (Study mode revise list, Practise my mistakes): items answered wrongly
  /// and not yet cleared by two correct answers in a row.
  List<String> get mistakeIds => [
    for (final e in items.entries)
      if (e.value.isMistake) e.key,
  ]..sort();

  ChildProgress copyWith({
    Map<String, ItemResult>? items,
    Map<String, TopicResult>? topics,
    Map<String, ReleaseState>? release,
    List<String>? recent,
    RewardState? rewards,
    Map<String, GameStat>? games,
    Map<String, SkillProgress>? skills,
    Map<String, LessonState>? lessons,
  }) => ChildProgress(
    lessons: lessons ?? this.lessons,
    skills: skills ?? this.skills,
    games: games ?? this.games,
    items: items ?? this.items,
    topics: topics ?? this.topics,
    release: release ?? this.release,
    recent: recent ?? this.recent,
    rewards: rewards ?? this.rewards,
  );

  /// Records one answer.
  ChildProgress record(
    PoolItem p, {
    required bool correct,
    String? gameId,
    int? day,
    SkillRules rules = SkillRules.ranger,
    bool hinted = false,
    bool timedOut = false,
  }) {
    final before = items[p.id];
    // The clock went back: nothing moves and the last day stays.
    final seen = before?.lastSeenDay;
    final clockBack = day != null && seen != null && day < seen;
    // The box moves once a day (the first answer of the day); a wrong answer always drops to 0.
    final oldBox = before?.box ?? 0;
    final newBox = clockBack
        ? oldBox
        : !correct
        ? 0
        : (day != null && seen == day && before != null)
        ? oldBox
        : (oldBox + 1).clamp(0, reviewTopBox);
    final now = ItemResult(
      box: newBox,
      attempts: (before?.attempts ?? 0) + 1,
      passes: (before?.passes ?? 0) + (correct ? 1 : 0),
      lastCorrect: correct,
      streak: correct ? (before?.streak ?? 0) + 1 : 0,
      lastSeenDay: clockBack ? seen : (day ?? seen),
    );
    final tk = topicKey(p.subject, p.year, p.topic);
    final t = topics[tk] ?? const TopicResult();
    final newTopic = TopicResult(
      attempted: t.attempted + (before == null ? 1 : 0),
      passed: t.passed + ((before?.passed ?? false) || !correct ? 0 : 1),
      answers: t.answers + 1,
      correct: t.correct + (correct ? 1 : 0),
    );
    final gs = gameId == null ? null : (games[gameId] ?? const GameStat());
    final rec = [...recent.where((i) => i != p.id), p.id];
    // Skill evidence: only the answer counts, never a game's own score. A clock that went back
    // adds none.
    Map<String, SkillProgress>? newSkills;
    final sk = p.skillKey;
    if (sk != null && !clockBack && day != null) {
      final ev = evidenceFor(
        p,
        correct: correct,
        day: day,
        rules: rules,
        hinted: hinted,
        timedOut: timedOut,
      );
      if (ev != null) {
        newSkills = {
          ...skills,
          sk: (skills[sk] ?? const SkillProgress()).add(ev, rules),
        };
      }
    }
    return copyWith(
      skills: newSkills,
      games: gs == null
          ? null
          : {
              ...games,
              gameId!: GameStat(
                passed: gs.passed + (correct ? 1 : 0),
                best: gs.best,
              ),
            },
      items: {...items, p.id: now},
      topics: {...topics, tk: newTopic},
      recent: rec.length > recentLimit
          ? rec.sublist(rec.length - recentLimit)
          : rec,
    );
  }

  /// Keeps the best score of [gameId].
  ChildProgress recordScore(String gameId, int score) {
    final g = games[gameId] ?? const GameStat();
    if (score <= g.best) return this;
    return copyWith(
      games: {
        ...games,
        gameId: GameStat(passed: g.passed, best: score),
      },
    );
  }

  /// The topic key with the most items to revise (last answered wrongly), among [topicKeys]
  /// when given; null when nothing needs revising. Ties go to the smaller key.
  String? topicToRevise({Iterable<PoolItem>? pool}) {
    final byId = {
      if (pool != null)
        for (final p in pool) p.id: p,
    };
    final count = <String, int>{};
    for (final id in mistakeIds) {
      final p = byId[id];
      if (pool != null && p == null) continue;
      final k = p == null ? id : topicKey(p.subject, p.year, p.topic);
      count[k] = (count[k] ?? 0) + 1;
    }
    String? best;
    for (final k in count.keys.toList()..sort()) {
      if (best == null || count[k]! > count[best]!) best = k;
    }
    return best;
  }

  /// The items "Today's review" draws from, in order: open items in the mistakes notebook, plus
  /// (when [spaced]) open items that are due on [today]. Mistakes come first, then the most
  /// overdue (never-dated first), ties by id.
  List<PoolItem> reviewItems(
    Iterable<PoolItem> open, {
    required int today,
    bool spaced = true,
  }) {
    final out = <PoolItem>[
      for (final p in open)
        if (items[p.id] case final r?)
          if (r.isMistake || (spaced && r.isDue(today))) p,
    ];
    int overdue(PoolItem p) => items[p.id]!.overdueDays(today) ?? 1 << 30;
    out.sort((a, b) {
      final ma = items[a.id]!.isMistake ? 0 : 1;
      final mb = items[b.id]!.isMistake ? 0 : 1;
      if (ma != mb) return ma.compareTo(mb);
      final c = overdue(b).compareTo(overdue(a));
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return out;
  }

  /// The #154 mistakes-only round (spaced review off): [reviewRound] without the due items.
  List<PoolItem> mistakeRound(
    Iterable<PoolItem> open, {
    int limit = mistakeRoundSize,
  }) => reviewRound(open, today: 0, spaced: false, limit: limit);

  /// One round of [reviewItems], at most [limit].
  List<PoolItem> reviewRound(
    Iterable<PoolItem> open, {
    required int today,
    bool spaced = true,
    int limit = mistakeRoundSize,
  }) => reviewItems(open, today: today, spaced: spaced).take(limit).toList();

  Map<String, Object?> toJson() => {
    'games': {for (final e in games.entries) e.key: e.value.toJson()},
    'items': {for (final e in items.entries) e.key: e.value.toJson()},
    'topics': {for (final e in topics.entries) e.key: e.value.toJson()},
    'release': {for (final e in release.entries) e.key: e.value.toJson()},
    'recent': recent,
    'rewards': rewards.toJson(),
    if (skills.isNotEmpty)
      'skills': {for (final e in skills.entries) e.key: e.value.toJson()},
    if (lessons.isNotEmpty)
      'lessons': {for (final e in lessons.entries) e.key: e.value.toJson()},
  };

  factory ChildProgress.fromJson(Map<String, Object?>? j) {
    if (j == null) return const ChildProgress();
    Map<String, T> read<T>(Object? o, T Function(Map<String, Object?>) f) => {
      if (o is Map)
        for (final e in o.entries)
          if (e.value is Map) '${e.key}': f((e.value as Map).cast()),
    };
    return ChildProgress(
      items: read(j['items'], ItemResult.fromJson),
      topics: read(j['topics'], TopicResult.fromJson),
      release: read(j['release'], ReleaseState.fromJson),
      games: read(j['games'], GameStat.fromJson),
      skills: read(j['skills'], SkillProgress.fromJson),
      lessons: read(j['lessons'], LessonState.fromJson),
      recent: [...?(j['recent'] as List?)?.cast<String>()],
      rewards: RewardState.fromJson(
        (j['rewards'] as Map?)?.cast<String, Object?>(),
      ),
    );
  }
}

/// Daily release of the built-in content, per subject and year.
abstract final class ReleaseEngine {
  /// Items of one subject and year in release order: `seq`, then pack id, then item id.
  static List<PoolItem> ordered(
    Iterable<LoadedPack> packs,
    String subject,
    int year,
  ) {
    final out = <PoolItem>[
      for (final lp in packs)
        if (!lp.pack.isExtra &&
            lp.pack.subject == subject &&
            lp.pack.year == year)
          for (final it in lp.pack.items) _pool(lp.pack, it),
    ];
    out.sort((a, b) {
      final c = a.item.seq.compareTo(b.item.seq);
      if (c != 0) return c;
      final p = a.packId.compareTo(b.packId);
      return p != 0 ? p : a.id.compareTo(b.id);
    });
    return out;
  }

  static PoolItem _pool(ContentPack p, ContentItem it) => PoolItem(
    item: it,
    packId: p.id,
    subject: p.subject,
    year: p.year,
    topic: it.topicOr(p.topic) ?? p.topic,
  );

  /// The next state for one subject and year on day [today].
  ///
  /// First call: the first [ReleaseConfig.initialPerSubject] items open. Later: on a new day,
  /// the next [ReleaseConfig.perDayPerSubject] open, but only when every open item has been
  /// passed (when `requirePassed`). Missed days are not caught up. A date that goes back changes
  /// nothing. Open items stay open.
  static ReleaseState advance(
    ReleaseState? state,
    List<PoolItem> ordered,
    Set<String> passed,
    int today,
    ReleaseConfig cfg,
  ) {
    List<String> next(Set<String> open, int n) => [
      for (final p in ordered)
        if (!open.contains(p.id)) p.id,
    ].take(n).toList();

    if (state == null || state.lastReleaseDay < 0) {
      return ReleaseState(
        openIds: {
          ...?state?.openIds,
          ...next(state?.openIds ?? {}, cfg.initialPerSubject),
        },
        lastReleaseDay: today,
      );
    }
    if (today <= state.lastReleaseDay) return state;
    final allPassed = state.openIds.every(passed.contains);
    if (cfg.requirePassed && !allPassed) return state;
    return ReleaseState(
      openIds: {...state.openIds, ...next(state.openIds, cfg.perDayPerSubject)},
      lastReleaseDay: today,
    );
  }

  /// Advances the release of every subject that has built-in content for [year].
  static ChildProgress refresh(
    ChildProgress progress,
    Iterable<LoadedPack> packs,
    int year,
    int today,
    ReleaseConfig cfg,
  ) {
    final subjects = {
      for (final lp in packs)
        if (!lp.pack.isExtra && lp.pack.year == year) lp.pack.subject,
    };
    var release = progress.release;
    for (final s in subjects) {
      final key = releaseKey(s, year);
      release = {
        ...release,
        key: advance(
          release[key],
          ordered(packs, s, year),
          progress.passedIds,
          today,
          cfg,
        ),
      };
    }
    return progress.copyWith(release: release);
  }

  /// Number of items still to pass among the open ones, and how many are not open yet.
  static ({int toPass, int notYetOpen}) counts(
    ChildProgress progress,
    Iterable<LoadedPack> packs,
    String subject,
    int year,
  ) {
    final all = ordered(packs, subject, year);
    final open = progress.release[releaseKey(subject, year)]?.openIds ?? {};
    final passed = progress.passedIds;
    return (
      toPass: open.where((i) => !passed.contains(i)).length,
      notYetOpen: all.where((p) => !open.contains(p.id)).length,
    );
  }
}

/// What a child can open right now.
abstract final class OpenItems {
  /// Built-in items: all of them with Full Unlock, else those the release opened. Extra packs:
  /// every item when the full part is loaded (it only loads once bought), else only the
  /// preview items.
  static List<PoolItem> compute(
    Iterable<LoadedPack> packs,
    ChildProgress progress, {
    required bool fullUnlock,
    SkillMap? skills,
  }) {
    final open = <String>{
      for (final r in progress.release.values) ...r.openIds,
    };
    final out = <PoolItem>[];
    for (final lp in packs) {
      final p = lp.pack;
      final preview = p.previewItemIds.toSet();
      for (final it in p.items) {
        final ok = p.isExtra
            ? (!lp.previewOnly || preview.contains(it.id))
            : (fullUnlock || open.contains(it.id));
        if (ok) {
          final pi = ReleaseEngine._pool(p, it);
          out.add(skills == null || skills.isEmpty ? pi : pi.withSkill(skills));
        }
      }
    }
    return out;
  }
}

/// Picks items for a round. Deterministic for a given [Random].
abstract final class ItemSelector {
  /// Picks up to [count] items from [open] (items open to this child) that match the filters.
  /// Items in [recent] are used last. Pass a seeded `Random` for a repeatable result.
  static List<PoolItem> select({
    required List<PoolItem> open,
    required String subject,
    required int year,
    String? topic,
    ItemType? type,
    int? difficulty,
    required int count,
    required Random random,
    List<String> recent = const [],
  }) {
    final pool = [
      for (final p in open)
        if (p.subject == subject &&
            p.year == year &&
            (topic == null || p.topic == topic) &&
            (type == null || p.item.type == type) &&
            (difficulty == null || p.item.difficulty == difficulty))
          p,
    ]..sort((a, b) => a.id.compareTo(b.id));
    final recentSet = recent.toSet();
    final fresh = [
      for (final p in pool)
        if (!recentSet.contains(p.id)) p,
    ]..shuffle(random);
    final out = fresh.take(count).toList();
    if (out.length < count) {
      // Not enough unseen items: reuse the least recently seen first.
      final age = {for (var i = 0; i < recent.length; i++) recent[i]: i};
      final old = [
        for (final p in pool)
          if (recentSet.contains(p.id)) p,
      ]..sort((a, b) => age[a.id]!.compareTo(age[b.id]!));
      out.addAll(old.take(count - out.length));
    }
    return out;
  }

  /// A minigame needs at least [needed] open items matching the filters before it appears.
  static bool hasMinimumPool({
    required List<PoolItem> open,
    required String subject,
    required int year,
    required int needed,
    String? topic,
    ItemType? type,
  }) =>
      open
          .where(
            (p) =>
                p.subject == subject &&
                p.year == year &&
                (topic == null || p.topic == topic) &&
                (type == null || p.item.type == type),
          )
          .length >=
      needed;
}
