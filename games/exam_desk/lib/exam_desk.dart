/// Exam desk: a calm practice test, one question per screen, answered in any order and marked at Finish.
/// A container lists [examDeskGame] in its registry (it plays exam-only items: start its session with
/// `QuizSession.start(examItems: examDeskGame.examItems, ...)`) and provides a `GameHost` above it.
/// Spec: `docs/SPEC.md`.
library;

export 'src/exam_desk_ids.dart';
export 'src/exam_desk_screen.dart';
export 'src/rules/desk_calculator.dart';
export 'src/rules/exam_desk_rules.dart';
