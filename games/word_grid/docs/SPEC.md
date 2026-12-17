# Word search (game package `game_word_grid`)

Status: BUILT. The game lives once in `game-factory/games/word_grid/` (SH1, owner 2026-11-21); apps and the web list it in their registry and bring content, theme and services. Nothing is copied. Rules in `lib/src/rules/`, the screen in `lib/src/word_grid_screen.dart`, test IDs in `GameIds` (game_core) and `lib/src/word_grid_ids.dart` where the game has its own. It asks its container only through `GameHost` (`game_core/lib/host`).

The text below was collected from the apps' docs when the game moved; refine it here from now on (this file is the only copy of the game's behaviour).

## How to play (as shown to the child)
- Choose word search or crossword on the start screen.
- Find the words in the grid, or fill in the crossword from the clues.
- Tips:
  - Start with the words you know best.
  - There is no need to hurry.

## From the app spec
- Levels: Foundation to Year 6 see every game above except Tug of war, Bridge builder and Word search and

## Keyboard (K1, 2026-11-22)
- Arrows move a highlighted cursor. Word search: Enter taps the first letter, then the last letter, of a word (Esc clears the first tap). Crossword: up and down choose a clue, Enter picks it, left and right move over the letters, Enter adds the letter, Esc drops the clue. Intro: 1 word search, 2 crossword. Esc leaves.
- Space (the shared pause key) is the same as Enter on the start and results screens (U2, 2026-11-22; the game has no pause); the key hints print "Enter / Space" there.
- Keys come from the shared key map (`docs/KEYBOARD.md` in game-factory; remappable; W A S D and Z X C V also play in a one-player game). Tab and Enter or Space press any button. Key hints show under the game on windows 600 dp and wider.
- Tests: the keys are covered by a widget or unit test where the screen can be built on the VM (see `test/`).

## Button keys (B-09, 2026-11-22)
- Every button prints its shortcut key, for example "Next (Enter / Space)"; the key works. Rule: Enter and Space go forward, Esc leaves or closes (pauses in play), 1 to 4 choose, Backspace takes back, H hints, P pauses where Space is an action, L leaves a round.
- Word search prints "(Enter / Space / 1)", Crossword "(2)", Finish round "(E)", Undo "(Backspace)"; in a crossword typing a letter picks that letter from the bank; Done prints "(Enter / Space)"; the back arrow prints Esc.

## Look and feel (16 Dec 2026, owner: games too plain)
- Dark navy stage and gold keycap letter tiles, drawn in code with the shared juice kit (`game_core/lib/kit/juice.dart`): chips, combo flame, hearts (the allowed misses; rounds never end early), a shrinking time bar, a shake on a wrong try, confetti and popping stars at the end. Reduced motion turns the motion off. Rules, content and saved progress unchanged.

## Score chip (W7, 2026-12-16)
The web shell draws one shared chip above the game ("Score N · Best N", game_core `GameScoreChip`). This game reports its running score with `context.reportGameScore(score: ...)` after every scored answer; the shell keeps the best on this device (`amc.best.word_grid`) and shows the game's stars only when a game reports them (this one reports none).

## Web intro and results (B-20 points 4 and 5, 2026-12-16)

- Intro: the big button reads "Start (Enter)"; Enter and Space start, Esc exits. On the web the how-to is a one-line banner over the intro, not a blocking dialog; "Rules" stays on the bar.
- Results on the web: the results screen is the shared one of game_core (`RoundResults`): 1 to 3 stars (a finished round earns at least 1), the score, a streak line, one big "Next game: <title> (Enter)" button, "Play again (R)" and "Done (Esc)"; no store buttons (coins, Continue, Remove ads, leaderboards); the stars and score are kept for the landing cards and My stars. Without a web container (the apps) the game keeps its own results.
