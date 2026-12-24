// The TV layout and remote (TvMode): 960x540, arrows, Select and Back only.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_block_puzzle/block_puzzle.dart';
import 'package:game_block_puzzle/testing.dart';
import 'package:game_core/kit/layout/tv_mode.dart';

Future<void> settle(WidgetTester t, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await settle(t, 2);
}

void main() {
  testWidgets('pick a piece, place it, open the boosts', (t) async {
    final game = BlockPuzzleGame(bestScore: 0, themeStart: 0);
    t.view.physicalSize = const Size(960, 540);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      BlockPuzzleServicesScope(
        services: FakeBlockPuzzleServices(),
        child: TvMode(
          child: MaterialApp(home: GameScreen(game: game)),
        ),
      ),
    );
    await settle(t);
    expect(t.takeException(), isNull);
    expect(game.layout.boardSizePx, greaterThan(450));

    await press(t, LogicalKeyboardKey.arrowDown);
    expect(game.kbSlot, 1);
    await press(t, LogicalKeyboardKey.select);
    expect(game.kbChoosing, isFalse);
    // Walk to a cell where the piece fits (the starting board has blocks).
    final piece = game.kbPiece!;
    final (row, col) = [
      for (var r = 0; r < 8; r++)
        for (var c = 0; c < 8; c++)
          if (game.state.board.canPlace(piece, r, c)) (r, c),
    ].first;
    while (game.kbCell.$1 != row) {
      await press(
        t,
        game.kbCell.$1 < row
            ? LogicalKeyboardKey.arrowDown
            : LogicalKeyboardKey.arrowUp,
      );
    }
    while (game.kbCell.$2 != col) {
      await press(
        t,
        game.kbCell.$2 < col
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowLeft,
      );
    }
    await press(t, LogicalKeyboardKey.select);
    expect(game.state.piecesPlaced, 1);
    expect(game.kbChoosing, isTrue);

    // Back with nothing in hand: the pause screen.
    await press(t, LogicalKeyboardKey.escape);
    expect(find.byKey(TestIds.gamePauseResume), findsOneWidget);
    expect(t.takeException(), isNull);
    await press(t, LogicalKeyboardKey.select);
    await settle(t);
    expect(find.byKey(TestIds.gamePauseResume), findsNothing);
  });
}
