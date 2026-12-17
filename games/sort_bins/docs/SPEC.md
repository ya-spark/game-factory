# Sort into bins (game package `game_sort_bins`)

Status: BUILT. The game lives once in `game-factory/games/sort_bins/` (SH1, owner 2026-11-21); apps and the web list it in their registry and bring content, theme and services. Nothing is copied. Rules in `lib/src/rules/`, the screen in `lib/src/sort_bins_screen.dart`, test IDs in `GameIds` (game_core) and `lib/src/sort_bins_ids.dart` where the game has its own. It asks its container only through `GameHost` (`game_core/lib/host`).

The text below was collected from the apps' docs when the game moved; refine it here from now on (this file is the only copy of the game's behaviour).

## How to play (as shown to the child)
- Put each item into the right bin. Drag it there, or tap the item and then the bin.
- A wrong drop never ends the round. The item stays and you try again.
- Tips:
  - Read the names of the bins first.
  - Take your time. Every item gets as many tries as it needs.

## Rules and behaviour (from the app's engine notes at the move)
- Sort into bins (`sortBinsGame`, view `lib/ui/minigames/sort_bins_screen.dart`, rules

## Keyboard (K1, 2026-11-22)
- Up and down (or left and right) move over the bins, Enter drops the item in the highlighted bin, 1 to 4 drop it in that bin, Enter goes on after a round. Esc leaves the game.
- Space also goes on (U2, 2026-11-22): after a result it does what Enter does (Next), on the start screen it starts, on the results it leaves; in play it still pauses (never both: while Next or a result shows, Space is Next). Enter keeps working; the key hints print "Enter / Space" for these prompts.
- Keys come from the shared key map (`docs/KEYBOARD.md` in game-factory; remappable; W A S D and Z X C V also play in a one-player game). Tab and Enter or Space press any button. Key hints show under the game on windows 600 dp and wider.
- Tests: the keys are covered by a widget or unit test where the screen can be built on the VM (see `test/`).

## Button keys (B-09, 2026-11-22)
- Every button prints its shortcut key, for example "Next (Enter / Space)"; the key works. Rule: Enter and Space go forward, Esc leaves or closes (pauses in play), 1 to 4 choose, Backspace takes back, H hints, P pauses where Space is an action, L leaves a round.
- Next, See results and Done print "(Enter / Space)"; each bin shows its number cap 1 to 4; Q reads (the speaker prints it); the exit control prints Esc.

## Look and feel (16 Dec 2026, owner: "too plain")
- Flat navy stage with a toy sorter robot, a conveyor belt that slides each crate in, coloured bins with lids (lid opens on hover or a right drop), all drawn in code (`lib/src/sort_bins_art.dart`; no people or animals, no image files).
- Right drop: bin pops, lid opens, confetti, robot smiles, combo x2+ chip. Wrong drop: crate and bin shake, robot frowns, combo resets, a heart is spent (hearts = the allowed misses; the round still never ends early). Time shows as a shrinking bar. Round end: confetti, stars pop in, best combo. Results screen has confetti.
- Reduced motion: no slide, shake or confetti. Rules, content and saved progress are unchanged.
- Layout: wide windows put the robot, belt and crate on the left and the bins on the right; narrow ones stack them. No page scroll.

## Web intro and results (B-20 points 4 and 5, 2026-12-16)

- Intro: the big button reads "Start (Enter)"; Enter and Space start, Esc exits. On the web the how-to is a one-line banner over the intro, not a blocking dialog; "Rules" stays on the bar.
- Results on the web: the results screen is the shared one of game_core (`RoundResults`): 1 to 3 stars (a finished round earns at least 1), the score, a streak line, one big "Next game: <title> (Enter)" button, "Play again (R)" and "Done (Esc)"; no store buttons (coins, Continue, Remove ads, leaderboards); the stars and score are kept for the landing cards and My stars. Without a web container (the apps) the game keeps its own results.
