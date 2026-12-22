# Exam desk (game package `game_exam_desk`)

Status: BUILT, testing (22 Dec 2026; three flows added). The game lives once in `game-factory/games/exam_desk/` (SH1); containers list it.
Rules in `lib/src/rules/` (pure Dart), the screens in `lib/src/desk_practice_screen.dart` (Practice, Revise) and
`lib/src/desk_timed_screen.dart`, the answer area in
`lib/src/ui/desk_answers.dart`, the calculator in `lib/src/ui/desk_calculator_panel.dart`, test IDs in
`lib/src/exam_desk_ids.dart` (`ExamDeskIds`). It asks its container only through `GameHost` and `RoundFlowScope`.

## Goal
Exam-style questions for Year 7 maths (and any subject with these item types), one question per screen. Three play
flows: **Practice** (default), **Revise** and **Timed test**. No hearts, no coins, no game over. Original look and
wording; no names, logos or branding of any real test body. No living beings in the art (the figures are diagrams
drawn in code).

## The game in the registry
- `examDeskGame` (`MiniGame`): id `exam_desk`, title "Exam desk", item types mcq, numeric, cloze, category, series,
  pairs (`word` is not played), `minPool` 20, modes Game and Study (the same flows in both), free (`freeWithAds`),
  `examItems: true` (it plays exam-only items, see below).
- The container picks the flow with `MiniGameContext.flow` (`PlayFlow.practice`, `revise`, `timed`; game_core) and,
  for the timed test, its length with `MiniGameContext.timeLimit` (null: 90 seconds per question).
- Practice: an endless run when the container sets `session.refill` (the game tops it up with `session.extend()` and
  follows `session.queueEpoch` / `replaceQueue`), else the session's questions. Revise: the session's questions
  (completed work, chosen by the container). Timed test: the session's questions.
- Qualification: multiple choice, number, fill the gaps, category, series and pairs at CS3, state testing.

## Flows
### Practice
- Like Door runner: continuous questions, no timer, no question grid, no Flag, no Back; only Next.
- Submit (off until the answer is complete) marks the question at once and reports it: `session.answer(...)` and
  `onAnswered` with item, chosen, expected, correct, `timeMs`, `coins: 0`.
- Endless run: it ends when 8 of the last 10 answers are right (at least 10 answered; game_core `DifficultyRecord`), or
  when the container shows a next-topic proposal. The bar shows ten dots and "N of last 10". The window starts afresh
  when the container moves the run (`queueEpoch`). The student is told "You completed it!" and the shared results with
  the next-topic card move them on.
- A session without a refill: the round is its items; the bar shows "Question N of M".

### Revise
- The same screen, Submit and feedback as Practice, over a fixed round of completed questions. It never ends early and
  never asks for more. Scored "N of M".

### Timed test
- The exam screen: question grid, Flag, Back, the end page summary and Finish. Nothing is marked until the end.
- The countdown is wall clock time and never pauses: it runs on while a dialog is open and while the tab or app is
  hidden. At zero the test closes at once (any dialog closes; no end page), is marked, and the results say "Time is
  up". Unanswered (or half answered) questions are wrong and `timedOut`.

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
- Intro: "Practice", "Revise" or "Timed test", the size of the round (timed: and the time on the clock), a few short
  lines, Start. It is skipped when the container started the round from the next-topic countdown.
- Practice and Revise top bar: leave (X), zoom (cycles question text 100, 125, 150 percent), the centre (ten dots and
  "N of last 10", or "Question N of M"), read aloud (only when the host has a reader) and Calculator (only on a
  question that needs it). Under 560 dp zoom and read aloud are in a More menu.
- Practice and Revise bottom bar: one button on the right, Submit, then Next ("See results" on the last).
- Timed top bar (wide): leave, zoom, the countdown pill ("MM:SS", "H:MM:SS" from an hour) with a Hide time toggle
  (hides the digits only; the clock still runs), "Question N of M" with the grid button, read aloud, Calculator.
  Compact: leave, clock and toggle, "N of M" and grid, Calculator, More.
- Timed bottom bar: Back (off on the first question), Flag (toggles; "Flagged" in orange), Next. Next on the last
  question opens the end page.
- Body: the question text full width (a cloze item says "Complete the sentence." and the sentence is the answer area),
  the figure when the item has one, then the answer area, and in Practice and Revise the feedback. Width up to 880 dp,
  centred.
- Figure: the diagram on a white card, height 55 percent of the width, kept between 220 and 320 dp; tap to enlarge in a
  dialog (80 percent of the window height).

## Feedback (Practice and Revise)
- After Submit nothing can change. The student's picks are marked and the right answer shown, with a tick or cross (not
  colour alone): multiple choice options (right ones and wrong picks), a mark beside the number box, each gap, the
  right cell and a wrong pick in the category grid, each place of a series, each side of a pair.
- Under the answers: "That is right." or "That is not right.", "Right answer: ...", and the worked explanation. It
  scrolls itself into view.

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

## Navigator and the end page (Timed test)
- The grid button opens a dialog of number tiles with a legend: answered (deep blue), not answered (white), not read
  (grey: never opened), flagged (an orange flag on the tile). Tap a tile to go there. The current question has a thick
  blue border.
- End page: "You have reached the end of the test.", a short note, the Progress summary (filter chips All, Answered,
  Not answered, Not read, Flagged with counts; a chip shows only those tiles), the tiles to go back, then Back and
  Finish in the bottom bar. Finish asks first ("Finish the test?", with the number not answered), then marks
  everything.
- At Finish (or time up) every question is marked and reported in order (`session.answer`, `onAnswered` with chosen
  text or null when nothing was entered, expected text, `timeMs` the time spent on that question, `coins: 0`).

## Calculator
- Only on questions whose item has `calculator: true` (game_core content), in all three flows.
- A floating panel at the bottom right of the body: display (with the pending operation above it), C, backspace, +/−,
  ÷, ×, −, +, digits, decimal point, =. Immediate execution (2 + 3 × 4 = 20), at most 12 digits typed, results to 10
  significant digits, divide by zero shows "Error" until the next key. The keys shrink to fit a short window (never
  below 24 dp; the panel scrolls then). Rules: `lib/src/rules/desk_calculator.dart`.

## Results
- In the web flow (`RoundFlowScope`): the shared `RoundResults` (stars by `roundStars`, "N of M right", the next-topic
  proposal) with "Review your answers"; the review has a back arrow to the results. An endless Practice run uses the
  arcade look with "N of the last 10 right". Headline: "You completed it!", "Practice finished", "Revision finished",
  "Test finished" or "Time is up". Keeping Revise and Timed stars apart is the container's job (it knows the flow).
- Without a web flow: the score line ("You got N of M right (P%)"), the review list and Done.
- Review: per question its number and a tick or cross, the question text, "Your answer", "Right answer" and the
  explanation.

## Keyboard
- Enter starts.
- Practice and Revise: 1 to 4 pick an option, Enter (or Space) is Submit, then Enter (or Space, or right arrow) is
  Next, Q reads the question aloud, Esc asks to leave. There is no Back.
- Timed: right arrow or Enter is Next, left arrow is Back, 1 to 4 pick an option, Q reads, Esc asks to leave ("Leave
  the test? Your answers will not be marked."). There is no flag key (no shared action fits).
- Esc on the review goes back to the results.
- While a text box has the focus the game keys step aside (letters and digits go into the box; the game does not take
  the focus back); a tap outside the box, Enter in it or Submit gives the keys back.
- Key tips (button labels such as "Submit (Enter)", the hint row) only on windows whose shorter side is 600 dp or more;
  none on phones.

## Test IDs
- `ExamDeskIds` in `lib/src/exam_desk_ids.dart`; every interactive widget carries one.

## Tests
- `test/exam_desk_rules_test.dart`: marking of every type, the timed test state (states, flags, clock, finish), the
  sample items validate and play.
- `test/exam_desk_calculator_test.dart`: the calculator.
- `test/exam_desk_practice_test.dart`: Practice and Revise (feedback, every answer style, the 8 of 10 end, a moved run,
  shared results, keyboard, calculator, layout at 390x844, 844x390, 1280x720).
- `test/exam_desk_screen_test.dart`: the Timed test (a full run, calculator, clock, time up, hidden app, results and
  review, keyboard, typing, compact bar, layout at the three sizes).
- Not checked on the VM: the look in a real browser (owner's device checklist).
