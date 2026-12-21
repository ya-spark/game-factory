import 'package:game_core/engine/engine.dart';
import 'package:flutter_test/flutter_test.dart';

ActivityOffer offer(String key, {int e = 25, int m = 25, int h = 25}) =>
    ActivityOffer(key, easy: e, medium: m, hard: h);

AutoProgress answers(AutoProgress p, String key, Difficulty d, String pattern) {
  for (final c in pattern.split('')) {
    p = p.answer(key, d, c == '1');
  }
  return p;
}

void main() {
  group('pass rule: 8 of any 10 consecutive', () {
    test('10 answers with 8 right pass; 7 right do not', () {
      var r = const DifficultyRecord();
      for (final c in '1111111100'.split('')) {
        r = r.answer(c == '1');
      }
      expect(r.complete, isTrue);
      var s = const DifficultyRecord();
      for (final c in '1111111000'.split('')) {
        s = s.answer(c == '1');
      }
      expect(s.complete, isFalse);
      expect(s.started, isTrue);
    });

    test('never passes before 10 answers, even with all right', () {
      var r = const DifficultyRecord();
      for (var i = 0; i < 9; i++) {
        r = r.answer(true);
        expect(r.complete, isFalse);
      }
      expect(r.answer(true).complete, isTrue);
    });

    test(
      'a sliding window: an early run of misses drops out of the window',
      () {
        var r = const DifficultyRecord();
        for (final c in '0000'.split('')) {
          r = r.answer(c == '1');
        }
        // 4 misses, then 8 right: the last 10 are 2 misses + 8 right = pass (it is not "from the start")
        for (var i = 0; i < 8; i++) {
          r = r.answer(true);
        }
        expect(r.complete, isTrue);
        expect(r.answered, 12);
      },
    );

    test('the window keeps only the last 10 answers', () {
      var r = const DifficultyRecord();
      for (var i = 0; i < 30; i++) {
        r = r.answer(i % 2 == 0); // 5 right in each 10: never passes
      }
      expect(r.complete, isFalse);
      expect(r.recent.length, kPassWindow);
      expect(r.answered, 30);
    });

    test('a complete difficulty stays complete (no demotion)', () {
      var r = const DifficultyRecord();
      for (var i = 0; i < 10; i++) {
        r = r.answer(true);
      }
      expect(r.complete, isTrue);
      for (var i = 0; i < 20; i++) {
        r = r.answer(false);
      }
      expect(r.complete, isTrue);
    });
  });

  group('offers: 20 questions per difficulty', () {
    test(
      'a difficulty under 20 is not offered; under 20 in easy offers nothing',
      () {
        expect(offer('a', m: 19).offers(Difficulty.medium), isFalse);
        expect(offer('a', m: 20).offers(Difficulty.medium), isTrue);
        final noEasy = offer('a', e: 19);
        expect(Difficulty.values.any(noEasy.offers), isFalse);
      },
    );
  });

  group('Auto select', () {
    final acts = [offer('a'), offer('b'), offer('c')];

    test('starts at the first activity not done at easy', () {
      expect(
        AutoSelect.next(acts, const AutoProgress()),
        const AutoStep('a', Difficulty.easy),
      );
      final p = answers(
        const AutoProgress(),
        'a',
        Difficulty.easy,
        '1111111111',
      );
      expect(AutoSelect.next(acts, p), const AutoStep('b', Difficulty.easy));
    });

    test('a half-done difficulty is resumed, not skipped', () {
      final p = answers(const AutoProgress(), 'a', Difficulty.easy, '1101');
      expect(AutoSelect.next(acts, p), const AutoStep('a', Difficulty.easy));
    });

    test('round robin: all easy, then all medium, then all hard', () {
      var p = const AutoProgress();
      final order = <AutoStep>[];
      for (var i = 0; i < 20; i++) {
        final s = AutoSelect.next(acts, p);
        if (s == null) break;
        order.add(s);
        p = answers(p, s.activityKey, s.difficulty, '1111111111');
      }
      expect(order, [
        const AutoStep('a', Difficulty.easy),
        const AutoStep('b', Difficulty.easy),
        const AutoStep('c', Difficulty.easy),
        const AutoStep('a', Difficulty.medium),
        const AutoStep('b', Difficulty.medium),
        const AutoStep('c', Difficulty.medium),
        const AutoStep('a', Difficulty.hard),
        const AutoStep('b', Difficulty.hard),
        const AutoStep('c', Difficulty.hard),
      ]);
      expect(AutoSelect.next(acts, p), isNull);
      expect(p.of('a').complete, isTrue);
    });

    test(
      'an activity with too few questions is skipped for that difficulty only',
      () {
        final list = [offer('a', m: 5), offer('b'), offer('thin', e: 3)];
        var p = const AutoProgress();
        final order = <AutoStep>[];
        for (var i = 0; i < 20; i++) {
          final s = AutoSelect.next(list, p);
          if (s == null) break;
          order.add(s);
          p = answers(p, s.activityKey, s.difficulty, '1111111111');
        }
        expect(
          order.map((s) => '${s.activityKey}/${s.difficulty.name}').toList(),
          ['a/easy', 'b/easy', 'b/medium', 'a/hard', 'b/hard'],
        );
      },
    );

    test('a hard difficulty opens only once medium is complete', () {
      final a = offer('a');
      expect(
        AutoSelect.isOpen(a, const ActivityProgress(), Difficulty.hard),
        isFalse,
      );
      final p = answers(
        const AutoProgress(),
        'a',
        Difficulty.medium,
        '1111111111',
      ).of('a');
      expect(AutoSelect.isOpen(a, p, Difficulty.hard), isTrue);
    });

    test('a year with nothing offered reports it, and has no next step', () {
      final none = [offer('x', e: 4, m: 4, h: 4)];
      expect(AutoSelect.nothingOffered(none), isTrue);
      expect(AutoSelect.next(none, const AutoProgress()), isNull);
    });

    test('tally counts complete activities per difficulty', () {
      final p = answers(
        const AutoProgress(),
        'a',
        Difficulty.easy,
        '1111111111',
      );
      final t = AutoSelect.tally(acts, p, Difficulty.easy);
      expect((t.done, t.total), (1, 3));
    });
  });

  group('a cleared harder difficulty settles the ones below (owner, 21 Dec 2026)', () {
    final acts = [offer('a'), offer('b'), offer('c')];
    const pass = '1111111111';

    test('hard cleared: easy and medium of that activity are covered, not complete', () {
      final p = answers(
        const AutoProgress(),
        'a',
        Difficulty.hard,
        pass,
      ).of('a');
      expect(p.covered(Difficulty.easy), isTrue);
      expect(p.covered(Difficulty.medium), isTrue);
      expect(p.covered(Difficulty.hard), isFalse);
      expect(p.easy.complete, isFalse);
      expect(p.settled(Difficulty.easy), isTrue);
    });

    test('medium cleared covers only easy; a completed easy stays complete, not covered', () {
      var p = answers(const AutoProgress(), 'a', Difficulty.medium, pass);
      expect(p.of('a').covered(Difficulty.easy), isTrue);
      expect(p.of('a').covered(Difficulty.hard), isFalse);
      p = answers(const AutoProgress(), 'b', Difficulty.easy, pass);
      p = answers(p, 'b', Difficulty.hard, pass);
      expect(p.of('b').easy.complete, isTrue);
      expect(p.of('b').covered(Difficulty.easy), isFalse);
      expect(p.of('b').covered(Difficulty.medium), isTrue);
    });

    test('Auto select never goes back to a covered difficulty', () {
      // Hard cleared in "a" (the player had fixed hard), then back to Auto select: "a" is skipped at easy and medium.
      var p = answers(const AutoProgress(), 'a', Difficulty.hard, pass);
      final order = <String>[];
      for (var i = 0; i < 20; i++) {
        final s = AutoSelect.next(acts, p);
        if (s == null) break;
        order.add('${s.activityKey}/${s.difficulty.name}');
        p = answers(p, s.activityKey, s.difficulty, pass);
      }
      expect(order, [
        'b/easy',
        'c/easy',
        'b/medium',
        'c/medium',
        'b/hard',
        'c/hard',
      ]);
    });

    test('medium cleared first: easy is skipped and hard is open', () {
      final p = answers(const AutoProgress(), 'a', Difficulty.medium, pass);
      expect(AutoSelect.isOpen(acts.first, p.of('a'), Difficulty.hard), isTrue);
      final done = answers(
        answers(p, 'b', Difficulty.easy, pass),
        'c',
        Difficulty.easy,
        pass,
      );
      expect(
        AutoSelect.next(acts, done),
        const AutoStep('b', Difficulty.medium),
      );
    });

    test(
      'a fixed lower difficulty skips activities where a harder one is cleared',
      () {
        final p = answers(const AutoProgress(), 'a', Difficulty.medium, pass);
        expect(
          AutoSelect.next(acts, p, only: Difficulty.easy),
          const AutoStep('b', Difficulty.easy),
        );
        expect(
          AutoSelect.next(acts, p, only: Difficulty.medium),
          const AutoStep('b', Difficulty.medium),
        );
      },
    );

    test(
      'a hand-picked activity starts at the lowest difficulty still needed',
      () {
        final p = answers(
          const AutoProgress(),
          'a',
          Difficulty.medium,
          pass,
        ).of('a');
        expect(AutoSelect.currentDifficulty(acts.first, p), Difficulty.hard);
        final all = answers(
          const AutoProgress(),
          'a',
          Difficulty.hard,
          pass,
        ).of('a');
        expect(AutoSelect.currentDifficulty(acts.first, all), Difficulty.hard);
      },
    );

    test('tally counts a covered difficulty as done', () {
      final p = answers(const AutoProgress(), 'a', Difficulty.hard, pass);
      final t = AutoSelect.tally(acts, p, Difficulty.easy);
      expect((t.done, t.total), (1, 3));
    });
  });

  group('a fixed difficulty is honoured (owner, 21 Dec 2026)', () {
    final acts = [offer('a'), offer('b')];

    test('Auto select with hard fixed starts at hard, never easy first', () {
      expect(
        AutoSelect.next(acts, const AutoProgress(), only: Difficulty.hard),
        const AutoStep('a', Difficulty.hard),
      );
      expect(
        AutoSelect.next(acts, const AutoProgress(), only: Difficulty.medium),
        const AutoStep('a', Difficulty.medium),
      );
    });

    test('the next-topic plan stays on the fixed difficulty', () {
      final p = answers(
        const AutoProgress(),
        'a',
        Difficulty.hard,
        '1111111111',
      );
      final plan = planNextTopic(
        current: GameOffers('g', 'G', acts),
        progress: p,
        titleOf: (k) => k,
        mode: DifficultyMode.hard,
      );
      expect(plan.step, const AutoStep('b', Difficulty.hard));
    });
  });

  group('save and read', () {
    test('round trip keeps windows, flags and counts; an empty activity is left out', () {
      var p = answers(
        const AutoProgress(),
        'maths/7/act_0001',
        Difficulty.easy,
        '1111111111',
      );
      p = answers(p, 'maths/7/act_0002', Difficulty.easy, '1011');
      final back = AutoProgress.parse(p.encode());
      expect(back.of('maths/7/act_0001').easy.complete, isTrue);
      expect(back.of('maths/7/act_0002').easy.recent, [
        true,
        false,
        true,
        true,
      ]);
      expect(back.of('maths/7/act_0002').easy.answered, 4);
      expect(back.of('maths/7/act_0003').started, isFalse);
    });

    test('bad data gives an empty progress, never an error', () {
      for (final raw in [
        null,
        '',
        'nope',
        '{}',
        '{"v":2,"a":{}}',
        '{"v":1,"a":5}',
        '{"v":1,"a":{"x":3}}',
      ]) {
        expect(AutoProgress.parse(raw).byActivity.length, lessThanOrEqualTo(1));
      }
      expect(
        AutoProgress.parse('{"v":1,"a":{"k":{"e":{"r":"1x1","n":-4}}}}')
            .of('k')
            .easy
            .recent,
        [true, true],
      );
    });
  });
}
