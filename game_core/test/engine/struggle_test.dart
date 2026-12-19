import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

PoolItem _pi(int n) => PoolItem(
  item: ContentItem({
    'id': 'q.$n',
    'seq': n,
    'difficulty': 1,
    'type': 'mcq',
    'explanation': 'e',
    'prompt': 'p$n',
    'options': ['a', 'b'],
    'correct': 0,
  }),
  packId: 'q',
  subject: 'maths',
  year: 7,
  topic: 't',
  skillKey: 'maths/7/a',
);

QuizSession _session(int n, {SessionRefill? refill}) => QuizSession(
  items: [for (var i = 0; i < n; i++) _pi(i)],
  progress: const ChildProgress(),
  packs: const [],
  rewardsConfig: const RewardsConfig(),
  today: 1,
  refill: refill,
);

ActivityOffer offer(String key) =>
    ActivityOffer(key, easy: 25, medium: 25, hard: 25);

void main() {
  group('struggle ladder', () {
    test('right answers pass and nothing is asked', () {
      final l = StruggleLadder(Difficulty.hard);
      for (var i = 0; i < 12; i++) {
        expect(l.answer(true).isNone, isTrue);
      }
    });

    test('nothing before kStruggleAfter answers, however many are wrong', () {
      final l = StruggleLadder(Difficulty.hard);
      for (var i = 0; i < kStruggleAfter - 1; i++) {
        expect(l.answer(false).isNone, isTrue);
      }
    });

    test('well short after kStruggleAfter: lower, hard to medium to easy', () {
      final l = StruggleLadder(Difficulty.hard);
      late StruggleAction a;
      for (var i = 0; i < kStruggleAfter; i++) {
        a = l.answer(false);
      }
      expect(a.kind, StruggleKind.lower);
      expect(a.to, Difficulty.medium);
      l.moveTo(Difficulty.medium);
      expect(l.answered, 0);
      for (var i = 0; i < kStruggleAfter; i++) {
        a = l.answer(i % 4 == 0); // 25 percent right
      }
      expect(a.kind, StruggleKind.lower);
      expect(a.to, Difficulty.easy);
    });

    test('at easy the ladder gives up', () {
      final l = StruggleLadder(Difficulty.easy);
      late StruggleAction a;
      for (var i = 0; i < kStruggleAfter; i++) {
        a = l.answer(false);
      }
      expect(a.kind, StruggleKind.giveUp);
    });

    test('close to a pass (6 or 7 of 10) is not struggling: ten more answers, then look again', () {
      final l = StruggleLadder(Difficulty.easy);
      // alternate so the last ten always hold 7 right
      final pattern = [true, true, false];
      late StruggleAction a;
      for (var i = 0; i < kStruggleAfter; i++) {
        a = l.answer(pattern[i % 3]);
      }
      expect(l.rightInWindow >= kStruggleClose, isTrue);
      expect(a.isNone, isTrue);
      // then a bad ten
      for (var i = 0; i < kPassWindow; i++) {
        a = l.answer(false);
      }
      expect(a.kind, StruggleKind.giveUp);
    });

    test('a pass at any time ends the question without a ladder step', () {
      final l = StruggleLadder(Difficulty.medium);
      for (var i = 0; i < 15; i++) {
        l.answer(false);
      }
      late StruggleAction a;
      for (var i = 0; i < 10; i++) {
        a = l.answer(true);
      }
      expect(a.isNone, isTrue);
    });

    test('snooze asks again after kStruggleAfter more answers', () {
      final l = StruggleLadder(Difficulty.hard);
      for (var i = 0; i < kStruggleAfter; i++) {
        l.answer(false);
      }
      l.snooze();
      for (var i = 0; i < kStruggleAfter - 1; i++) {
        expect(l.answer(false).isNone, isTrue);
      }
      expect(l.answer(false).kind, StruggleKind.lower);
    });
  });

  group('struggling mark', () {
    test('marked, saved, loaded and cleared by a pass', () {
      var p = const AutoProgress();
      for (var i = 0; i < 20; i++) {
        p = p.answer('a', Difficulty.easy, false);
      }
      p = p.markStruggling('a', Difficulty.easy);
      expect(p.isStruggling('a', Difficulty.easy), isTrue);
      expect(p.of('a').struggling, isTrue);
      final back = AutoProgress.parse(p.encode());
      expect(back.isStruggling('a', Difficulty.easy), isTrue);
      for (var i = 0; i < 10; i++) {
        back.answer('a', Difficulty.easy, true);
      }
      var q = back;
      for (var i = 0; i < 10; i++) {
        q = q.answer('a', Difficulty.easy, true);
      }
      expect(q.of('a').easy.complete, isTrue);
      expect(q.isStruggling('a', Difficulty.easy), isFalse);
    });

    test(
      'Auto select plays the others first and retries the struggling one later',
      () {
        final offers = [offer('a'), offer('b'), offer('c')];
        var p = const AutoProgress().markStruggling('a', Difficulty.easy);
        expect(
          AutoSelect.next(offers, p),
          const AutoStep('b', Difficulty.easy),
        );
        // b and c passed at easy: medium of b is next, a (struggling easy) still waits
        for (final k in ['b', 'c']) {
          for (var i = 0; i < 10; i++) {
            p = p.answer(k, Difficulty.easy, true);
          }
        }
        expect(
          AutoSelect.next(offers, p),
          const AutoStep('b', Difficulty.medium),
        );
        // nothing else left: the struggling one comes back
        for (final k in ['b', 'c']) {
          for (final d in [Difficulty.medium, Difficulty.hard]) {
            for (var i = 0; i < 10; i++) {
              p = p.answer(k, d, true);
            }
          }
        }
        expect(
          AutoSelect.next(offers, p),
          const AutoStep('a', Difficulty.easy),
        );
        expect(AutoSelect.finished(offers, p), isFalse);
      },
    );

    test('exclude leaves out the activity just given up', () {
      final offers = [offer('a'), offer('b')];
      expect(
        AutoSelect.next(offers, const AutoProgress(), exclude: {'a'}),
        const AutoStep('b', Difficulty.easy),
      );
      // when only the excluded one is left, nothing is returned
      expect(
        AutoSelect.next([offer('a')], const AutoProgress(), exclude: {'a'}),
        isNull,
      );
    });
  });

  group('endless session', () {
    test('a plain session does not extend', () {
      final s = _session(3);
      expect(s.endless, isFalse);
      expect(s.extend(), 0);
    });

    test('replaceQueue drops the unasked questions and asks again', () {
      var fresh = 100;
      final s = _session(
        10,
        refill: (count, avoid) => [
          for (var i = 0; i < count; i++) _pi(fresh++),
        ],
      );
      s.answer(correct: true);
      s.answer(correct: true);
      expect(s.queueEpoch, 0);
      expect(s.replaceQueue(count: 4), 4);
      expect(s.queueEpoch, 1);
      expect(s.items.length, 6);
      expect(s.current!.id, 'q.100');
    });

    test('extend adds questions and never repeats one of the last ten', () {
      var next = 100;
      final s = _session(
        10,
        refill: (count, avoid) {
          // a pool of 25 where ids repeat; the refill honours the avoid set
          final out = <PoolItem>[];
          var n = 0;
          while (out.length < count && n < 25) {
            final id = 'q.${(next + n) % 25}';
            if (!avoid.contains(id)) out.add(_pi((next + n) % 25));
            n++;
          }
          next += n;
          return out;
        },
      );
      for (var i = 0; i < 10; i++) {
        s.answer(correct: true);
      }
      expect(s.finished, isTrue);
      expect(s.extend(), 10);
      expect(s.finished, isFalse);
      final asked = <String>[];
      for (var round = 0; round < 6; round++) {
        while (!s.finished) {
          asked.add(s.current!.id);
          s.answer(correct: false);
        }
        expect(s.extend(), greaterThan(0));
      }
      for (var i = 0; i < asked.length; i++) {
        final from = i - 10 < 0 ? 0 : i - 10;
        expect(
          asked.sublist(from, i).contains(asked[i]),
          isFalse,
          reason: 'repeat at $i',
        );
      }
    });
  });
}
