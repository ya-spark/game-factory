# craft_shell

Everything the three Craft apps (Scout, Ranger, Champion) share: screens, services, saves, ads and themes.
Each app keeps only `lib/main.dart`, `lib/ui/game_registry.dart` (its games and `appVariant`), its config,
content, design art, fonts and tests. Themes follow the app's `theme.design` in `app.config.yaml`.

- Change a page or service here, push, then move the `craft_shell` ref in each app's `pubspec.yaml`.
- There are no tests here: each app's test suite runs this code with that app's variant.
- The game packages are pinned to the same commit in this pubspec and in each app; move them together.
- Game tile art: `tool/game_art/*.svg`, turned into `lib/ui/kit/game_art_data.dart` by `python3 scripts/gen_game_art.py`.
