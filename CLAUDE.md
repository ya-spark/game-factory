# Conventions for agents

This repo holds the game-studio factory: scripts, agent definitions and a Flutter + Flame
game template (`template/flutter-game-template/`). Games are generated from the template.

## Hard rules

1. **No backend, no Firebase.** Games are fully client-side. No servers, no Firebase SDKs
   (Analytics, Crashlytics, Remote Config, Auth, ...). Cloud features come only from Google
   Play Games Services and Play Billing.
2. **Interfaces rule.** Game and UI code never calls a vendor SDK directly. They depend on the
   service interfaces in `lib/core/` (IdentityService, SaveService, LeaderboardService,
   AdService, PurchaseService, NotificationService, AnalyticsService, RemoteConfigService).
   Vendor SDKs (`google_mobile_ads`, `in_app_purchase`, `flutter_local_notifications`, Play
   Games) may be imported only inside the implementation files of those services.
3. **Pure-Dart game rules.** `lib/game/rules/` has no Flutter, Flame or Android imports, so
   it stays testable on the VM and portable to iOS/web.
4. **Test-ID rule.** Every interactive widget and key game element carries a stable
   `Key('...')` / semantics identifier (constants in `lib/ui/test_ids.dart`) so widget and
   integration tests never depend on text or coordinates alone. New screens add their IDs there.
5. **Never touch secrets.** Never create, read, print, or commit keystores, `key.properties`,
   service-account JSON, real AdMob IDs in debug, or passwords. Secrets live only in GitHub
   Actions secrets. Real AdMob IDs go only into release config via `app.config.yaml`.
6. **Test ad IDs only** in debug and in the template. `scripts/ad_safety_check.sh` enforces it.
7. **Assets** must be listed in `assets/LICENSES.md` (source, license). CI checks this.
8. **Pin Flutter** to `.flutter-version`; do not use floating `stable` in workflows.
9. **Versioning.** `pubspec.yaml` holds only the version name (`x.y.z`, no `+N`) and is the one place it is edited. The Play version code is the `release-to-closed-testing` workflow run number, and the Play release name is always `<version name> (<version code>)`, set by the workflow. Never hand-edit a label in Play Console; `check-play-status` goes red if they drift.

## No living beings (owner, 2026-11-22)

No game uses a person or an animal as a character or in its art. Characters are toys, robots, shapes or objects. Applies to every new game and to rewrites.

## Workflow

- Sessions, issues and `@claude` runs start only at the `game-studio` root, which also holds the branch/PR rule, the owner-only-issues rule and `docs/DECISIONS.md` (read that first); see its `CLAUDE.md`.
- Game pipelines live once in `.github/workflows/shared-*.yml` here (`shared-check-code`, `shared-release-to-closed-testing`, `shared-check-play-status`, `shared-promote-to-production`). Each game repo has a thin caller with the same name minus `shared-`; change a pipeline here, never in a game repo. Secrets, environments and the `CI_ENABLED` switch stay in the game repo.
- After changing `main`, update the `game-factory` pin in the master repo `game-studio`. See its `CLAUDE.md`.
- CI runs every step only when code changes. Docs-only commits (root `*.md`, `docs/**`, `store/**`) skip CI via `paths-ignore` and are pushed straight to `main`. Anything else (code, tests, assets including `assets/LICENSES.md`, scripts, Android files, `pubspec.yaml`, workflows) runs the full CI. The release, check-play-status and promote-to-production workflows are unaffected.
- Before pushing the template: `flutter analyze`, `dart format --set-exit-if-changed .`,
  `flutter test`, `bash scripts/ad_safety_check.sh`.
- Keep Android-first, but keep logic in pure Dart and platform specifics behind interfaces and
  `app.config.yaml` `platforms:` so iOS/web can be added later.
- No title bar inside a game (owner, 2026-11-21): a new game screen does not draw its own bar with the game's name (no `AppBar` title strip). The host already shows the name: the web bar reads "Game: <name>" and the apps' shell shows it, so a second bar is distracting. The game gets the whole play area; its few controls (exit, pause, score, hint) are small overlays or sit in the play area. Existing games keep their bar until they are changed for another reason.
- New screens in new apps and games are responsive for the web (`template/flutter-game-template/docs/WEB_LAYOUT.md`, `lib/ui/layout/responsive.dart`); existing apps keep their layout (owner, 2026-11-21).
- One copy of every game (SH1, owner 2026-11-21): never copy game or engine code into an app. The engine and the host contract are `game_core/`; each game is its own package in `games/<game>/` (rules, ui, assets, tests, its own `docs/SPEC.md`); apps and the web are containers that list games, bring content, theme, real services and a shell, and pin ONE commit of this repo (`game_core` via `dependency_overrides`, each game as a git dependency; see `games/door_runner/README.md`). A game never imports app code: it asks its container through `GameHost` (`game_core/lib/host`). Change a game here, push `main`, then move the `ref` in each container. `game_core` and every game are tested by the `packages` job of `template-ci`.
- The three Craft apps share their code: `craft/shell/` (`craft_shell`). Change it there; an app keeps only its games, config, content, art and tests.
- The Android phone apps (`games-phone`) share their screens: `phone/shell/` (`phone_shell`). Change a page there; never copy one into an app.
- New games are generated with `scripts/new_game.py` (see `scripts/README.md`); never hand-copy the template.
- Per-game stage state lives in `registry/games/<id>.json`; read and change it only with `scripts/pipeline.py`. New games start with the `/new-app` skill and the stage agents in `game-studio/.claude/`.
- A game's folder, package and id are its name (owner, 2026-11-22): rename on rewrite; the web shows the game's title.
- Working habits and lessons learned are in `docs/BEST_PRACTICES.md`.
- A game's behaviour (rules, feel, layout, offsets) is specified only in that game's `docs/SPEC.md`; update it in the same commit as any behaviour change. game-factory keeps no copy of any spec.
