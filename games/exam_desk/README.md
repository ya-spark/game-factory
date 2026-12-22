# game_exam_desk

Exam desk: calm, exam-style questions in three flows (Practice, Revise, Timed test). One of
the games in `game-factory/games/`; apps and the web are containers that list it (SH1, owner 2026-11-21).

- Spec: `docs/SPEC.md` (the only copy). Public API: `lib/exam_desk.dart` (`examDeskGame`, `ExamDeskScreen`,
  `ExamDeskIds`, the pure-Dart rules `ExamDeskTest`, `DeskAnswer`, `DeskCalculator`).
- A container depends on this package and on `game_core` at one pinned commit of `game-factory` (see
  `../door_runner/README.md` for the pubspec lines) and provides a `GameHost`.
- The container chooses the flow (`MiniGameContext.flow`, `timeLimit`); items with `calculator: true` get the
  calculator.
- It plays exam-only items (two correct options, a figure that is needed): start its session with
  `QuizSession.start(..., accepts: examDeskGame.canPlay, examItems: examDeskGame.examItems, count: 20)` (Practice:
  also set `session.refill` for the endless run).
- Tests: `flutter test` here. Containers can reuse `lib/testing.dart` (`examDeskSession`, `pumpExamDesk`).
