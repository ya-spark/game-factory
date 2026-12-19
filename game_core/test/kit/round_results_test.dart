import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart'
    show AutoStep, Difficulty, NextTopicProposal;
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
  NextTopicProposal? up;
  int ups = 0, stops = 0;
  @override
  NextTopicProposal? get proposal => up;
  @override
  void proposalGo() => ups++;
  @override
  void proposalStop() => stops++;
  @override
  void playAgain() => agains++;
  @override
  String? recordRound({
    required String gameId,
    required int stars,
    int? score,
  }) {
    recorded.add('$gameId:$stars:$score');
    return 'Streak: 2 days in a row';
  }
}

Widget _host(_Flow f, {VoidCallback? onDone, int? correct, int? total}) =>
    MaterialApp(
      home: Scaffold(
        body: RoundFlowScope(
          flow: f,
          child: RoundResults(
            gameId: 'g',
            stars: 2,
            score: 40,
            detail: '6 of 10 right',
            correct: correct,
            total: total,
            onDone: onDone ?? () {},
          ),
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

  testWidgets(
    'shows stars, score, streak and the next step; keeps the result once',
    (t) async {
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
    },
  );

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

  const same = NextTopicProposal(
    step: AutoStep('k', Difficulty.easy),
    activityTitle: 'Rounding',
    gameId: 'door_runner',
    gameTitle: 'Door runner',
    passed: Difficulty.easy,
    passedTitle: 'Place value',
  );
  const other = NextTopicProposal(
    step: AutoStep('k', Difficulty.medium),
    activityTitle: 'Rounding',
    gameId: 'balloon_pop',
    gameTitle: 'Balloon pop',
    sameGame: false,
    gameDone: true,
  );

  testWidgets(
    'a passed difficulty: ONE next-topic card with a countdown replaces Next game',
    (t) async {
      final f = _Flow()..up = same;
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byKey(NextTopicIds.card), findsOneWidget);
      expect(find.text('Next: Rounding, easy'), findsOneWidget);
      expect(find.text('Easy passed in Place value!'), findsOneWidget);
      expect(find.text('Starting in 5'), findsOneWidget);
      expect(find.byKey(RoundResultIds.next), findsNothing);
      expect(find.textContaining('Next game'), findsNothing);
      await t.tap(find.byKey(NextTopicIds.go));
      expect((f.ups, f.nexts), (1, 0));
      await t.pump(const Duration(seconds: 6));
    },
  );

  testWidgets('the countdown goes on by itself after 5 seconds, once', (
    t,
  ) async {
    final f = _Flow()..up = same;
    await t.pumpWidget(_host(f));
    await t.pump(const Duration(seconds: 3));
    expect(f.ups, 0);
    await t.pump(const Duration(seconds: 3));
    expect(f.ups, 1);
    await t.pump(const Duration(seconds: 6));
    expect(f.ups, 1);
  });

  testWidgets('Stop stops the clock and keeps the player here', (t) async {
    final f = _Flow()..up = same;
    await t.pumpWidget(_host(f));
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.byKey(NextTopicIds.stop));
    await t.pump(const Duration(seconds: 10));
    expect(f.stops, 1);
    expect(f.ups, 0);
    expect(find.text('Stopped'), findsOneWidget);
    expect(find.byKey(NextTopicIds.go), findsOneWidget);
  });

  testWidgets('game finished: says so and names the other game', (t) async {
    final f = _Flow()..up = other;
    await t.pumpWidget(_host(f));
    await t.pump(const Duration(milliseconds: 600));
    expect(
      find.text('You have done all the excitement in this game'),
      findsOneWidget,
    );
    expect(find.text('Next: Rounding, medium in Balloon pop'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('no proposal (nothing passed): the old Next game button stays', (
    t,
  ) async {
    final f = _Flow();
    await t.pumpWidget(_host(f, correct: 10, total: 10));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Next game: Memory match (Enter)'), findsOneWidget);
    expect(find.byKey(NextTopicIds.card), findsNothing);
  });

  testWidgets(
    'a phone on its side (844x390 window, 312 tall game area): result left, proposal and buttons right, all inside the window',
    (t) async {
      t.view.physicalSize = const Size(
        844,
        312,
      ); // the game area of a 844x390 window under the shell bars
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final f = _Flow()..up = same;
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(milliseconds: 600));
      for (final k in [
        NextTopicIds.go,
        NextTopicIds.stop,
        RoundResultIds.again,
        RoundResultIds.done,
      ]) {
        final r = t.getRect(find.byKey(k));
        expect(r.bottom, lessThanOrEqualTo(312), reason: '$k bottom');
        expect(r.top, greaterThanOrEqualTo(0));
      }
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 6));
    },
  );

  testWidgets('a phone upright (390x844): the card and the buttons fit', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final f = _Flow()..up = other;
    await t.pumpWidget(_host(f));
    await t.pump(const Duration(milliseconds: 600));
    expect(
      t.getRect(find.byKey(RoundResultIds.done)).bottom,
      lessThanOrEqualTo(844),
    );
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets(
    'turning the window (tall to short and back) mid-countdown neither restarts nor cancels it',
    (t) async {
      final f = _Flow()..up = same;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.view.physicalSize = const Size(390, 844);
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Starting in 3'), findsOneWidget);
      t.view.physicalSize = const Size(
        844,
        330,
      ); // a phone on its side: the side-by-side layout
      await t.pump();
      expect(
        t.getSize(find.byKey(RoundResultIds.panel)).width,
        greaterThan(500),
        reason: 'the side-by-side layout',
      );
      expect(
        find.text('Starting in 3'),
        findsOneWidget,
        reason: 'not restarted',
      );
      t.view.physicalSize = const Size(390, 844);
      await t.pump();
      expect(
        find.text('Starting in 3'),
        findsOneWidget,
        reason: 'not restarted',
      );
      await t.pump(const Duration(seconds: 3, milliseconds: 100));
      expect(f.ups, 1);
      await t.pump(const Duration(seconds: 10));
      expect(f.ups, 1);
    },
  );

  testWidgets(
    'the countdown goes on whatever else is pressed on the results (Play again is not a Stop)',
    (t) async {
      final f = _Flow()..up = same;
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(milliseconds: 600));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.sendKeyEvent(LogicalKeyboardKey.keyQ);
      await t.pump(const Duration(seconds: 5));
      expect(f.ups, 1);
    },
  );
}
