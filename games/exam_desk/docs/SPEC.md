# Exam desk (game package `game_exam_desk`)

Status: BUILT, testing (22 Dec 2026). The game lives once in `game-factory/games/exam_desk/` (SH1); containers list it.
Rules in `lib/src/rules/` (pure Dart), the screen in `lib/src/exam_desk_screen.dart`, the answer area in
`lib/src/ui/desk_answers.dart`, the calculator in `lib/src/ui/desk_calculator_panel.dart`, test IDs in
`lib/src/exam_desk_ids.dart` (`ExamDeskIds`). It asks its container only through `GameHost` and `RoundFlowScope`.

## Goal
A calm practice test for Year 7 maths (and any subject with these item types) that works like an online school test:
one question per screen, the student answers in any order, nothing is marked until Finish. No hearts, no coins, no
game over. Original look and wording; no names, logos or branding of any real test body. No living beings in the art
(the figures are diagrams drawn in code).

## The game in the registry
- `examDeskGame` (`MiniGame`): id `exam_desk`, title "Exam desk", item types mcq, numeric, cloze, category, series,
  pairs (`word` is not played), `minPool` 20, modes Game and Study (the same test in both), free (`freeWithAds`),
  `examItems: true` (it plays exam-only items, see below).
- The test is the session's questions not answered yet, in order. The container picks the count (20 is the intended
  test; the web passes `count`). The session is not endless (`refill` is not used).
- Qualification: multiple choice, number, fill the gaps, category, series and pairs at CS3, state testing.

## Exam-only items (game_core)
- `isExamOnly(item)`: an `mcq` with more than one correct index (exactly two of exactly four options), or an item whose
  `figure.needed` is true. Only a game with `MiniGame.examItems` plays them: `MiniGame.canPlay`, `QuizSession.start`
  (`examItems: false` by default), Quick quiz (`quickQuizPlays`), the skip check (`SkipCheck.pick`,
  `NextStep.checkItems`), Exam practice (`ExamSession.eligible`) and the template's review list all leave them out.
- `figure` (any item): `{kind, data, alt, needed?}`, a lesson diagram kind or `data_table`, checked with the lesson
  diagram rules; alt 1 to 120 characters.
- `data_table`: 2 to 6 headers, 1 to 10 rows of the same length, cells a number or 1 to 24 characters, optional caption
  up to 60. Drawn as a bordered table with a shaded header row; the font shrinks to fit, never below the minimum label.
- cloze `choices`: a drop-down per gap, 2 to 4 distinct choices of up to 20 characters, the gap's first accepted form
  among them.

## Layout
- No title bar. The page itself never scrolls: a fixed top bar, the body (scrolls inside the frame) and a fixed
  bottom bar. Light grey desk, white cards, a deep blue bar (`DeskColors`, fixed so the paper looks the same in a light
  or dark container).
- Intro: "Practice test", the number of questions and the time on the clock, four short lines (one question per
  screen; nothing is marked until Finish; flags and the grid; the non-calculator part when there is one), Start.
- Top bar (wide, 560 dp and more): leave (X), zoom (cycles question text 100, 125, 150 percent), the countdown pill
  ("MM:SS", "H:MM:SS" from an hour) with a round Hide time toggle (hides the digits only), the centre "Question N of M"
  with the grid button (navigator), read aloud (only when the host has a reader) and Calculator.
- Top bar (compact, under 560 dp): leave, clock and toggle, "N of M" and grid, Calculator, and a More menu with Text
  size and Read aloud.
- Body: an optional "Non-calculator part" line, "This question is locked." when locked, the question text full width
  (a cloze item says "Complete the sentence." and the sentence is the answer area), the figure when the item has one,
  then the answer area. Width up to 880 dp, centred.
- Figure: the diagram on a white card, height 55 percent of the width, kept between 220 and 320 dp; tap to enlarge in a
  dialog (80 percent of the window height).
- Bottom bar: Back (left; off on the first open question), Flag (toggles; "Flagged" in orange when on), Next (right).
  Next on the last question opens the end page.

## Answer styles (by item type)
- mcq, one correct: radio circles beside the options; options in a row when every option is at most 14 characters,
  else a column.
- mcq, two correct: "Select two answers." and square tick boxes; a third tick is refused ("Untick one answer first.").
  Right only when both ticks match.
- numeric: a text box (decimal keyboard) with the unit after it; marked with game_core `isNumericAnswerCorrect` and the
  item's tolerance.
- cloze: the sentence with its gaps inline; with `choices` each gap is a drop-down, else a small typed box. Right when
  every gap matches an accepted form (case and outer spaces ignored).
- category: a tick grid, a row per item and a column per category, one tick per row. Right when every row is right.
- series: the cards shuffled in a tray on top and numbered places below ("1 first" to "N last"). Drag a card to a
  place, or tap a card then a place; a card dropped on a full place swaps; tap a placed card then the tray (or drag it
  there) to take it back. Right when the order matches.
- pairs: left column (authored order) and right column (shuffled). Tap a left then a right (or a right then a left) to
  join them; a join shows the left's number badge and colour on both. Tap the same pair again to undo it. Right when
  every pair matches.
- An answer counts as answered (for the navigator) only when complete: one pick (two for two answers), a number, every
  gap, every row, every place, every pair.

## Navigator and the end page
- The grid button opens a dialog of number tiles with a legend: answered (deep blue), not answered (white), not read
  (grey: never opened), flagged (an orange flag on the tile), locked (a padlock; cannot be opened). Tap a tile to go
  there. The current question has a thick blue border.
- End page: "You have reached the end of the test.", a short note, the Progress summary (filter chips All, Answered,
  Not answered, Not read, Flagged with counts; a chip shows only those tiles), the tiles to go back, then Back and
  Finish in the bottom bar. Finish asks first ("Finish the test?", with the number not answered), then marks
  everything.

## Non-calculator part
- With 10 or more questions the first 30 percent (rounded; 6 of 20, 3 of 10) are the non-calculator part: the
  Calculator button is off there. Moving past its last question (Next, a tile or the end page) asks "You are leaving
  the non-calculator part. You cannot come back to these questions."; after Continue those questions lock. With fewer
  than 10 questions there is no such part.

## Calculator
- A floating panel at the bottom right of the body: display (with the pending operation above it), C, backspace, +/−,
  ÷, ×, −, +, digits, decimal point, =. Immediate execution (2 + 3 × 4 = 20), at most 12 digits typed, results to 10
  significant digits, divide by zero shows "Error" until the next key. The keys shrink to fit a short window (never
  below 24 dp; the panel scrolls then). Rules: `lib/src/rules/desk_calculator.dart`.

## Timer
- 90 seconds per question, one countdown for the whole test. It runs on the questions and the end page while the app is
  in front. At zero the answers lock, any open dialog closes and the end page shows "Time is up. Your answers are
  locked."; Back and the tiles are off and Finish marks at once.

## Results
- At Finish every question is marked and reported in order: `session.answer(correct, chosen, expected, timedOut)` and
  `onAnswered` once per question with an `AnswerResult` (item, chosen text or null when nothing was entered, expected
  text, correct, `timeMs` the seconds spent on that question, `coins: 0`). Unanswered questions count as wrong; when the
  time ran out they are `timedOut`.
- In the web flow (`RoundFlowScope`): the shared `RoundResults` (stars by `roundStars`, "N of M right") with a "Review
  your answers" button; the review has a back arrow to the results.
- Without a web flow: the score line ("You got N of M right (P%)"), the review list and Done.
- Review: per question its number and a tick or cross, the question text, "Your answer", "Right answer" and the
  explanation.

## Keyboard
- Enter starts. In a question: right arrow or Enter is Next, left arrow is Back, 1 to 4 pick an option of a multiple
  choice question, Q reads the question aloud, Esc asks to leave ("Leave the test? Your answers will not be marked.").
  Esc on the review goes back to the results. There is no flag key (no shared action fits).
- While a text box has the focus the game keys step aside (letters and digits go into the box; the game does not take
  the focus back); a tap outside the box or Enter in it gives the keys back.
- Key tips (button labels "Next (→)", the hint row) only on windows whose shorter side is 600 dp or more; none on
  phones.

## Test IDs
- `ExamDeskIds` in `lib/src/exam_desk_ids.dart`; every interactive widget carries one.

## Tests
- `test/exam_desk_rules_test.dart`: marking of every type, the test state (non-calculator part, locks, states, flags,
  clock, finish), the sample items validate and play.
- `test/exam_desk_calculator_test.dart`: the calculator.
- `test/exam_desk_screen_test.dart`: a full run through every answer style with the report, the non-calculator part,
  the clock and time up, the web results and review, keyboard, typing, the compact bar and zoom, and every question
  style with the largest text and the calculator open at 390x844, 844x390 and 1280x720 with no overflow and the bars
  inside the window.
- Not checked on the VM: the look in a real browser (owner's device checklist).
