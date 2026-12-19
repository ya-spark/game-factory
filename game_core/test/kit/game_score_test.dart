import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

class BoardHost extends GameHost {
  BoardHost(this.board);
  final GameScoreBoard board;
  @override
  GameReadAloud? readAloud(BuildContext context) => null;
  @override
  bool autoRead(BuildContext context) => false;
  @override
  bool reduceMotion(BuildContext context) => false;
  @override
  Widget banner(BuildContext context, GameBannerSlot slot) =>
      const SizedBox.shrink();
  @override
  GameScoreBoard? scoreBoard(BuildContext context) => board;
}

void main() {
  test('text shows only what the game reports', () {
    final b = GameScoreBoard();
    expect(gameScoreText(b), isNull);
    expect(b.isEmpty, isTrue);
    b.report(score: 120);
    expect(gameScoreText(b), 'Score 120');
    b.report(best: 340, stars: 2);
    expect(gameScoreText(b), 'Score 120 · Best 340 · ★★☆');
    b.newRound();
    expect(gameScoreText(b), 'Best 340');
    b.clear();
    expect(b.isEmpty, isTrue);
  });

  testWidgets('chip is empty with no numbers, then draws one line', (
    tester,
  ) async {
    final board = GameScoreBoard();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext inner;
    await tester.pumpWidget(
      MaterialApp(
        home: GameHostScope(
          host: BoardHost(board),
          child: Scaffold(
            body: Column(
              children: [
                GameScoreChip(board: board),
                Builder(
                  builder: (c) {
                    inner = c;
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(ScoreChipIds.chip), findsNothing);
    inner.reportGameScore(score: 10, best: 50, stars: 1);
    await tester.pump();
    await tester.pump();
    expect(find.text('Score 10 · Best 50 · ★☆☆'), findsOneWidget);
    expect(tester.getSize(find.byKey(ScoreChipIds.chip)).width, lessThan(390));
  });

  testWidgets('a container with no board ignores reports', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            c.reportGameScore(score: 1);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
