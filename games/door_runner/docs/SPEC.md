# Door runner (game package `game_door_runner`)

Status: BUILT (owner, 2026-11-21); being completed (owner, 19 Dec 2026): orientation, qualification, progression and the new two-player mode below are decided and not yet built; checklist `docs/queue/door-runner-complete.md` in game-studio. The game lives once in `game-factory/games/door_runner/`; Scout, Ranger and Champion (and the web app) list it in their registry and bring content, theme and services. Nothing is copied. Rules in `lib/src/rules/`, UI in `lib/src/ui/`, the screen in `lib/src/door_runner_screen.dart`, test IDs in `DoorRunnerIds`.

### Goal and what stays
- A real runner: the runner stands in a lane at the bottom, a row of doors comes down the lanes, each door carries one
  answer option. The child steers to a lane or zaps a door. Plays single-answer `mcq` items only (CS1, see "Qualification and sizes"; the old `shortOnly` and `minPool: 4` are replaced), Game mode only, free with ads (the open coin-lock question stays on the queue).
- Unchanged: `QuizSession`, `onAnswered`, `onScore`, `levelForSession`, `layoutDoors` (one right door plus wrong ones,
  seeded), `DoorRunnerRun` scoring (`scoreForAnswer`). The game score never moves a skill rung; only answers do.
- No title bar (rule of 2026-11-21): the game gets the whole play area; its controls are small overlays.

### Playing a question
1. A question starts: doors (2 to 4, one per lane) appear at the top and move down their lanes toward the runner line.
2. The child moves the runner (one lane per press or swipe) and the door in the runner's lane is the one that counts
   when it reaches the line, or sooner with a zap.
3. A pick is right or wrong. Right: the door turns green, score and streak update, the runner does a one-second stunt (a front flip) and the next question follows after 1 s (owner, 21 Dec 2026).
   Wrong: see the levels below. The run goes on until 8 of the LAST 10 answers are right (see "The run, no hearts and the struggle ladder" below), then the runner does three seconds of stunts under a "Round complete!" banner (`DoorRunnerIds.finale`; a twirl, a back flip and a big double flip with sparkles and coins; none with reduced motion) and then the results screen (owner, 21 Dec 2026); with no container that can supply more questions (the apps, tests) the round ends after its own questions (10 items).

| | Younger level (Foundation to Year 2) | Older level (Years 3 to 6) |
|---|---|---|
| Doors | 2 | 3 (4 in Champion) |
| Approach time | none: doors come down and wait just above the runner line | 12 s (Champion 8 s), faster with a streak: x(1 + 0.05 per right answer in a row, capped at x1.3) |
| Wrong door | door greys out (`Icons.block`), runner stays, doors keep waiting, try another; no penalty | door shows wrong, the right door is shown, streak resets, it counts as a wrong answer, next question |
| Hearts | none (removed, owner 19 Dec 2026) | none (removed, owner 19 Dec 2026); the "N of last 10" cue shows instead, at both levels |
| Doors reach the runner | cannot happen (they wait) | the door in the runner's lane is picked, same as a zap (no separate timeout) |
| Read aloud | automatic on each question | on request (speaker button in the question dialog) |
| Streak | not shown | shown (flame chip) |

- The score is never taken away; a miss only resets the streak. A hint or timeout counts as a wrong answer for the
  evidence (existing rule); Scout ignores a timeout for the evidence.
- Reduce motion (system or Settings): doors do not scroll; they appear at the runner line, and play is steering plus
  zap only. The runner moves lane to lane with no animation.

### Controls
| Input | Action |
|---|---|
| Left, Right (also A, D) | Move the runner one lane (stops at the edge) |
| Up (also W) | Zap: pick the door in the runner's lane now, without waiting for it to arrive |
| Down (also S), held | Slow the doors to 40 percent while held. Down is only a slow-down: no hint and no "best choice" (decided 2026-11-21; a paid hint can be a later spec) |
| Space | Pause or resume |
| Enter or Q | Open the question dialog (pauses) |
| 1 to 4 | Zap that door directly, from any lane |
| Esc | Pause (never exits by itself) |
| Touch: tap a lane | The runner moves to that lane (empty part of the lane, not a door) |
| Touch: tap a door | The runner moves to that door's lane and RUSHES up the lane to the door (0.4 s, `DoorRunnerState.rushSeconds`); the door is picked when the runner arrives, not on the tap. The doors hold still during the rush. A greyed-out door cannot be tapped |
| Touch: swipe up on a lane | ZAP: the runner goes to that lane and dashes to its door (0.12 s, `zapSeconds`); the lane is the one where the swipe started, also when it started on a door |
| Touch: swipe left or right | Move one lane |
| Touch: hold the slow zone (bottom bar) | Slow the doors |
| Tab, Enter | Every door and button is also a focusable, keyboard-activatable control |

- Rush and zap end in the normal pick: a right door scores and a wrong door follows the level's wrong-door rule. While the question pop-up is open or the game is paused a rush stops where it is (the runner, doors, count-in and the next-question timer all hold) and carries on when the game resumes. A key zap (Up, 1 to 4) during a rush ends the rush and picks at once. With reduced motion there is no rush: a tap on a door or a swipe up picks at once.
- Zap on a wrong door follows the level's wrong-door rule above.
- Pause is also automatic when the app goes to the background. Resume gives a 3-2-1 count-in at the older level only.
- A key hint line under the field lists the keys; it is hidden when the window is compact (touch).

### Question dialog (no distractions)
- The question chip under the top strip always shows the whole question (owner, 21 Dec 2026: "the question is getting trimmed in the mobile screen"): up to four lines, at the biggest of 20, 18, 16 or 14 pt that fits (`questionFontSize`); only a question too long even at 14 pt in four lines ends in an ellipsis. Tapping it, Enter or Q opens a
  dialog and pauses the game.
- The dialog shows only the question in large text and the answers as large buttons (same text as on the doors, in the
  door order, each with its number). Choosing one acts as a zap on that door and closes the dialog. "Back to the game"
  closes it without choosing. A speaker button reads the question aloud (reader from `ServicesScope`).
- Nothing moves behind it: the runner, the doors, a rush in progress, the count-in and the advance timer are all held while the pop-up is open (owner, 19 Dec 2026: "the runner should pause with that pop up open, till the user closes the pop up"). Closing it resumes (count-in at the older level).

### Layout and placements
```
Expanded window (1024 px and wider)            Compact / medium window
+------------------------------+-----------+   +--------------------------------+
| x  ||   score  streak  N of last 10 |      |   | AD STRIP (50 px, placeholder)  |
| [?] question ........ (chip) |  AD RAIL  |   | x  ||  score streak  N of last 10   |
|  +------------------------+  |  300 px   |   | [?] question ........ (chip)   |
|  |  lanes, doors fall     |  | placehold |   |  +--------------------------+  |
|  |        runner          |  |  (no ad   |   |  | lanes, doors fall        |  |
|  +------------------------+  |  request) |   |  |        runner            |  |
| key hints                    |           |   |  +--------------------------+  |
+------------------------------+-----------+   | [ hold here to slow ]          |
                                               +--------------------------------+
```
- Play column is at most 760 px wide and centred; the rail is fixed at 300 px at the right.
- The top strip: exit (left), pause button next to it (same place as Wingy), then the score and streak, and the "N of last 10" cue (ten dots and "N of last 10") on the right.
- The ad slot is a placeholder only: no ad request, no `AdService` call, nothing overlaps play, it never takes input.
  Banners on a play screen still need the owner's Families and child-directed decision before anything real goes in.
- Responsive: expanded (>= 1024 px) uses the rail; below that the slot is the slim strip at the top. The app keeps its
  phone layout otherwise (existing app); the local breakpoint is replaced by `lib/ui/layout/responsive.dart` at R2.

### Look (owner, 2026-11-21: like Wingy and Block Puzzle, not plain boxes)
- A glowing scene, drawn in Flutter code (`door_runner_field.dart`) from a Figma design (file "Door runner UI", components Door
  and Runner). Gradient sky in three worlds (dusk, aurora, ember: Wingy's palettes, changing as the run goes on), twinkling
  stars, a moon with halo, hills and castle silhouettes, and a perspective floor with one lane per door, lane lines, cross
  lines that travel with the doors (see "The floor moves with the doors") and a dashed cyan runner line.
- Doors come out of the horizon and grow as they approach: stone arch, glowing panel (lilac idle, grey with a block icon wrong,
  green with a check right), label plaque and a key number; knob and highlight. Glow shadow on every door except a wrong one.
- The runner is Cubo, the number cube (an object, no person or animal; chosen by the owner 21 Dec 2026 after the robot runners): a chunky rounded mint cube seen a quarter turn (top face with a white "+", darker side face), big eyes, pink cheeks and a smile on the front, stubby dark arms with white hands, short legs in orange sneakers. Drawn in code (`CuboPainter`, `lib/src/ui/door_runner_cubo.dart`, a 96 x 96 box), no image asset, over a glowing halo with a fading trail. Poses: run (legs and arms swing, a small bob; faster with the streak), hop (a quick spring and lean when it changes lane, 0.18 s), rush or zap (stretched tall, leaning in, speed lines), right door (a front flip with arms up in the first 0.5 s, then a big open grin and arms up until the next question; alone only), wrong door (squashed flat for 0.22 s, pops back with a wobble, spiral eyes, wavy mouth and three circling stars), still (paused or locked in: feet together, no bob). In a race each cube takes its player's colour and face plate (player 1 the same mint Cubo as one player, circle badge; player 2 violet with a square face plate, square badge). Reduced motion: no hop, flip or squash; the dazed face still shows.
- The runner is continuous (owner, 21 Dec 2026): it is never put back in the middle lane. After a right or a wrong door it stays in its lane and runs back down to its line (0.35 s) as the next row of doors comes in; after a wrong door it is dizzy for 1.2 s and then runs on. A new round starts in the lane where the last round ended (kept inside the row of doors). A lane change is a jump (0.24 s: an arc up, stretched, leaning the way it goes), not a slide. The two-player race keeps its own start lanes (player 2 left, player 1 right) every question.
- Controls: round glowing exit and pause buttons, the score in a glowing pill with a streak chip, the ten-dot "N of last 10" cue, a glass
  question chip, chunky gradient buttons in the dialog, glass slow zone, key caps for the hints, a letter-spaced PAUSED and TAP TO
  RUN, and a big glowing 3-2-1.
- Effects: floating "+N" on a right answer, a sparkle burst on the door, a screen shake on a wrong one (not in reduced motion).
- Colours are fixed for the scene (as in Wingy), not from the container's theme; text uses Roboto, bold and extra bold.
- Previews: `DOOR_PREVIEW=1 flutter test --update-goldens test/ui/minigames/door_runner_ui_test.dart` writes images to
  `test/ui/minigames/previews/` (not committed).

### Test IDs (`DoorRunnerIds`, `lib/src/door_runner_ids.dart`; the key strings are the contract)
`door_runner.screen` (the screen), `.frame` (the play frame), `.exit`, `.pause`, `.resume`, `.quit`, `.progress` (the N of last 10 cue), `.score`, `.streak`, `.question` (chip),
`.question.dialog`, `.question.speak`, `.question.back`, `.answer.<i>` (dialog buttons), `.door.<i>`, `.runner`,
`.lane.<i>`, `.slow` (touch zone), `.keys` (hint line), `.ad_slot`, plus the shared intro and results IDs (`mgIntro`,
`mgStart`, `mgResults`, `mgStars`, `mgDone`).

### Rules (pure Dart, `lib/src/rules/`)
- `DoorRunnerState`: lane, approach (0 to 1), speed factor, wrong answers of the run, phase (approaching, waiting, answered, paused),
  all driven by `tick(dt)` and commands (`moveLeft`, `moveRight`, `zap`, `slow(bool)`, `pause`, `resume`); no Flutter,
  no timers, seeded `Random`. The screen only maps keys, touches and a ticker to these commands.
- Per level numbers come from `DoorRunnerSettings.forLevel` (extended with approach seconds, ramp cap; no hearts).

### Acceptance criteria and tests (one named test each)
1. Left and right move one lane and stop at the edges (rules test, key test).
2. Up zaps the door in the runner's lane at once; wrong zap follows the level rule (rules test).
3. Down held slows to 40 percent and releasing restores the speed (rules test).
4. Space and the pause button pause and resume; the doors do not move while paused (widget test).
5. The question dialog opens from the chip, Enter and Q, pauses, shows the question and the answers; choosing acts as a
   zap; Back closes without a pick (widget test).
6. Younger: doors wait, wrong door greys out and can be retried. Older: miss on timeout, a wrong door only counts as wrong
   and the run goes on; no hearts at either level (rules and widget tests: three wrong answers do not end the run; the run
   ends at 8 of the last 10, past 10 questions).
7. Layout: the rail shows at 1024 px and wider, the top strip below; the ad slot is never tappable and calls no ad
   service (widget test).
8. Reduce motion: doors sit at the line (widget test).
9. Every control has its test ID (test over the IDs above).
10. Seeded bot test plays a full round of 10 items to the results screen at both levels.
11. Off-device checklist (cannot be tested on the VM): feel and speed, touch swipe, background pause, read aloud.

### What the container provides (`GameHost`, from `game_core`)
- Read-aloud (a recorded clip first, speech as the fallback), the auto-read setting (younger level), the reduce-motion setting
  and ad banners for the start and results screens only (`GameBannerSlot.preGame`, `postGame`). With no host the game works
  without them. The play screen's ad slot is a placeholder in every container.
- The container supplies the items (a `QuizSession` from its content), saves progress through `onAnswered`, keeps the best
  score from `onScore`, and decides access (free with ads or coins), ages and order in its registry.

## Orientation: upright phones only (owner, 19 Dec 2026; plan in `docs/queue/dart-plan-limits.md` section 4)
- Door runner is not played on a short wide screen. When the window is landscape (width greater than height) AND under 500 high, the game pauses and shows the message "Turn your phone upright" with the line "Door runner needs the phone standing up. Turn it and the game goes on." No other wording (no "or make the window taller"). Pure function `mustTurnUpright(Size s) => s.width > s.height && s.height < 500` (the 500 lives in one place).
- Laptops, desktop windows and tablets are never blocked: 1280x720 and 1024x768 play as normal. 844x390 (phone landscape) is blocked because the lane field is only about 35 px tall there (measured, `docs/queue/game-limits-door-balloon.md`).
- Applies in every phase (intro, play, results). Score and streak are kept (the state object is not rebuilt); a round that was running pauses when the phone turns and resumes with the 3-2-1 count-in when it is upright again; a round the player paused by hand stays paused. An exit button is always on the message (never stuck). The question dialog, if open, stays; the message shows when it closes.
- Test IDs: `door_runner.turn_upright` (the message), plus the existing `door_runner.exit`. Screen reader reads the same text.
- Tests: the pure function at the edges (844x390 true, 390x844 false, 1280x720 false, 1024x768 false, 900x499 true, 900x500 false, 390x390 false); start screen and mid-round turn and turn back; manual pause stays; exit works.

## Qualification and sizes (owner, 19 Dec 2026; detail in `docs/queue/dart-plan-limits.md`, `docs/queue/game-limits-door-balloon.md`, `docs/queue/game-qualification.md`, `docs/FORMAT-CONSTRAINTS.md`)
- Declares multiple choice (`mcq`) at constraint set CS1: 2 to 4 options (a capacity range; the content writing target is 4 options, 3 only when 4 sensible ones do not exist, 2 only for true/false), image I0 (no image: the game draws none). `TypeDeclaration(ItemType.mcq, ConstraintSet.cs1, partsMin: 2, partsMax: 4, unbrokenMax: 6)`; the old `sizes: shortOnly` and `minPool: 4` go (default 20).
- Item limits (measured on the live web build): an answer is at most 5 characters at full size (A1); up to 8 stay readable on a phone in portrait and 12 on a laptop but shrink, so they are not declared; an unbroken number at most 6 digits; the question at most 150 characters (Q2) and a phone's question chip shows it whole up to about 150 at the smaller sizes (the full text is in the question dialog, which shows the answers as large buttons too). With 4 doors a door is about a quarter narrower: the declared limit holds, to be re-measured at 4 doors before qualifying.
- Series (a rolling question where each door carries the next step) is NOT declared yet: it joins only when the rolling-series rules are built (owner: wait). Each step would be A1 and the growing series within about 60 characters (`docs/FORMAT-CONSTRAINTS.md`, "Series played in Door runner").
- A difficulty (easy, medium, hard) is offered for an activity only when at least 20 questions that fit these limits exist in it; fewer than 20 in easy means the activity is not offered. A game goes to `prod` only after the measurements at phone portrait and laptop (phone landscape now shows the orientation message instead), a contract test at the smallest and largest declared item, a browser check with real items with no page scroll, and the owner's yes. State today: `prod` (`registry/qualification.yaml`).

## Progression (owner, 19 Dec 2026; full design in `docs/queue/progression-design.md`)
- Three difficulties per activity: easy, medium, hard (never "level" or "rung" in new wording). Every question carries one difficulty tag. Questions inside the current difficulty come in random order, no repeat within 10, reshuffle when all have been seen.
- A difficulty is complete at at least 8 correct in any 10 consecutive answers (sliding window, over that difficulty's answers only), after at least 10 answered. Medium opens when easy is complete, hard when medium is. True/false is an ordinary question: same 8 of 10.
- One round is 10 questions as today; the window runs across rounds (saved per activity and difficulty), so a round is a slice of the run, not a pass or fail by itself. The older-level pace stays a feel setting of the round, never the progress rule. There are no hearts any more (owner, 19 Dec 2026): a round is no longer cut short by wrong answers. The game score never moves a difficulty; only answers do.
- Auto select (first entry of the activity list): the game takes the first activity not done at easy, then moves on through all activities of the year at easy, then circles through medium, then hard. A selected activity: every question comes from it, easy then medium then hard, then it offers "Keep going" to the next activity. The player can switch between the two at any time; progress is shared.
- Needs teaching: an activity attempted (at least 10 answered in a difficulty) but not cleared, or left without clearing, is marked "needs teaching" in the saved progress; the lesson is offered (never forced) and also after 3 misses in a row; the mark clears only when that difficulty is passed. No lesson yet means the mark is kept and "Learn this" is hidden.
- Next up: "It starts by itself after a short 'Next up' screen with a few seconds to stop." In Auto select, when an activity's difficulty is completed the game shows a short "Next up" screen (the next activity's name and difficulty, achievements earned) and starts the next one by itself after a few seconds, with a visible countdown and a Stop button (and Esc and the keyboard) to pause or leave. Confirm with owner: 5 seconds; the countdown is also announced to screen readers; reduce-motion safe; no extra tap needed; the countdown pauses if the window loses focus. In a chosen-activity mode there is no auto-advance: the player stays in that activity (a "Keep going" button is offered, never automatic).
- Hidden hierarchy (owner, 19 Dec 2026): Players never see Strand or Outcome: no achievements, labels or screens mention them; the game shows only the activity name, the difficulty, and achievements about difficulty, activity and streaks (First Steps, Level Up, Activity Master and Streak are approved, owner, 19 Dec 2026). Outcome and strand are not used by the game at all. Auto select orders activities by activity order (the single Order column of `game-content/docs/hierarchy/year-7.md`, later the key order of topics.yaml for the year).
- Status colours: DECIDED (owner, 19 Dec 2026): "'I know this': Completed and struggling different colors." Each activity in the dropdown shows a status with its own colour: New, Practising, Completed (reached only when all three difficulties are passed), Skipped (the "I know this" tick, see below) and Struggling (a different colour; this is the needs-teaching mark: attempted but not cleared). Colour is never the only cue: each status also has its word and an icon. Confirm with owner: Completed green, Struggling amber, Practising the current teal, New grey; while practising the status line also says which difficulty (easy, medium, hard) the player is on. "I know this": ANSWERED (owner, 19 Dec 2026): "I know this - This is just a tick when the student does not want to attempt. Marked and shown differently in progress." "I know this" is a plain tick the student uses when they do not want to attempt an activity; no questions are asked. It is NOT Completed: the activity is marked "Skipped" (name to confirm; the control keeps the owner's wording "I know this") and is shown differently from Completed and Struggling in progress, the dropdown and My stars, with its own colour, word and icon (proposed, confirm with owner: grey-blue with a tick-circle icon). It gives no stars and no achievements and does not count as passing any difficulty. It can be undone at any time (untick), and the student can still play the activity later, which then updates progress normally. Proposed, confirm with owner: Auto select skips ticked activities for good until unticked (default), or includes them again in the next circle if the owner wants. For readers: a "rung" was the old three-step ladder per activity (questions 1 to 6, 7 to 13, 14 to 20 by position in `skills.yaml`), replaced by the three difficulties.
- Old progress: "Start fresh. This game is not published." No conversion of old rung progress or old "I know this" marks; everyone starts fresh under the new system, and no one's progress is lost because the game is not published. Implementation note: the new progress store uses a new key and version, so the old saved state (`amc.state`) is ignored, not migrated.
- No demotion: a completed difficulty stays complete.
- The game itself keeps asking the container for questions (`QuizSession`); the picker, the window and the saved state are engine work in `game_core` (a later Flutter session), not in this game.

## Two players: one after another (owner, 19 Dec 2026; replaces the Race of 2026-11-21; shared rules in `game-factory/docs/TWO_PLAYER.md`)
- **Superseded.** The simultaneous race (two runners in one field, the second keyboard A D W Z X C V, "5 wins", the 600 dp minimum, `DoorRaceState`, `DoorRunnerRaceScreen`, `door_runner.race.*` and `door_runner.p2.*` IDs, "2 players (2)") is removed from the plan. The code built on 2026-11-21 stays until the new mode replaces it, and is deleted in the same change.
- **Mode.** Two players take turns on the same device, one after another, never at the same time: each plays their own round of the same questions on the ordinary one-player field (one runner, one set of controls, so it works on phones and with touch; the orientation rule above applies).
- **Only when an activity is selected.** The "2 players" button is offered only when a specific activity is selected, not in Auto select (hidden or disabled with a short reason line, for example "Pick an activity to play with two").
- **Who is playing.** Choosing "2 players" opens a "Who's playing?" screen: each of the two seats picks from the players on this device (the web player switch) plus a "Guest" entry; two guests are allowed; the same named player cannot take both seats. Named players are known by their tag (gamerNNN, no typed names) and by their marker; a guest is "Guest" (and "Guest 2" when both are guests).
- **Player tags (owner, 19 Dec 2026).** the web asks for no names. Each player on a device is an automatically generated tag "gamer" plus a random number (for example gamer482); the Guest entry stays "Guest"; nothing personal is stored. Proposals, confirm with owner: three digits, unique on the device (re-draw on a clash), the player cannot type a name, a player is created with one tap ("Add player"), a shape and colour marker is shown with the tag (screen reader and colour-blind clarity), players can be removed on the device.
- **Avatars and the switch chip.** ANSWERED (owner, 19 Dec 2026): the player switch is a small chip in the top bar showing the current player's avatar and tag (for example gamer482); tapping it opens a list of the players on the device with Add player and Remove (and the Guest entry in two-player mode). Every new player starts with a random avatar and can change it by choosing from a set of avatars. Avatars are non-living designs only (robots, shapes, objects, planets; the no-living-beings rule), good-looking for teenagers. The avatar replaces the shape-and-colour marker idea; confirm with owner: keep a colour ring or shape badge as an accessibility cue. The first avatar set is being created by another agent: `docs/queue/avatars.md` (being created).
- **Player switch (web shell, new, needs Flutter).** The web keeps several players on one device, each with their own progress, kept in the browser only (no accounts, nothing sent). Game code never sees the storage: it asks the container through `GameHost` for the list of players, and reports each answer with the player it belongs to (a guest is reported as no player). Its place and look are decided: see "Avatars and the switch chip" above.
- **Tracking.** A named player's answers are tracked in their own progress; a guest is not tracked and nothing about a guest is saved (no name, answers, score or best). ANSWERED (owner, 19 Dec 2026): in a two-player round a named player's answers count toward their own pass rule (at least 8 correct in any 10 consecutive) and their own progress; a guest's answers count for nothing and nothing about a guest is saved. Both play the same questions at the lower of the two difficulties, so a named player on a higher difficulty is credited for the lower difficulty's questions only (proposal, confirm with owner: their answers count only toward the difficulty actually played; they do not complete a higher difficulty).
- **Same questions, same doors.** Both players get the same 10 questions with the same doors in the same positions (one seed per round), so a win is about play, not luck. The difficulty is the LOWER of the two players' current difficulties for that activity (easy below medium below hard); a guest counts as the other player's difficulty; two guests play easy. Questions come only from that difficulty of the selected activity.
- **Turns.** Player A plays their round (the one-player rules at that difficulty: pace by the difficulty's feel as in the table above), then a "Pass the device" screen (names and markers, one big "I'm ready" button, Enter or Space) hides the field until the next player is ready, then player B plays the same questions. Pause, exit and the orientation message work as in one player; leaving a two-player round midway (owner, 19 Dec 2026, "Answers already given count, no winner"): the answers already given count for named players (their own pass rule, stars and progress as in a normal round) and for nothing for a guest; there is no winner and no results comparison.
- **Score and winner.** ANSWERED (owner, 19 Dec 2026): in a two-player round the winner is the player with more doors passed (right answers); streak bonus and time do not decide it; equal doors passed is broken by FEWER WRONG ANSWERS (owner, 19 Dec 2026, no hearts any more: `DoorRaceState.wrongOf`, `decideWhenOut`), and still equal is "A draw!". The on-screen game score and streak still show during a run but do not decide the winner; the results screen shows each player's doors passed. Kind words for both ("Well played, both!"), never "loser".
- **Markers.** Both players' avatars and tags (a colour ring or shape badge too, to confirm) are shown on the field's top strip while they play and on the Pass screen and results: player 1 a circle in mint (the same Cubo as one player), player 2 a square in violet with a square face plate on its cube (shape and colour, never colour alone; `DrColors.player1` and `player2`, owner 21 Dec 2026).
- **Results.** Both players' doors passed, the winner or "A draw!", "Play again" (swaps who goes first; the same pair, a new seed and the same lower difficulty re-read) and "Done". Stars: in a two-player round each named player earns stars exactly as in a normal round, by their own answers; a guest earns nothing and nothing about a guest is saved; the winner gets no extra reward.
- **Ads.** None during play; the results screen may carry the frame's ad as in one player.
- **Test IDs (new).** `door_runner.mode.two` (kept, now behind the activity rule), `door_runner.who.screen`, `door_runner.who.seat1`, `door_runner.who.seat2`, `door_runner.who.player.<i>`, `door_runner.who.guest`, `door_runner.who.start`, `door_runner.pass.screen`, `door_runner.pass.ready`, `door_runner.p1.score`, `door_runner.p2.score` (kept), `door_runner.winner`, `door_runner.draw`, `door_runner.again`, `door_runner.two.leave`. The old `door_runner.race.*`, `.p1.runner`, `.p2.runner` IDs go.
- **Pure rules.** A small pure-Dart `DoorTwoPlayerMatch` in `lib/src/rules/`: seats, the shared seed, the lower-difficulty rule, turn order and swap, scores, `winner` or draw, which answers are tracked (named only). No Flutter. The one-player `DoorRunnerState` is reused as is.
- **Acceptance (one named test each).** Button hidden in Auto select and shown with an activity selected; Who's playing offers the device's players plus Guest, two guests allowed, the same named player not twice; the lower of two difficulties (named vs named, guest vs named, guest vs guest); both players get identical questions and doors; Pass the device shows between turns and hides the field; a named player's answers are reported with their id and a guest's are not, and nothing is written for a guest; higher score wins, tie says "A draw!", no "loser" text anywhere; Play again swaps who goes first; names and markers on the strip, pass and results screens; works at 390x844 with touch; 200 percent text; reduce motion; the orientation message works inside a turn.

## Keyboard (U2, 2026-11-22)
- Space or Enter starts and plays again (race), goes on after a question (race). While a question is open or the field runs, Space still pauses; it never both pauses and goes on.

## Wrong-answer pop-up keys (owner, 19 Dec 2026)
- On the single-player wrong-answer feedback ("That was not the right answer. The right answer is ..." or "A little too slow this time. ...") the Up arrow (the player's zap key, remappable) is the ONLY key of the Next / See results button. The button reads "Next (↑)" on a laptop or tablet window and plain "Next" on a phone (keyboard-tips rule). Space, Enter, Q and the door numbers do nothing while it shows (Space does not pause); Esc and L still work. Reason: the hand is already on the arrow keys to pick doors.
- One key-down is handled once: key repeats are dropped, so the Up press that closes the pop-up never also zaps in the next question; the next press does.
- Not changed: the question dialog (1 to 4 answer, Q reads, Esc / Space / Enter go back), the start and results screens (Enter or Space), the pause screen (Esc / Space resume), and the two-player race (Enter or Space go on after a question; Up is a pick there).
- Tests: `door_runner_keys_test.dart` (Up only, label, phone, no double handling).

## Button keys (B-09, 2026-11-22)
- Every button prints its shortcut key, for example "Next (Enter / Space)"; the key works. Rule: Enter and Space go forward, Esc leaves or closes (pauses in play), 1 to 4 choose, Backspace takes back, H hints, P pauses where Space is an action, L leaves a round.
- B-16, B-09: the start and results screens now take keys (they had none): Enter or Space starts (or is Done), 2 starts the two-player mode where offered (only with an activity selected), Esc or L leaves. Start, Done, Next and Play again print "(Enter / Space)", "2 players (2)", Leave "(Esc / L)". The exit button prints L and the pause button Esc; the pause screen prints "Resume (Esc / Space)" and "Quit (L)"; L leaves a round. The question dialog: 1 to 4 answer, Q reads, Esc, Space or Enter go back; its buttons print their keys.

## Web intro and results (B-20 points 4 and 5, 2026-12-16)

- Intro: the big button reads "Start (Enter)"; Enter and Space start, Esc exits. On the web the how-to is a one-line banner over the intro, not a blocking dialog; "Rules" stays on the bar.
- Results on the web: the results screen is the shared one of game_core (`RoundResults`): 1 to 3 stars (a finished round earns at least 1), the score, a streak line, one big "Next game: <title> (Enter)" button, "Play again (R)" and "Done (Esc)"; no store buttons (coins, Continue, Remove ads, leaderboards); the stars and score are kept for the landing cards and My stars. Without a web container (the apps) the game keeps its own results.

## Keyboard tips only where a keyboard is likely (owner, 19 Dec 2026)
- "In any game, don't show the keyboard related tips when played in mobile screen (app or web)." Keyboard tips are: key names printed on buttons ("Start (Enter / Space)", "Resume (Esc / Space)", "Quit (L)", "Back to the game (Esc / Space / Enter)", "Done (Esc)", "Next game: X (Enter)"), the key caps under the exit and pause buttons, the key hint line under the field, the key number on each door and the number on each answer button in the question dialog, and the "Q" beside the read-aloud button (which reads "Read aloud" instead).
- One rule in one place: `keyHintsVisible(context)` in `game_core/lib/kit/keys/key_labels.dart` (pure form `keyHintsVisibleFor(Size)`): tips show only when the window's SHORTER side is 600 dp or more (a laptop, desktop or big tablet window); a phone in either orientation (390x844, 844x390), web or app, shows none. `hintedLabel(context, label, keys)` and `keyedLabel(..., respectTouch: true)` print the label without the key on a phone. The keys keep working everywhere; only the tips go.
- Door runner follows the rule on every screen it draws (start, play, pause, question dialog, results, which uses the shared `RoundResults`). Other games follow it when they are next reworked.
- Tests: `K1` (390x844: no tips) and `K2` (1280x720: tips) in `test/door_runner_rush_test.dart`; the rule at its edges in `game_core/test/kit/key_hints_test.dart`.

## Auto select tied to this game, next-topic screen, difficulty (owner, 19 Dec 2026; plan `game-studio/docs/queue/auto-select-per-game.md`)
- Door runner plays the activities it supports: those with at least 20 questions it accepts (`MiniGame.canPlay`) in easy, and per difficulty with at least 20 in that difficulty. The container (the web shell) counts them; the game itself does not decide.
- Auto select (activity list, first entry): walks only those activities in activity order, easy for all, then medium, then hard (`planNextTopic`, `AutoSelect`, game_core `engine/content`). Pass = 8 of any 10 consecutive answers in that activity and difficulty; every door answer feeds it (`onAnswered`). When Door runner has no activity left at a difficulty it STAYS in the game and moves up. Progress is kept by activity and difficulty, not by game: a difficulty passed in Learn counts here.
- Hard-set difficulty (selection bar and phone menu, next to Game, Year and Activity): Auto select, Easy, Medium or Hard. A fixed difficulty stays fixed: a hand-picked activity plays only that difficulty and Auto select walks only it. A game with fewer than 20 questions at the chosen difficulty for an activity does not offer it.
- After a difficulty is passed the results show ONE shared next-topic card (`NextTopicCard`, game_core `kit/results`): "Easy passed in <activity>!", "Next: <activity>, <difficulty>" (in <Game> when it is another game), a 5 second countdown, "Go now (Enter)" and "Stop (S)". It replaces the old "Next topic" line and the Auto select "Next up" bar. When nothing is left in Door runner it says "You have done all the excitement in this game" and proposes the next topic in another game, or Learn. Keys and the card are hidden on phones as the other tips are.
- The first screen of a hand-picked activity (before the first answer) shows the activity's three marks (easy, medium, hard; a completed difficulty is green) and an "Also plays this topic" row of the other games that support it; a tap switches game on the same activity.
- The game gives the shared results screen `correct` and `total` as before; the decision to propose comes from the container (`RoundFlow.proposal`), which sees every answer.
- The next-topic countdown always leads to the next round (owner, 19 Dec 2026): a round the container starts from the countdown or "Go now" (`RoundFlow.startAtOnce`) skips this game's intro ("Start") and begins at once (`startAtOnceIfAsked`, game_core `kit/results/round_flow.dart`); a round the player starts by hand shows the intro as before.

## The run, no hearts and the struggle ladder (owner, 19 Dec 2026; shared rule in game_core `engine/content/struggle.dart`)
Owner: "Remove the three hearts concept. Let the game keep going. Only when 8/10 last questions success, else keep rolling the same topic same level." and "Offer lesser difficulty.. And even still does not complete easiest then switch to different outcome topic. Mark the struggling topic as struggling. Show these as some toast messages."
- **No hearts.** `DoorRunSettings` has no hearts; `DoorRunnerState` counts `wrongAnswers`. A wrong door (older) or a not clean right (younger, after a grey-out) is a wrong answer; nothing ends the run. The old "Good run!" headline is gone.
- **The run ends only on the pass.** The screen keeps its own `DifficultyRecord` (the shared pass rule of game_core, not a copy of the rule): it ends the run when 8 of the last 10 answers of the run are right (never before 10 answers), or when the container's shared progress passes the difficulty first (`RoundFlow.proposal` set). The results then say "Well done!" with "8 of the last 10 right" and the shared next-topic card (5 s countdown) shows. Pause and Exit stay available all the time.
- **Endless questions.** A container that wants the run to go on sets `QuizSession.refill`; the screen tops up (`QuizSession.extend`) when fewer than 3 questions are left. The refill never repeats one of the last 10 questions (`kNoRepeatWindow`) and the pool holds at least 20 per difficulty, so a repeat only happens when the pool is smaller. Without a refill (the apps, tests) the round ends after its own questions as before.
- **Cue.** The top strip shows ten dots (green right, pink wrong, outline not asked yet) and "N of last 10" (`door_runner.progress`); the count is also the screen reader label.
- **Struggle ladder** (toasts, pure rule `StruggleLadder`, container wiring in the web shell; `kStruggleAfter` = 20 answers at one difficulty in a run, "close" = 6 or more right in the last 10 gives 10 more answers before judging): after 20 answers with fewer than 6 of the last 10 right, the container (1) offers or moves to the next LOWER difficulty (hard to medium to easy) with the toast "Let's try a bit easier"; (2) if even easy is not passed after the same effort, marks that activity and difficulty STRUGGLING in the shared progress store and, in Auto select, moves to a different activity of this game (activity order) with the toast "Let's come back to this later and try a new topic"; the struggling step is passed over until nothing else is left in the circle, then it is retried. A pass clears the mark. The game does not decide: it only keeps asking the session for questions, so the container can change the difficulty or activity under the run without restarting it (`QuizSession.replaceQueue`).
- **Hard-set difficulty or a hand-picked topic.** A student-fixed difficulty is never changed by the game: the toast OFFERS the lower difficulty with a button ("Go to easy"); ignored, it hides by itself and is offered again after 20 more answers. A hand-picked topic is never swapped for another without Auto select: at easy the activity is marked struggling and the toast says it was saved to come back to, and the run goes on.
- **Race tie-break.** Level points in the two-player mode are broken by fewer wrong answers (`DoorRaceState.wrongOf`).
- Tests: `test/door_runner_state_test.dart` (no hearts, wrong answers), `door_runner_screen_test.dart` (three wrong answers do not end the run; ends at 8 of the last 10 after 11 questions), `door_runner_ui_test.dart` (cue), `door_runner_race_test.dart` (tie-break); game_core `test/engine/struggle_test.dart`, `test/kit/game_toast_test.dart`.

## What the feedback says (owner, 19 Dec 2026)
- The wrong-answer pop-up no longer opens with "Not quite". It says which kind of miss it was, in kind words (no scolding, no people or animals), and always gives the right answer (`DoorRunnerWords` in `door_runner_screen.dart`):
  - a wrong door picked: "That was not the right answer. The right answer is <answer>." (key `door_runner.feedback_title`);
  - the doors reached the runner before a pick (time ran out; `DoorPick.timedOut`, set when the pick came from the doors arriving): "A little too slow this time. The right answer is <answer>." (key `door_runner.feedback_timed_out`). The answer is recorded as timed out (`QuizSession.answer(timedOut: true)`), so the shared skill evidence treats it as the shared rules do for a timeout.
- The explanation line and the Next button (Up arrow only on a laptop, plain "Next" on a phone) are unchanged.

## The floor moves with the doors (owner, 19 Dec 2026)
- The cross lines of the floor used to run on their own clock (`dt * 0.35 * speed`) with their own curve, so they slid faster than the doors came and the floor looked as if it slid under the doors and the runner.
- Now `DoorRunnerState.travel` (race: `DoorRaceState.travel`) is the sum of every `approach` step from the SAME `tick` that moves the doors (same speed: streak ramp and slow zone; same easing: depth `0.2 + 0.8 * approach`). The view carries it (`DoorRunnerView.travel`), and the painter puts floor line k at depth `(k * span / lines + 0.8 * travel) mod span` (`DoorRunnerGeometry.floorLineDepth`, the door depth uses the same 0.8). A floor line and a door at the same depth therefore move together, pixel for pixel.
- It stands still exactly when the doors do: paused, while the runner rushes to a door, after the question is answered; it does not reset between questions. With reduced motion the doors wait at the runner line and the floor is still.
- Tests: `test/door_runner_floor_test.dart` (a line moves by the depth a door moves on every tick at changing speeds; frozen when paused, rushing or answered; no reset; race; the painter gets the view's travel and has no clock of its own), `door_runner_screen_test.dart` (first question: the view's travel equals the doors' approach).

## Which questions come (owner, 19 Dec 2026)
- Why the same questions came round after round: the web shell started every round with an EMPTY history (`ChildProgress()`), so each round was an independent random draw. With a small pool that is nearly the same set each time: Year 7 "Decimals and percentages" holds 58 questions but only 12 are multiple choice that Door runner can show (5 easy, 5 medium, 2 hard), and a round is 10 questions, so any two rounds share at least 8. A hand-picked topic is also not counted (fewer than 20 per difficulty), so it was a plain round of 10.
- Now one fair draw (`drawRotating` and `AskedOrder` in game_core `engine/content/pool_rotation.dart`; the shell keeps the order the student met the questions in for the whole visit): the WHOLE playable pool of the activity and difficulty is used; questions never met come first (random order), then the one met longest ago; nothing from the last 10 comes again while the pool is big enough; a pool smaller than the window lets the oldest of the last 10 go first but never repeats the question just asked. A new round starts from the same history (`ItemSelector` with the same order), so round after round goes through the pool before anything is shown again.
- The pool is the container's job (it knows the activity and difficulty); the game only keeps asking the session. Real content, not code, limits how much variety a small pool can give: Door runner needs more multiple-choice questions in that activity.
- Tests: game_core `test/engine/pool_rotation_test.dart` (big pool: no repeat within 10 and the whole pool before reuse; pool of 12 and 5: every item used, no question twice in a row, fair counts; `QuizSession.extend` over 60 answers), the shell `web_rotation_test.dart` (a pool of 12 over five real rounds: rounds differ, all 12 met, each asked 4 or 5 times).


## Game feel: results, pop-up and animations (owner, 19 Dec 2026)
- **Round-finished screen (arcade look, `RoundResults(arcade: true)` in game_core).** A dark lilac panel with a glow. Short animated reveal (2.2 s): the headline bounces in, the stars pop in one after the other inside a sparkle burst (the burst takes no layout height), the score counts up to its value with a gold coin that rises and spins, then the chips: "New best!" (pulsing gold, when the score beats the best before the run) or "Best N"; "N of last 10" with ten dots (right = green, wrong = pink); "Best streak N in a row" with a flame (or the day-streak line). One short kind line pulls the player back, chosen by situation and varied (`ResultsLines`: new best, warm streak, smooth run, gentle, plain; e.g. "One more run?", "Your streak is warm. Keep it going?"). No wrong, fail or bad in any line.
- **Buttons.** "Play again" is first and the big gold glowing button (Enter or Space; the tip only where a keyboard is likely). When the shared next-topic card is shown (a passed difficulty or an Auto select move) there is exactly ONE proposal: the card with its 5 second countdown ("Starting in 5", Go now, Stop), no "Next game" button, and "Play again" becomes the quieter outlined button (key R). Without a proposal "Next game: X" (key N) follows Play again, then Done (Esc). The 500 ms guard against a stray key stays. Auto select behaviour is unchanged.
- **Next-topic pop-up ("Easy passed in X!").** A short bounce-in of the card (0.9 to 1, elastic, 0.9 s), a soft glow, a medal icon that bounces in inside a sparkle burst (`NextTopicIds.burst`) and a coin pop. The countdown, the buttons and the 390x844 fit are unchanged (the burst does not add height).
- **Right answer.** The runner slams the door open: the door swings open in 0.32 s (leaf squeezed toward the hinge, warm light behind it), a ring of sparkles and a coin pop above the door, "+N" floats above the door. The runner slides to the foot of the door during the rush.
- **Wrong answer (no hearts).** The runner bounces back 0.5 s with three stars circling its head (until the next question); the wrong door wobbles for 0.9 s (a decaying sine, hinge at the bottom centre); the right door is revealed open. No shake on a wrong answer.
- **Sprint.** The runner animation runs at `1 + 0.07 * min(10, streak)` times speed (animation speed only; the doors, timing and score do not change).
- **Streak up (older level).** When a clean right answer takes `streakTier(streak)` to a higher tier (3, 5, 8, 12 in a row) a flame burst rises at the door foot, "Streak N!" floats (cyan) and the field shakes for 0.25 s.
- **Reduced motion** (`MediaQuery.disableAnimations` or the host flag): no shake, no count-up (final numbers at once), the results and pop-up appear settled, the door is drawn open, the dazed stars are static, text fades only. **Pause** freezes the animation clock, the effects and the runner sprint phase.
- **Performance.** One shared `Path` and `Paint` per painter, effect lists are small and removed when their life ends, float texts cache their `TextPainter`; nothing allocates per frame in the hot loops beyond that.
- **Art.** The robot art with the vector fallback is unchanged; the stars and the open door are drawn in code.
- Tests: game_core `test/kit/arcade_results_test.dart` (lines, reveal count-up, new best vs best, Play again first, one card with the countdown and no Next game, reduced motion, fit at 390x844 and 1280x720, pop-up burst and coin); door_runner `test/door_runner_fx_test.dart` (streakTier, door open, dazed, streak flame and shake, frozen clock) and the screen group "Phase B animations on the screen". Browser: Playwright Chromium on a local web build at 390x844, 844x390 and 1280x720 (right, wrong, streak frames and the results reveal); the page does not scroll.

## Two players: lock in, then reveal (owner, 21 Dec 2026)
- In the two-player race (`DoorRaceState`, `DoorRunnerRaceScreen`) a pick (zap, Up or a door number) only LOCKS IN that player's answer: no point, no right or wrong, no grey door and no right door is shown. The message says "Player N locked in. Waiting for player M."; the player's runner stops and dims, and their chip shows a lock ("locked in"). A locked answer cannot change.
- Once both players have locked in, the question is revealed: the right door turns green, the wrong doors picked turn red, every right answer scores a point (both can score), every wrong one counts for the tie-break. Messages: "Both players got it! Both score.", "Player N got it! The answer was X.", "No one got it. The answer was X."
- If a player never answers: at the older level the doors reaching the line still pick the door in that player's lane (the existing rule), then the reveal follows. Where the doors wait (younger level or reduced motion) the question waits for both players, as before; pause and Leave still work.
- Since everyone answers every question, level points now mean level wrong answers too, so a level race is a draw; `decideWhenOut` keeps the tie-break code.
- Tests: `test/door_runner_race_test.dart`, `test/door_runner_race_screen_test.dart`.

## Student report data (owner, 21 Dec 2026)
- Each answer also tells the container, for the student report kept on the device: the label of the FIRST door the runner went through for that question (`QuizSession.answer(chosen: ...)`; none when the doors reached the runner untouched) and the time since the doors came (`QuizSession.markShown()` at each new question). Play, scoring and evidence are unchanged.

## TV remote

On a TV (`RemoteControl.on`) OK and Back both close the wrong-answer feedback and go on; Back then pauses, and the
pause screen has Leave.
