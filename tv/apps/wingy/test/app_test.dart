import 'dart:convert';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/kit/layout/controls_help.dart';
import 'package:game_core/kit/keys/keys.dart';
import 'package:game_wingy/wingy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wingy_tv/app.dart';
import 'package:wingy_tv/self_playing_game.dart';
import 'package:tv_shell/tv_shell.dart';
import 'package:wingy_tv/profile.dart';

class _Page extends PageBridge {
  int exits = 0;
  final labels = <String>[];
  @override
  void exitApp() => exits++;
  @override
  void startMeasuring(String label) => labels.add(label);
}

const _key = 'wingy_tv_save';

/// Sound is off: there is no audio device in tests.
final _silent = {_key: jsonEncode(const SaveData(soundOn: false).toJson())};

Future<TvProfile> _profile([Map<String, Object>? saved]) async {
  SharedPreferences.setMockInitialValues(saved ?? _silent);
  return TvProfile(await TvStorage.open(_key))..load();
}

Future<_Page> _pump(WidgetTester t, TvProfile p) async {
  t.view.physicalSize = const Size(1920, 1080);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final page = _Page();
  await t.pumpWidget(WingyTvApp(profile: p, page: page));
  await t.pump();
  return page;
}

Future<void> _press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('remote only: open, play, pause, resume, leave the app', (
    t,
  ) async {
    final page = await _pump(t, await _profile());
    await _press(t, LogicalKeyboardKey.escape);
    expect(page.exits, 1);

    await _press(t, LogicalKeyboardKey.enter);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(page.labels, ['you play']);
    final game = t
        .widget<GameWidget<WingyGame>>(find.byKey(TestIds.gameWidget))
        .game!;
    await _press(t, LogicalKeyboardKey.enter);
    expect(game.run.phase, RunPhase.playing);
    for (final k in [TestIds.gameBack, TestIds.gamePause, TestIds.gameDash]) {
      expect(find.byKey(k), findsNothing);
    }
    expect(find.byType(KeyHints), findsNothing);

    await _press(t, LogicalKeyboardKey.escape);
    expect(find.byKey(TestIds.gamePauseResume), findsOneWidget);
    expect(game.run.paused, isTrue);
    await _press(t, LogicalKeyboardKey.enter);
    expect(find.byKey(TestIds.gamePauseResume), findsNothing);

    // Exit is the second choice: no L key on a remote.
    await _press(t, LogicalKeyboardKey.escape);
    await _press(t, LogicalKeyboardKey.arrowDown); // Controls
    await _press(t, LogicalKeyboardKey.select);
    expect(find.byKey(ControlsHelpIds.dialog), findsOneWidget);
    expect(find.text('Select or Up'), findsOneWidget);
    expect(find.textContaining('Enter'), findsNothing);
    await _press(t, LogicalKeyboardKey.escape);
    expect(find.byKey(TestIds.gamePauseResume), findsOneWidget);
    await _press(t, LogicalKeyboardKey.arrowDown);
    await _press(t, LogicalKeyboardKey.arrowDown); // Exit
    await _press(t, LogicalKeyboardKey.select);
    expect(find.byKey(TvIds.play), findsOneWidget);
  });

  testWidgets('game over: the arrows pick, Select presses', (t) async {
    await _pump(t, await _profile());
    await _press(t, LogicalKeyboardKey.enter);
    final game = t
        .widget<GameWidget<WingyGame>>(find.byKey(TestIds.gameWidget))
        .game!;
    await _press(t, LogicalKeyboardKey.enter);
    for (var i = 0; i < 60 && !game.run.deathAnimationDone; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(TestIds.gameOverDialog), findsOneWidget);
    expect(find.byKey(TestIds.gameOverRemoveAds), findsNothing);
    await t.pump(const Duration(seconds: 1));
    await _press(t, LogicalKeyboardKey.arrowRight);
    await _press(t, LogicalKeyboardKey.select);
    expect(find.byKey(TestIds.gameOverDialog), findsNothing);
    expect(game.run.isDead, isFalse);
  });

  testWidgets('the speed test is the second button', (t) async {
    final page = await _pump(t, await _profile());
    await _press(t, LogicalKeyboardKey.arrowDown);
    await _press(t, LogicalKeyboardKey.enter);
    expect(page.labels, ['plays itself']);
    final game = t
        .widget<GameWidget<WingyGame>>(find.byKey(TestIds.gameWidget))
        .game;
    expect(game, isA<SelfPlayingGame>());
  });

  test('it plays itself for ten minutes and passes many spires', () {
    final game = SelfPlayingGame(run: WingyRun(random: Random(1)));
    game.onGameResize(Vector2(960, 540));
    for (var i = 0; i < 60 * 600; i++) {
      game.update(1 / 60);
    }
    expect(game.bestPairs, greaterThan(20));
  });

  test(
    'the best score survives a restart; a damaged save is ignored',
    () async {
      final p = await _profile();
      await p.recordGameFinished(const GameSummary(score: 12, coins: 3));
      final again = TvProfile(await TvStorage.open(_key))..load();
      expect(again.data.bestScore, 12);
      expect(again.data.coins, 3);
      expect(jsonEncode(again.data.toJson()), isNotEmpty);
      final broken = await _profile({_key: '{oops'});
      expect(broken.data.bestScore, 0);
    },
  );
}
