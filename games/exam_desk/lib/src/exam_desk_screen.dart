import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'desk_practice_screen.dart';
import 'desk_timed_screen.dart';
import 'rules/exam_desk_rules.dart';

/// Exam desk: exam-style questions, one per screen, in three flows (docs/SPEC.md): Practice (marked after every
/// answer, until 8 of the last 10 are right), Revise (the same over completed questions) and the Timed test (marked at
/// the end). Free; Game and Study mode; plays exam-only items (two correct options, needed figures).
final MiniGame examDeskGame = MiniGame(
  id: examDeskId,
  title: 'Exam desk',
  itemTypes: examDeskTypes,
  minPool: 20,
  modes: const {MiniGameMode.game, MiniGameMode.study},
  examItems: true,
  build: (ctx) => ExamDeskScreen(
    session: ctx.session,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
    flow: ctx.flow,
    timeLimit: ctx.timeLimit,
  ),
);

class ExamDeskScreen extends StatelessWidget {
  const ExamDeskScreen({
    super.key,
    required this.session,
    required this.onExit,
    this.onAnswered,
    this.flow = PlayFlow.practice,
    this.timeLimit,
    this.reader,
    this.seed,
  });

  /// The questions: an endless run (Practice with a refill), or the session's questions not answered yet, in order.
  final QuizSession session;
  final VoidCallback onExit;

  /// Called once per answer: after each Submit (Practice, Revise) or, in order, when the timed test closes.
  final void Function(AnswerResult, QuizSession)? onAnswered;

  final PlayFlow flow;

  /// The length of a timed test; null: 90 seconds per question.
  final Duration? timeLimit;

  /// Overrides the container's read-aloud (tests); null uses the host's.
  final GameReadAloud? reader;

  /// Seeds the order of series cards and pairs (tests); null: random.
  final int? seed;

  @override
  Widget build(BuildContext context) => flow == PlayFlow.timed
      ? DeskTimedScreen(
          session: session,
          onExit: onExit,
          onAnswered: onAnswered,
          timeLimit: timeLimit,
          reader: reader,
          seed: seed,
        )
      : DeskPracticeScreen(
          session: session,
          onExit: onExit,
          onAnswered: onAnswered,
          revise: flow == PlayFlow.revise,
          reader: reader,
          seed: seed,
        );
}
