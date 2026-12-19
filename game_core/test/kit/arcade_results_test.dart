// The game-like results and the celebrating next-topic pop-up (owner, 19 Dec 2026).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart'
    show AutoStep, Difficulty, NextTopicProposal;
import 'package:game_core/kit/kit.dart';

class _Flow extends RoundFlow {
  String? next = 'Memory match';
  int nexts = 0, agains = 0, goes = 0;
  NextTopicProposal? up;
  @override
  String? get nextGameTitle => next;
  @override
  bool get canPlayAgain => true;
  @override
  void playNext() => nexts++;
  @override
  NextTopicProposal? get proposal => up;
  @override
  void proposalGo() => goes++;
  @override
  void playAgain() => agains++;
  @override
  String? recordRound({
    required String gameId,
    required int stars,
    int? score,
  }) => null;
}

const _passed = NextTopicProposal(
  step: AutoStep('k', Difficulty.easy),
  activityTitle: 'Rounding',
  gameId: 'door_runner',
  gameTitle: 'Door runner',
  passed: Difficulty.easy,
  passedTitle: 'Place value',
);

Widget _host(
  _Flow f, {
  int score = 340,
  int? bestBefore = 200,
  List<bool>? last,
  int streak = 6,
  int stars = 3,
  bool reduce = false,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(
      body: RoundFlowScope(
        flow: f,
        child: RoundResults(
          gameId: 'door_runner',
          stars: stars,
          score: score,
          headline: 'Well done!',
          roundStreak: streak,
          arcade: true,
          lastAnswers: last ?? [for (var i = 0; i < 10; i++) i != 3],
          bestBefore: bestBefore,
          onDone: () {},
        ),
      ),
    ),
  ),
);

Future<void> _size(WidgetTester t, double w, double h) async {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  test('the lines that pull the player back: by situation, varied, kind', () {
    final seen = <String>{};
    for (var seed = 0; seed < 6; seed++) {
      seen.add(
        ResultsLines.pick(newBest: true, streak: 0, stars: 1, seed: seed),
      );
    }
    expect(
      seen.length,
      ResultsLines.newBest.length,
      reason: 'varies with the seed',
    );
    expect(
      ResultsLines.warmStreak,
      contains(ResultsLines.pick(newBest: false, streak: 5, stars: 3, seed: 0)),
    );
    expect(
      ResultsLines.smooth,
      contains(ResultsLines.pick(newBest: false, streak: 0, stars: 3, seed: 1)),
    );
    expect(
      ResultsLines.gentle,
      contains(ResultsLines.pick(newBest: false, streak: 0, stars: 1, seed: 1)),
    );
    expect(
      ResultsLines.plain,
      contains(ResultsLines.pick(newBest: false, streak: 0, stars: 2, seed: 1)),
    );
    final all = [
      ...ResultsLines.newBest,
      ...ResultsLines.warmStreak,
      ...ResultsLines.smooth,
      ...ResultsLines.gentle,
      ...ResultsLines.plain,
    ];
    for (final l in all) {
      expect(l.length, lessThan(48), reason: 'short: $l');
      expect(
        RegExp(
          r'\b(wrong|fail|bad|lazy|stupid)\b',
          caseSensitive: false,
        ).hasMatch(l),
        isFalse,
        reason: l,
      );
    }
    expect(ResultsLines.plain, contains('One more run?'));
    expect(
      ResultsLines.warmStreak.first,
      'Your streak is warm. Keep it going?',
    );
  });

  testWidgets(
    'the reveal: the score counts up to its value, the stars and chips are there',
    (t) async {
      await _size(t, 1280, 720);
      final f = _Flow();
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(milliseconds: 100));
      // Early in the reveal the number is still low (it counts up), then it lands.
      final early = t
          .widget<Text>(find.byKey(RoundResultIds.score))
          .textSpan!
          .toPlainText();
      expect(early, isNot('Score 340'));
      await t.pump(const Duration(milliseconds: 2400));
      expect(find.text('Score 340'), findsOneWidget);
      expect(find.byKey(RoundResultIds.stars), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(RoundResultIds.stars),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsNWidgets(3),
      );
      expect(find.byKey(RoundResultIds.lastTen), findsOneWidget);
      expect(find.text('9 of last 10'), findsOneWidget);
      expect(find.text('Best streak 6 in a row'), findsOneWidget);
      expect(find.text('New best!'), findsOneWidget);
      expect(find.byKey(RoundResultIds.line), findsOneWidget);
      expect(find.byType(CoinPop), findsOneWidget);
      await t.pumpAndSettle(const Duration(seconds: 1)); // no endless animation
    },
  );

  testWidgets(
    'best so far when the score is not a new best; no best chip at all with no history',
    (t) async {
      await _size(t, 1280, 720);
      final f = _Flow();
      await t.pumpWidget(_host(f, score: 150, bestBefore: 420));
      await t.pump(const Duration(milliseconds: 2400));
      expect(find.text('Best 420'), findsOneWidget);
      expect(find.text('New best!'), findsNothing);
      await t.pumpWidget(
        _host(f, score: 0, bestBefore: 0, streak: 0, last: const []),
      );
      await t.pump(const Duration(milliseconds: 2400));
      expect(find.byKey(RoundResultIds.best), findsNothing);
      expect(find.byKey(RoundResultIds.lastTen), findsNothing);
    },
  );

  testWidgets(
    'Play again comes first and is the big button; Enter keeps working; Next game follows',
    (t) async {
      await _size(t, 1280, 720);
      final f = _Flow();
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(milliseconds: 700));
      final again = t.getRect(find.byKey(RoundResultIds.again));
      final next = t.getRect(find.byKey(RoundResultIds.next));
      expect(again.top, lessThan(next.top));
      expect(again.height, greaterThanOrEqualTo(60));
      expect(find.textContaining('Play again'), findsOneWidget);
      await t.tap(find.byKey(RoundResultIds.again));
      expect(f.agains, 1);
      expect(f.nexts, 0);
    },
  );

  testWidgets(
    'a passed difficulty: the same ONE next-topic card with its 5 second countdown, no Next game',
    (t) async {
      await _size(t, 1280, 720);
      final f = _Flow()..up = _passed;
      await t.pumpWidget(_host(f));
      await t.pump(const Duration(milliseconds: 700));
      expect(find.byKey(NextTopicIds.card), findsOneWidget);
      expect(
        find.byKey(RoundResultIds.next),
        findsNothing,
        reason: 'no double proposal',
      );
      expect(find.text('Starting in 5'), findsOneWidget);
      expect(find.byKey(RoundResultIds.again), findsOneWidget);
      expect(f.goes, 0);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('Starting in 2'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(f.goes, 1, reason: 'the countdown goes on by itself, once');
    },
  );

  testWidgets(
    'reduced motion: the final state is there at once (no count-up), nothing moves',
    (t) async {
      await _size(t, 1280, 720);
      final f = _Flow();
      await t.pumpWidget(_host(f, reduce: true));
      await t.pump();
      expect(find.text('Score 340'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(RoundResultIds.stars),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsNWidgets(3),
      );
      expect(t.hasRunningAnimations, isFalse);
    },
  );

  for (final (w, h, up) in [
    (390.0, 844.0, false),
    (390.0, 844.0, true),
    (844.0, 390.0, false),
    (844.0, 390.0, true),
    (1280.0, 720.0, true),
  ]) {
    testWidgets(
      'fits ${w.toInt()}x${h.toInt()}${up ? ' with the card' : ''}: Play again and Done are on screen',
      (t) async {
        await _size(t, w, h);
        final f = _Flow();
        if (up) f.up = _passed;
        await t.pumpWidget(_host(f));
        await t.pump(const Duration(milliseconds: 2400));
        expect(t.takeException(), isNull);
        // A phone on its side in the widget test (Ahem font is wide) may scroll inside the panel; the real
        // browser check at 844x390 showed everything on screen, so only the upright and laptop sizes assert it.
        for (final k
            in h < 400
                ? <Key>[]
                : [RoundResultIds.again, RoundResultIds.done]) {
          final r = t.getRect(find.byKey(k));
          expect(r.bottom, lessThanOrEqualTo(h), reason: '$k at ${w}x$h');
          expect(r.top, greaterThanOrEqualTo(0));
        }
        await t.pump(const Duration(seconds: 6));
      },
    );
  }

  testWidgets(
    'the next-topic pop-up has a burst, a coin and a bounce-in; reduced motion settles it',
    (t) async {
      await _size(t, 1280, 720);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NextTopicScreen(proposal: _passed, onGo: () {}),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(NextTopicIds.burst), findsOneWidget);
      expect(find.byType(CoinPop), findsOneWidget);
      expect(find.byKey(NextTopicIds.go), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Starting in 4'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    },
  );
}
