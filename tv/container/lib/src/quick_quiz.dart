import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// Quick quiz on TV: the shared choose-one screen with the answers as big buttons in two columns.
final MiniGame tvQuickQuizGame = MiniGame(
  id: quickQuizId,
  title: 'Quick quiz',
  itemTypes: const {ItemType.mcq},
  minPool: 4,
  build: (ctx) => TvQuickQuiz(ctx),
);

class TvQuickQuiz extends StatelessWidget {
  const TvQuickQuiz(this.ctx, {super.key});
  final MiniGameContext ctx;

  /// The item's own options in their own order; one that has several right answers shows only the first of them.
  static List<ChoiceOption>? layout(PoolItem p, Random random) {
    if (p.item.type != ItemType.mcq) return null;
    final options = mcqOptions(p.item);
    final right = mcqCorrectIndexes(p.item);
    if (right.isEmpty || options.length < 2) return null;
    final shown = right.reduce(min);
    return [
      for (final (i, o) in options.indexed)
        if (i == shown || !right.contains(i)) ChoiceOption(o, i == shown),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final level = levelForSession(ctx.session);
    return ChoiceGameScreen(
      gameId: quickQuizId,
      title: 'Quick quiz',
      howTo: 'Move to your answer with the arrows and press OK.',
      session: ctx.session,
      level: level,
      secondsPerQuestion: 0,
      retry: !level.older,
      layout: layout,
      onExit: ctx.onExit,
      onAnswered: ctx.onAnswered,
      onScore: ctx.onScore,
      fieldBuilder: (context, f) => ScrollOrFit(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Wrap(
          spacing: 14,
          runSpacing: 14,
          alignment: WrapAlignment.center,
          children: [for (var i = 0; i < f.options.length; i++) _Answer(f, i)],
        ),
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.f, this.i);
  final ChoiceField f;
  final int i;

  @override
  Widget build(BuildContext context) {
    final o = f.options[i];
    final tried = f.disabled.contains(i);
    final right = f.revealed && o.correct;
    return SizedBox(
      width: 400,
      child: FilledButton.icon(
        key: GameIds.mgChoice(f.gameId, i),
        style: FilledButton.styleFrom(
          minimumSize: const Size(400, 64),
          backgroundColor: right ? JuiceColors.good : JuiceColors.gold,
          foregroundColor: JuiceColors.night,
          disabledBackgroundColor: right
              ? JuiceColors.good
              : JuiceColors.gold.withValues(alpha: 0.35),
          disabledForegroundColor: right ? JuiceColors.night : Colors.white70,
          textStyle: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        onPressed: f.answered || tried ? null : () => f.onPick(i),
        // Colour is never the only sign.
        icon: right
            ? const Icon(Icons.check_circle)
            : tried
            ? const Icon(Icons.close)
            : null,
        label: Text(o.label, textAlign: TextAlign.center),
      ),
    );
  }
}
