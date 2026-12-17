# Shooter (game package `game_shooter`)

Status: BUILT. The game lives once in `game-factory/games/shooter/` (SH1, owner 2026-11-21); apps and the web list it in their registry and bring content, theme and services. Nothing is copied. Rules in `lib/src/rules/`, the screen in `lib/src/shooter_screen.dart`, test IDs in `GameIds` (game_core) and `lib/src/shooter_ids.dart` where the game has its own. It asks its container only through `GameHost` (`game_core/lib/host`).

The text below was collected from the apps' docs when the game moved; refine it here from now on (this file is the only copy of the game's behaviour).

## From the app spec
- **Shooter** (`shooter`): shoot the right answer. Plays short single-answer multiple-choice items (2 to 4 targets) and

## Button keys (B-09, 2026-11-22)
- Every button prints its shortcut key, for example "Next (Enter / Space)"; the key works. Rule: Enter and Space go forward, Esc leaves or closes (pauses in play), 1 to 4 choose, Backspace takes back, H hints, P pauses where Space is an action, L leaves a round.
- Choice-kit screens (`ChoiceGameScreen`): Start, Next / See results and Done print "(Enter / Space)"; each answer shows its number cap 1 to 4; the exit control prints L and the pause control Esc; the pause screen prints "Resume (Esc / Space)" and "Leave game (L)"; the hint row adds L leave. Esc on the start and results screens leaves; in play it pauses. Targets already showed their number.

## Look and feel (16 Dec 2026)
- Uses the shared choice kit stage (navy, chips, combo, result card, confetti).

## Web intro and results (B-20 points 4 and 5, 2026-12-16)

- Intro: the big button reads "Start (Enter)"; Enter and Space start, Esc exits. On the web the how-to is a one-line banner over the intro, not a blocking dialog; "Rules" stays on the bar.
- Results on the web: the results screen is the shared one of game_core (`RoundResults`): 1 to 3 stars (a finished round earns at least 1), the score, a streak line, one big "Next game: <title> (Enter)" button, "Play again (R)" and "Done (Esc)"; no store buttons (coins, Continue, Remove ads, leaderboards); the stars and score are kept for the landing cards and My stars. Without a web container (the apps) the game keeps its own results.
