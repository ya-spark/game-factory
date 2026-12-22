/// The minigame interface, the per-app registry and the access rule. Pure Dart.
library;

import '../content/format_limits.dart';
import '../content/models.dart';
import '../content/progress.dart';
import 'quiz_session.dart';

/// How a child plays: Game (scored, playful) or Study (calm, explanation first).
enum MiniGameMode { game, study }

/// `free_with_ads` games are always playable (ads follow the app's ad rules).
/// `coins` games are locked until unlocked with coins, which is permanent on this device.
enum GameAccess {
  freeWithAds,
  coins;

  static GameAccess parse(Object? v) =>
      v == 'coins' ? GameAccess.coins : GameAccess.freeWithAds;
}

/// How much text a game can show. Action games take `short` items only; card-style games take
/// both size classes (see `docs/FORMAT-CONSTRAINTS.md`).
enum SizeAccept { any, shortOnly }

/// How a round runs, for a game that has more than one way (Exam desk): [practice] (new questions, marked after
/// every answer), [revise] (the same over completed questions) and [timed] (a test against the clock, marked at the
/// end). Other games ignore it.
enum PlayFlow { practice, revise, timed }

/// What a minigame gets when it is built.
class MiniGameContext {
  const MiniGameContext({
    required this.session,
    required this.mode,
    required this.onExit,
    this.onAnswered,
    this.onScore,
    this.onOpenLesson,
    this.flow = PlayFlow.practice,
    this.timeLimit,
  });

  /// The play flow the container started the round in.
  final PlayFlow flow;

  /// The length of a [PlayFlow.timed] round; null: the game's own (Exam desk: 90 seconds per question).
  final Duration? timeLimit;

  /// Set when the topic has a lesson: the quiz shows a "Lesson" button that calls it. Games that
  /// ask questions in play ignore it (only the Study quiz shows a lesson).
  final void Function()? onOpenLesson;

  /// Called after every answer: save `session.progress` and add `result.coins` to the wallet.
  final void Function(AnswerResult result, QuizSession session)? onAnswered;

  /// Called once when a round ends with the game's own score; the app keeps the best one
  /// (`ChildProgress.recordScore`). Games without a score of their own do not call it.
  final void Function(int score)? onScore;
  final QuizSession session;
  final MiniGameMode mode;

  /// Called when the child leaves the game or finishes the round.
  final void Function() onExit;
}

/// Builds the game's screen. The engine is pure Dart, so the result is an `Object`; the app
/// passes a `Widget`.
typedef MiniGameBuilder = Object Function(MiniGameContext context);

/// Builds a standalone game's screen; [onScore] is called with the score of each finished game.
typedef StandaloneBuilder = Object Function(void Function(int score) onScore);

/// One pluggable minigame.
class MiniGame {
  const MiniGame({
    required this.id,
    required this.title,
    required this.itemTypes,
    required this.build,
    this.minPool = 4,
    this.sizes = SizeAccept.any,
    this.accepts,
    this.modes = const {MiniGameMode.game, MiniGameMode.study},
    this.access = GameAccess.freeWithAds,
    this.coinPrice = 0,
    this.buildStandalone,
    this.starScores,
    this.examItems = false,
  });

  final String id;
  final String title;

  /// Item types the game can play. Only these count towards [minPool].
  final Set<ItemType> itemTypes;

  /// Open items of the child's subject and year needed before the game appears. Only items the
  /// game [canPlay] count.
  final int minPool;

  /// The size classes the game can show.
  final SizeAccept sizes;

  /// A limit beyond format and size class (a value range, a letter count). Null: none.
  final bool Function(PoolItem item)? accepts;

  /// True for an exam-style game (Exam desk) that plays exam-only items ([isExamOnly]: two correct options, a
  /// figure that is needed). Every other game never gets them.
  final bool examItems;

  /// Whether the game can play [p]: a format it supports, a size class it can show, and its own
  /// limit. The matcher, the pool counts and the round all use this one rule. Exam-only items
  /// ([isExamOnly]) only for a game with [examItems].
  bool canPlay(PoolItem p) =>
      itemTypes.contains(p.item.type) &&
      (examItems || !isExamOnly(p.item)) &&
      (sizes == SizeAccept.any || p.item.sizeClass == SizeClass.short) &&
      (accepts?.call(p) ?? true);
  final Set<MiniGameMode> modes;
  final GameAccess access;

  /// Price in coins; only used when [access] is `coins`.
  final int coinPrice;
  final MiniGameBuilder build;

  /// Set for a copied standalone game (Block Puzzle, Blockfall): it has no quiz items, so it
  /// needs no subject, pool or session. The app passes the callback that records the game's
  /// score (best score and stars on the tile); the result is a `Widget`.
  final StandaloneBuilder? buildStandalone;

  /// Best-score thresholds for 1, 2 and 3 stars on a standalone game's tile.
  final List<int>? starScores;

  bool get standalone => buildStandalone != null;

  /// 0 to 3 stars for a standalone game's best score.
  int starsForBest(int best) {
    var n = 0;
    for (final v in starScores ?? const <int>[]) {
      if (best >= v) n++;
    }
    return n;
  }

  MiniGame withAccess(GameAccess access, int coinPrice) => MiniGame(
    id: id,
    title: title,
    itemTypes: itemTypes,
    build: build,
    minPool: minPool,
    sizes: sizes,
    accepts: accepts,
    modes: modes,
    access: access,
    coinPrice: coinPrice,
    buildStandalone: buildStandalone,
    starScores: starScores,
    examItems: examItems,
  );
}

/// One app's choice of a minigame: which modes and which year levels.
class RegistryEntry {
  const RegistryEntry(
    this.game, {
    this.modes,
    this.minYear = 0,
    this.maxYear = 12,
  });
  final MiniGame game;

  /// Null: the game's own modes.
  final Set<MiniGameMode>? modes;
  final int minYear;
  final int maxYear;
}

/// A game as the menu shows it.
class MiniGameOffer {
  const MiniGameOffer(this.game, {required this.locked});
  final MiniGame game;
  final bool locked;

  /// The price to show on a locked game, else 0.
  int get price => locked ? game.coinPrice : 0;
}

class UnlockResult {
  const UnlockResult({
    required this.ok,
    required this.unlocked,
    required this.coins,
  });
  final bool ok;
  final Set<String> unlocked;
  final int coins;
}

/// The per-app list of minigames.
class MiniGameRegistry {
  const MiniGameRegistry(this.entries);
  final List<RegistryEntry> entries;

  MiniGame? byId(String id) {
    for (final e in entries) {
      if (e.game.id == id) return e.game;
    }
    return null;
  }

  /// The games to show for a child: right mode and year, enough open items, locked ones marked.
  List<MiniGameOffer> offers({
    required List<PoolItem> open,
    required String subject,
    required int year,
    required MiniGameMode mode,
    required Set<String> unlocked,
  }) {
    final out = <MiniGameOffer>[];
    for (final e in entries) {
      final g = e.game;
      if (!(e.modes ?? g.modes).contains(mode)) continue;
      if (year < e.minYear || year > e.maxYear) continue;
      if (g.standalone) {
        out.add(MiniGameOffer(g, locked: !isPlayable(g, unlocked)));
        continue;
      }
      final pool = open
          .where((p) => p.subject == subject && p.year == year && g.canPlay(p))
          .length;
      if (pool < g.minPool) continue;
      out.add(MiniGameOffer(g, locked: !isPlayable(g, unlocked)));
    }
    return out;
  }

  static bool isPlayable(MiniGame g, Set<String> unlocked) =>
      g.access == GameAccess.freeWithAds || unlocked.contains(g.id);

  /// Spends coins to unlock [g] for good. Nothing changes when the coins are not enough.
  /// A free or already unlocked game costs nothing.
  static UnlockResult tryUnlock(MiniGame g, Set<String> unlocked, int coins) {
    if (isPlayable(g, unlocked)) {
      return UnlockResult(ok: true, unlocked: unlocked, coins: coins);
    }
    if (coins < g.coinPrice) {
      return UnlockResult(ok: false, unlocked: unlocked, coins: coins);
    }
    return UnlockResult(
      ok: true,
      unlocked: {...unlocked, g.id},
      coins: coins - g.coinPrice,
    );
  }
}
