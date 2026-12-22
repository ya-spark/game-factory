import 'package:game_core/engine/engine.dart';

/// The answer as Exam desk reports it: no coins in this game, and the time spent on the question.
AnswerResult deskReport(AnswerResult r, int? timeMs) => AnswerResult(
  correct: r.correct,
  firstPass: r.firstPass,
  stars: r.stars,
  coins: 0,
  topicCompleted: r.topicCompleted,
  explanation: r.explanation,
  item: r.item,
  chosen: r.chosen,
  expected: r.expected,
  timedOut: r.timedOut,
  timeMs: timeMs,
);
