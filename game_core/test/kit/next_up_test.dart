import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/kit/kit.dart';

const _a = NextUpActivity('maths/7/a', 'Activity A');
const _b = NextUpActivity('maths/7/b', 'Activity B');
const _c = NextUpActivity('maths/7/c', 'Activity C');
const _d = NextUpActivity('maths/7/d', 'Activity D');
const _door = NextUpGame('door_runner', 'Door runner');
const _balloon = NextUpGame('balloon_pop', 'Balloon pop');
const _tug = NextUpGame('tug_of_war', 'Tug of war');

/// Which game can run which activity.
bool Function(String, String) _can(Map<String, Set<String>> m) =>
    (g, a) => m[g]?.contains(a) ?? false;

void main() {
  group('roundPassed: 8 of 10', () {
    test('8 of 10 passes, 7 of 10 does not', () {
      expect(roundPassed(correct: 8, total: 10), isTrue);
      expect(roundPassed(correct: 10, total: 10), isTrue);
      expect(roundPassed(correct: 7, total: 10), isFalse);
      expect(roundPassed(correct: 0, total: 0), isFalse);
    });
    test('a shorter round passes on the same share, from 5 answers', () {
      expect(roundPassed(correct: 4, total: 5), isTrue);
      expect(roundPassed(correct: 3, total: 5), isFalse);
      expect(
        roundPassed(correct: 3, total: 3),
        isFalse,
        reason: 'too few answers',
      );
    });
  });

  group('proposeNextUp', () {
    final order = [_a, _b, _c, _d];

    test('the next activity the SAME game can run, in activity order', () {
      final p = proposeNextUp(
        game: _door,
        current: _a,
        order: order,
        done: (_) => false,
        canRun: _can({
          'door_runner': {_b.key, _c.key},
        }),
        others: [_balloon],
      )!;
      expect(
        (p.activity.key, p.game.id, p.sameGame),
        (_b.key, 'door_runner', true),
      );
    });

    test('skips an activity the game cannot run and one that is done', () {
      final p = proposeNextUp(
        game: _door,
        current: _a,
        order: order,
        done: (k) => k == _c.key,
        canRun: _can({
          'door_runner': {_b.key, _c.key, _d.key},
          'balloon_pop': {_b.key},
        }),
        others: [_balloon],
      );
      // B is runnable in door runner, so the same game still wins over Balloon pop.
      expect((p!.activity.key, p.sameGame), (_b.key, true));
      final q = proposeNextUp(
        game: _door,
        current: _a,
        order: order,
        done: (k) => k == _b.key || k == _c.key,
        canRun: _can({
          'door_runner': {_b.key, _c.key, _d.key},
        }),
      );
      expect((q!.activity.key, q.sameGame), (_d.key, true));
    });

    test('wraps round to the start of the year, never proposes the current activity', () {
      final p = proposeNextUp(
        game: _door,
        current: _d,
        order: order,
        done: (_) => false,
        canRun: _can({
          'door_runner': {_a.key, _d.key},
        }),
      );
      expect(p!.activity.key, _a.key);
    });

    test('only when the same game has nothing: an activity in ANOTHER game, the first in activity order', () {
      final p = proposeNextUp(
        game: _door,
        current: _a,
        order: order,
        done: (_) => false,
        canRun: _can({
          'door_runner': {_a.key},
          'balloon_pop': {_c.key},
          'tug_of_war': {_b.key, _c.key},
        }),
        others: [_balloon, _tug],
      )!;
      expect(
        (p.activity.key, p.game.id, p.sameGame),
        (_b.key, 'tug_of_war', false),
      );
    });

    test('the other game is the first of the others that can run it', () {
      final p = proposeNextUp(
        game: _door,
        current: _a,
        order: order,
        done: (_) => false,
        canRun: _can({
          'balloon_pop': {_b.key},
          'tug_of_war': {_b.key},
        }),
        others: [_balloon, _tug],
      )!;
      expect((p.game.id, p.sameGame), ('balloon_pop', false));
    });

    test('nothing left gives null', () {
      expect(
        proposeNextUp(
          game: _door,
          current: _a,
          order: order,
          done: (_) => true,
          canRun: _can({
            'door_runner': {_b.key},
          }),
          others: [_balloon],
        ),
        isNull,
      );
      expect(
        proposeNextUp(
          game: _door,
          current: _a,
          order: const [],
          done: (_) => false,
          canRun: (_, _) => true,
        ),
        isNull,
      );
    });

    test(
      'a mixed round (no current activity) starts at the top of the year',
      () {
        final p = proposeNextUp(
          game: _door,
          current: null,
          order: order,
          done: (_) => false,
          canRun: _can({
            'door_runner': {_a.key, _b.key},
          }),
        );
        expect(p!.activity.key, _a.key);
      },
    );
  });
}
