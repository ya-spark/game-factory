// The TV layout and remote (TvMode): 960x540, arrows, Select and Back only.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_blockfall/blockfall.dart';
import 'package:game_blockfall/testing.dart';
import 'package:game_core/kit/layout/tv_mode.dart';

Future<(BlockfallGame, FakeBlockfallServices)> open(WidgetTester t) async {
  final game = mk(stock: {for (final p in PowerUpType.values) p: 1});
  final services = FakeBlockfallServices();
  t.view.physicalSize = const Size(960, 540);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    BlockfallServicesScope(
      services: services,
      child: TvMode(
        child: MaterialApp(home: GameScreen(game: game)),
      ),
    ),
  );
  await settle(t);
  return (game, services);
}

Future<void> press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await settle(t, 2);
}

void main() {
  testWidgets('the TV layout fits and Select drops the piece', (t) async {
    final (game, _) = await open(t);
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byKey(TestIds.gameWell)).height, greaterThan(450));
    await press(t, LogicalKeyboardKey.select);
    expect(game.piecesPlaced, 1);
  });

  testWidgets('hold is picked from the pause screen with the arrows', (
    t,
  ) async {
    final (game, _) = await open(t);
    await press(t, LogicalKeyboardKey.escape);
    expect(game.isPaused, isTrue);
    expect(find.byKey(TestIds.tvPauseHold), findsOneWidget);
    expect(t.takeException(), isNull);
    await press(t, LogicalKeyboardKey.arrowDown);
    await press(t, LogicalKeyboardKey.select);
    expect(game.isPaused, isFalse);
    expect(game.holdPiece, isNotNull);
  });

  testWidgets('game over is used with the arrows and Select', (t) async {
    final (game, _) = await open(t);
    for (var i = 0; i < 60 && !game.isGameOver; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(game.isGameOver, isTrue);
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.byKey(TestIds.gameOverDialog), findsOneWidget);
    expect(t.takeException(), isNull);
    // Continue is first.
    await press(t, LogicalKeyboardKey.select);
    await settle(t);
    expect(game.isGameOver, isFalse);
  });
}
