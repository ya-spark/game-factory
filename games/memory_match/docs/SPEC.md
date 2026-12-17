# Memory match (game package `game_memory_match`)

Status: BUILT. The game lives once in `game-factory/games/memory_match/` (SH1, owner 2026-11-21); apps and the web list it in their registry and bring content, theme and services. Nothing is copied. Rules in `lib/src/rules/`, the screen in `lib/src/memory_match_screen.dart`, test IDs in `GameIds` (game_core) and `lib/src/memory_match_ids.dart` where the game has its own. It asks its container only through `GameHost` (`game_core/lib/host`).

The text below was collected from the apps' docs when the game moved; refine it here from now on (this file is the only copy of the game's behaviour).

## How to play (as shown to the child)
- Flip two cards at a time to find the matching pairs. Each pair is a question and its answer.
- Match every pair to finish the board.
- Tips:
  - Try to remember where each card is.
  - Younger levels have no timer. Older levels add a gentle clock.

## Rules and behaviour (from the app's engine notes at the move)
- Memory match (`memoryMatchGame`, view `lib/ui/minigames/memory_match_screen.dart`, rules

## Two players (R2, BUILT 2026-11-21; shared rules in `game-factory/docs/TWO_PLAYER.md`)
- **Mode: turns on one board.** Memory match has no start screen, so "1 player / 2 players" is a segmented choice above the first board, shown until the first card is turned (Game mode only, never in calm Study mode; a container opts in with `offerTwoPlayers`, the registry entry does in Game mode). Touch and keyboard, any window. The players take turns: the active player turns two cards. A match: the pair stays face up in the active player's colour, they score 1 and go again. A mismatch: both cards turn back after the usual delay and the turn passes. The board is the same one item's pairs as in one player; with several boards in a round the starting player alternates each board.
- **Scoring and end.** Most pairs on the board wins it; the round is the item list as in one player; most boards won wins the round, equal boards is decided by total pairs, then "A draw!". After the last board "See results" shows the winner with Play again (the other player starts) and Leave. No timer and no misses limit in this mode (the clock and `missesPerPair` are off).
- **Controls.** The active player's keys move that player's cursor (arrows or W A S D) and turn a card (Enter or F); touch taps work for the active player. A cursor is drawn only for the active player, in their colour with their shape marker. A banner over the board says "Player 1's turn" (live region); a matched card carries a coloured corner and a marker so colour is not the only cue.
- **Layout.** The board is centered (`GameFrame`); under it the two score chips (name tag, marker, pairs) with the active one highlighted and a pause button between; on a phone the chips sit above the board.
- **Pure rules.** `lib/src/rules/memory_match_turns.dart`: `MemoryTurnBoard` (the board, whose turn it is, pairs per player and who owns each matched card, `flip(index)`, `settleMismatch()` turns a mismatch back and passes the turn, `winner`) and `MemoryTurnsMatch` (boards won, pairs, `starterFor(board)`, `record`, `winner`). View: `lib/src/memory_match_two_player.dart` (`MemoryMatchTwoPlayerScreen`).
- **Test IDs.** `match.mode.one`, `match.mode.two`, `match.p1.score`, `match.p2.score`, `match.turn`, `match.board.result`, `match.winner`, `match.again`, `match.done` (plus the pause, resume and leave ids).
- **Acceptance (one named test each).** Active player only: the other player's keys do nothing; a match keeps the turn and scores; a mismatch passes it after the delay; all pairs found ends the board with the right winner and the draw case; starting player alternates; pause freezes the mismatch timer; no progress is recorded (the session is not touched); screen reader announcements; 200 percent text; the phone layout.

## Keyboard (U2, 2026-11-22)
- Space also goes on (U2, 2026-11-22): after a result it does what Enter does (Next), on the start screen it starts, on the results it leaves; in play it still pauses (never both: while Next or a result shows, Space is Next). Enter keeps working; the key hints print "Enter / Space" for these prompts. Single player: Space is Next or See results after a board; two players: Space is Next board, See results or play again.

## Button keys (B-09, 2026-11-22)
- Every button prints its shortcut key, for example "Next (Enter / Space)"; the key works. Rule: Enter and Space go forward, Esc leaves or closes (pauses in play), 1 to 4 choose, Backspace takes back, H hints, P pauses where Space is an action, L leaves a round.
- Next and See results print "(Enter / Space)"; the 1 player / 2 players switch prints "(1)" and "(2)" and those keys choose before the first card; the speaker prints Q; the exit control prints L and the pause control Esc; Leave game "(L)", two players: Play again "(Enter / Space)", Leave "(Esc / L)"; L leaves from anywhere.

## Look and feel (16 Dec 2026, owner: games too plain)
- Navy stage; the card back is a generated star-and-gear picture (`assets/art/card_back.jpg`, prompt in `assets/art-prompts.md`, listed in `assets/LICENSES.md`); faces are cream cards. Cards flip in 3D (260 ms), a match pops with confetti and a green edge, a miss shakes red and a heart is spent. Chips: board, pairs found, combo xN (flame), hearts (the allowed misses; the round never ends early), time as a bar. Round end: confetti, stars pop in, best combo. Reduced motion: no flip, shake or confetti. Rules, content, 2-player and saved progress unchanged.

## Web intro and results (B-20 points 4 and 5, 2026-12-16)

- Intro: the big button reads "Start (Enter)"; Enter and Space start, Esc exits. On the web the how-to is a one-line banner over the intro, not a blocking dialog; "Rules" stays on the bar.
- Results on the web: the results screen is the shared one of game_core (`RoundResults`): 1 to 3 stars (a finished round earns at least 1), the score, a streak line, one big "Next game: <title> (Enter)" button, "Play again (R)" and "Done (Esc)"; no store buttons (coins, Continue, Remove ads, leaderboards); the stars and score are kept for the landing cards and My stars. Without a web container (the apps) the game keeps its own results.
