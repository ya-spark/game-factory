# Word builder (game package `game_word_builder`)

Status: BUILT. The game lives once in `game-factory/games/word_builder/` (SH1, owner 2026-11-21); apps and the web list it in their registry and bring content, theme and services. Nothing is copied. Rules in `lib/src/rules/`, the screen in `lib/src/word_builder_screen.dart`, test IDs in `GameIds` (game_core) and `lib/src/word_builder_ids.dart` where the game has its own. It asks its container only through `GameHost` (`game_core/lib/host`).

The text below was collected from the apps' docs when the game moved; refine it here from now on (this file is the only copy of the game's behaviour).

## How to play (as shown to the child)
- Build the answer from the letter tiles. Use the hint if you need it.
- After a miss, the correct spelling is shown.
- Tips:
  - Say the word to yourself as you build it.
  - Older levels build the word and press Check.

## Keyboard (K1, 2026-11-22)
- Left, right, up and down move over the letters, Enter adds the highlighted letter, 1 check, 2 undo, 3 clear, Enter goes on after a word. Esc leaves the game.
- Space also goes on (U2, 2026-11-22): after a result it does what Enter does (Next), on the start screen it starts, on the results it leaves; in play it still pauses (never both: while Next or a result shows, Space is Next). Enter keeps working; the key hints print "Enter / Space" for these prompts.
- Keys come from the shared key map (`docs/KEYBOARD.md` in game-factory; remappable; W A S D and Z X C V also play in a one-player game). Tab and Enter or Space press any button. Key hints show under the game on windows 600 dp and wider.
- Tests: the keys are covered by a widget or unit test where the screen can be built on the VM (see `test/`).

## Button keys (B-09, 2026-11-22)
- Every button prints its shortcut key, for example "Next (Enter / Space)"; the key works. Rule: Enter and Space go forward, Esc leaves or closes (pauses in play), 1 to 4 choose, Backspace takes back, H hints, P pauses where Space is an action, L leaves a round.
- B-17: typing a letter picks the first free tile with that letter (A-Z), Backspace takes the last letter back; Check prints "(1)", Undo "(Backspace / 2)", Clear "(3)"; Q reads the hint (the speaker prints it); Next, See results and Done print "(Enter / Space)"; the back arrow prints Esc.

## Look and feel (16 Dec 2026, owner: games too plain)
- Dark navy stage and gold keycap letter tiles, drawn in code with the shared juice kit (`game_core/lib/kit/juice.dart`): chips, combo flame, hearts (the allowed misses; rounds never end early), a shrinking time bar, a shake on a wrong try, confetti and popping stars at the end. Reduced motion turns the motion off. Rules, content and saved progress unchanged.

## Score chip (W7, 2026-12-16)
The web shell draws one shared chip above the game ("Score N · Best N", game_core `GameScoreChip`). This game reports its running score with `context.reportGameScore(score: ...)` after every scored answer; the shell keeps the best on this device (`amc.best.word_builder`) and shows the game's stars only when a game reports them (this one reports none).

## Web intro and results (B-20 points 4 and 5, 2026-12-16)

- Intro: the big button reads "Start (Enter)"; Enter and Space start, Esc exits. On the web the how-to is a one-line banner over the intro, not a blocking dialog; "Rules" stays on the bar.
- Results on the web: the results screen is the shared one of game_core (`RoundResults`): 1 to 3 stars (a finished round earns at least 1), the score, a streak line, one big "Next game: <title> (Enter)" button, "Play again (R)" and "Done (Esc)"; no store buttons (coins, Continue, Remove ads, leaderboards); the stars and score are kept for the landing cards and My stars. Without a web container (the apps) the game keeps its own results.
