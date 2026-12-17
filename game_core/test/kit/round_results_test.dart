import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/kit/kit.dart';

class _Flow extends RoundFlow {
  String? next = 'Memory match';
  int nexts = 0, agains = 0;
  final recorded = <String>[];
  @override
  String? get nextGameTitle => next;
  @override
  bool get canPlayAgain => true;
  @override
  void playNext() => nexts++;
  @override
  void playAgain() => agains++;
  @override
  String? recordRound({required String gameId, required int stars, int? score}) {
    recorded.add('$gameId:$stars:$score');
    return 'Streak: 2 days in a row';
  }
}

Widget _host(_Flow f, {VoidCallback? onDone}) => MaterialApp(
      home: Scaffold(
        body: RoundFlowScope(
          flow: f,
          child: RoundResults(gameId: 'g', stars: 2, score: 40, detail: '6 of 10 right', onDone: onDone ?? () {}),
        ),
      ),
    );

void main() {
  test('roundStars', () {
    expect(roundStars(correct: 10, total: 10), 3);
    expect(roundStars(correct: 7, total: 10), 2);
    expect(roundStars(correct: 1, total: 10), 1);
    expect(roundStars(correct: 0, total: 0), 1);
    expect(atLeastOneStar(0), 1);
  });

  testWidgets('shows stars, score, streak and the next step; keeps the result once', (t) async {
    final f = _Flow();
    await t.pumpWidget(_host(f));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(RoundResultIds.stars), findsOneWidget);
    expect(find.text('Score 40'), findsOneWidget);
    expect(find.text('Streak: 2 days in a row'), findsOneWidget);
    expect(find.text('Next game: Memory match (Enter)'), findsOneWidget);
    expect(find.text('Play again (R)'), findsOneWidget);
    expect(f.recorded, ['g:2:40']);
    await t.tap(find.byKey(RoundResultIds.next));
    await t.tap(find.byKey(RoundResultIds.again));
    expect(f.nexts, 1);
    expect(f.agains, 1);
  });

  testWidgets('presses before half a second are ignored', (t) async {
    final f = _Flow();
    await t.pumpWidget(_host(f));
    await t.tap(find.byKey(RoundResultIds.next));
    expect(f.nexts, 0);
    await t.pump(const Duration(milliseconds: 600));
  });

  testWidgets('no next game: Play again is the big button', (t) async {
    final f = _Flow()..next = null;
    await t.pumpWidget(_host(f));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(RoundResultIds.next), findsNothing);
    expect(find.text('Play again (Enter)'), findsOneWidget);
  });
}
