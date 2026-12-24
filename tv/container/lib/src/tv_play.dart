import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/engine/engine.dart';

import '../core/services.dart';
import 'tv_content.dart';

/// Games whose TV layout already keeps clear of the screen edge and needs all of the 960x540.
const _ownMargins = {'blockfall', 'block_puzzle', 'wingy'};

/// Opens a game page, unless the game is not open ([Services.access]): the one door into every game.
Future<void> _open(
  BuildContext context,
  MiniGame game,
  Widget Function(BuildContext) page,
) async {
  final s = ServicesScope.of(context);
  if (!s.access.isOpen(game.id)) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text('${game.title} is in the full version.')),
    );
    return;
  }
  await s.profile.played();
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => GamePage(
        color: Theme.of(context).colorScheme.primary,
        ownMargins: _ownMargins.contains(game.id),
        builder: page,
      ),
    ),
  );
  await s.speech.stop();
}

/// Starts a game that needs no questions.
Future<void> playStandalone(BuildContext context, MiniGame game) {
  final profile = ServicesScope.of(context).profile;
  return _open(
    context,
    game,
    (_) =>
        game.buildStandalone!((v) => profile.recordScore(game.id, v)) as Widget,
  );
}

/// Starts a round of a learning game with questions of [subject] (and of [topic], when given).
Future<void> playRound(
  BuildContext context,
  MiniGame game, {
  required YearContent content,
  required String subject,
  String? topic,
  int count = 10,
}) async {
  final profile = ServicesScope.of(context).profile;
  final session = QuizSession.start(
    open: content.open,
    progress: profile.progress,
    packs: content.packs,
    rewardsConfig: const RewardsConfig(),
    subject: subject,
    year: content.year,
    today: profile.today,
    random: Random(),
    types: game.itemTypes,
    accepts: game.canPlay,
    topic: topic,
    count: count,
    minPool: game.minPool,
    streakDays: profile.displayStreak,
    gameId: game.id,
  );
  if (session == null) {
    return; // the menus only offer games with enough questions
  }
  final mode = game.modes.contains(MiniGameMode.game)
      ? MiniGameMode.game
      : game.modes.first;
  int? score;
  await _open(context, game, (page) {
    return game.build(
      MiniGameContext(
        session: session,
        mode: mode,
        onAnswered: (r, s) async {
          await profile.setProgress(s.progress);
          await profile.addCoins(r.coins);
        },
        onScore: (v) => score = v,
        onExit: () => Navigator.of(page).maybePop(),
      ),
    ) as Widget;
  });
  if (session.report.answered > 0) {
    await profile.recordScore(game.id, score ?? session.report.correct * 10);
  }
}

/// A game, in the light colours the shared games are drawn for (the menus of the TV app are dark).
class GamePage extends StatelessWidget {
  const GamePage({
    super.key,
    required this.color,
    required this.builder,
    this.ownMargins = false,
  });
  final Color color;
  final bool ownMargins;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    // Text outside a page of its own still gets a proper style.
    Widget child = Material(child: Builder(builder: builder));
    if (ownMargins) {
      child = MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
        child: child,
      );
    }
    return Theme(
      data: ThemeData(colorSchemeSeed: color, useMaterial3: true),
      child: child,
    );
  }
}
