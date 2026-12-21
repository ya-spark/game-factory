import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';

ActivityOffer offer(String key, {int e = 25, int m = 25, int h = 25}) =>
    ActivityOffer(key, easy: e, medium: m, hard: h);

AutoProgress pass(AutoProgress p, String key, Difficulty d) {
  for (var i = 0; i < 10; i++) {
    p = p.answer(key, d, true);
  }
  return p;
}

String title(String k) => 'T-$k';

void main() {
  final a = offer('a'), b = offer('b'), c = offer('c');
  final game = GameOffers('door', 'Door runner', [a, b]);
  final learn = GameOffers('quiz', 'Learn', [a, b, c]);

  group('difficulty selector', () {
    test('Auto select has no fixed difficulty, the others do', () {
      expect(DifficultyMode.auto.fixed, isNull);
      expect(DifficultyMode.easy.fixed, Difficulty.easy);
      expect(DifficultyMode.hard.fixed, Difficulty.hard);
      expect(DifficultyMode.parse('medium'), DifficultyMode.medium);
      expect(DifficultyMode.parse('junk'), DifficultyMode.auto);
      expect(DifficultyMode.parse(null), DifficultyMode.auto);
    });

    test('a fixed difficulty walks only that difficulty and ignores the gate below', () {
      final p = const AutoProgress();
      expect(
        AutoSelect.next([a, b], p, only: Difficulty.hard),
        const AutoStep('a', Difficulty.hard),
      );
      final p2 = pass(p, 'a', Difficulty.hard);
      expect(
        AutoSelect.next([a, b], p2, only: Difficulty.hard),
        const AutoStep('b', Difficulty.hard),
      );
      final p3 = pass(p2, 'b', Difficulty.hard);
      expect(AutoSelect.next([a, b], p3, only: Difficulty.hard), isNull);
      expect(AutoSelect.finished([a, b], p3, only: Difficulty.hard), isTrue);
      // hard cleared everywhere: easy and medium are no longer needed (owner, 21 Dec 2026), so the circle is done too
      expect(AutoSelect.finished([a, b], p3), isTrue);
    });

    test(
      'currentDifficulty: lowest offered not complete, else the highest',
      () {
        var p = const ActivityProgress();
        expect(AutoSelect.currentDifficulty(a, p), Difficulty.easy);
        for (var i = 0; i < 10; i++) {
          p = p.answer(Difficulty.easy, true);
        }
        expect(AutoSelect.currentDifficulty(a, p), Difficulty.medium);
        expect(
          AutoSelect.currentDifficulty(a, p, fixed: Difficulty.hard),
          Difficulty.hard,
        );
        expect(
          AutoSelect.currentDifficulty(
            offer('x', h: 3),
            p,
            fixed: Difficulty.hard,
          ),
          isNull,
        );
        for (final d in [Difficulty.medium, Difficulty.hard]) {
          for (var i = 0; i < 10; i++) {
            p = p.answer(d, true);
          }
        }
        expect(AutoSelect.currentDifficulty(a, p), Difficulty.hard);
        expect(AutoSelect.currentDifficulty(offer('y', e: 5), p), isNull);
      },
    );
  });

  group('next topic is tied to the game', () {
    test('walks only the activities this game supports, in order', () {
      final p = pass(const AutoProgress(), 'a', Difficulty.easy);
      final plan = planNextTopic(
        current: game,
        others: [learn],
        progress: p,
        titleOf: title,
      );
      // c is only in Learn: the game never asks for it
      expect(plan.step, const AutoStep('b', Difficulty.easy));
      expect(plan.gameId, 'door');
      expect(plan.sameGame, isTrue);
      expect(plan.gameDone, isFalse);
      expect(plan.activityTitle, 'T-b');
    });

    test('stays in the game and moves up when easy is done for all', () {
      var p = pass(const AutoProgress(), 'a', Difficulty.easy);
      p = pass(p, 'b', Difficulty.easy);
      final plan = planNextTopic(
        current: game,
        others: [learn],
        progress: p,
        titleOf: title,
      );
      expect(plan.step, const AutoStep('a', Difficulty.medium));
      expect(plan.sameGame, isTrue);
    });

    test('a game with fewer than 20 questions in a difficulty skips it', () {
      final thin = GameOffers('g', 'G', [offer('a', m: 10), offer('b', m: 10)]);
      var p = pass(const AutoProgress(), 'a', Difficulty.easy);
      p = pass(p, 'b', Difficulty.easy);
      final plan = planNextTopic(current: thin, progress: p, titleOf: title);
      expect(plan.step, const AutoStep('a', Difficulty.hard));
    });

    test('everything done in the game: says so and proposes another game, Learn last', () {
      var p = const AutoProgress();
      for (final k in ['a', 'b']) {
        for (final d in Difficulty.values) {
          p = pass(p, k, d);
        }
      }
      final other = GameOffers('cloze', 'Cloze fix', [offer('c')]);
      final plan = planNextTopic(
        current: game,
        others: [other, learn],
        progress: p,
        titleOf: title,
      );
      expect(plan.gameDone, isTrue);
      expect(plan.sameGame, isFalse);
      expect(plan.gameId, 'cloze');
      expect(plan.step, const AutoStep('c', Difficulty.easy));
    });

    test(
      'progress is shared across games: a pass in Learn counts in the game',
      () {
        // passed in Learn (same keys): the game does not ask for it again
        final p = pass(const AutoProgress(), 'a', Difficulty.easy);
        final plan = planNextTopic(current: game, progress: p, titleOf: title);
        expect(plan.step, const AutoStep('b', Difficulty.easy));
      },
    );

    test('nothing left anywhere: gameDone and no step', () {
      var p = const AutoProgress();
      for (final k in ['a', 'b', 'c']) {
        for (final d in Difficulty.values) {
          p = pass(p, k, d);
        }
      }
      final plan = planNextTopic(
        current: game,
        others: [learn],
        progress: p,
        titleOf: title,
      );
      expect(plan.everythingDone, isTrue);
      expect(plan.gameDone, isTrue);
    });

    test(
      'a hard-set difficulty stays fixed, also when moving to another game',
      () {
        var p = pass(const AutoProgress(), 'a', Difficulty.medium);
        p = pass(p, 'b', Difficulty.medium);
        final plan = planNextTopic(
          current: game,
          others: [learn],
          progress: p,
          titleOf: title,
          mode: DifficultyMode.medium,
        );
        expect(plan.gameDone, isTrue);
        expect(plan.gameId, 'quiz');
        expect(plan.step, const AutoStep('c', Difficulty.medium));
      },
    );

    test('a game that supports nothing is not "done"', () {
      final none = GameOffers('g', 'G', [offer('a', e: 3)]);
      final plan = planNextTopic(
        current: none,
        others: [learn],
        progress: const AutoProgress(),
        titleOf: title,
      );
      expect(plan.gameDone, isFalse);
      expect(plan.gameId, 'quiz');
    });
  });

  group('also plays this topic', () {
    test('lists the other games that support it, in the given order', () {
      final supports = {
        'door': {'a', 'b'},
        'cloze': {'a'},
        'quiz': {'a', 'b', 'c'},
      };
      expect(
        gamesSupporting(
          'a',
          supports,
          order: ['door', 'cloze', 'quiz'],
          except: 'door',
        ),
        ['cloze', 'quiz'],
      );
      expect(
        gamesSupporting(
          'c',
          supports,
          order: ['door', 'cloze', 'quiz'],
          except: 'quiz',
        ),
        isEmpty,
      );
    });
  });
}
