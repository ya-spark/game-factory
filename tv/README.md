# tv

The TV version of the games, shared by Fire TV (`games-firestick`) and Android TV (`games-androidtv`). Those repos hold
only the platform wrappers; they build one of these Flutter apps at a pinned commit of this repo.

- `shell/` (package `tv_shell`): the TV home, menu, remote handling, screen scaling and save storage.
- `apps/<id>/`: one small Flutter app per TV app: the game package(s), plus this TV's answers to what the game asks of
  its container (no ads, no sharing; purchases are added later).

Rules for a game on TV: everything works with the arrows, Select, Back and Play/Pause; the layout is 960x540 (drawn at
twice that); key items stay 5% from the edges. A game asks `TvMode.of(context)` (`game_core`) for its TV layout.

`container/` (package `tv_container`) is the shell of the Android TV apps, which are generated (`scripts/new_game.py --tv`,
list in `games-androidtv/apps.json`): menus with the Craft year, subject, topic, lesson and quiz pages, settings, saving,
Android's remote keys, sound of the questions, and `lib/testing/tv_walk.dart`, which plays a whole app with only a remote.
Every game used by the Mind and Craft apps supports the remote through `RemoteControl` in `game_core`
(`lib/kit/remote/remote_control.dart`); `TvMode.of` is true whenever `RemoteControl.on` is.
