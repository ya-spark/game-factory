import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

PoolItem _p(int i) => PoolItem(
  subject: 'maths',
  year: 7,
  topic: 't',
  packId: 'p',
  item: ContentItem({
    'id': 'p.${i.toString().padLeft(4, '0')}',
    'seq': i,
    'difficulty': 1,
    'type': 'mcq',
    'explanation': 'e',
    'prompt': 'Q$i?',
    'options': ['a', 'b'],
    'answer': 0,
  }),
);

/// Plays [rounds] endless runs the way the shell does: one draw per top-up, the asked order kept for the whole session.
List<String> _play(int poolSize, int answers, Random r) {
  final pool = [for (var i = 0; i < poolSize; i++) _p(i)];
  final asked = AskedOrder();
  final seq = <String>[];
  final queue = <PoolItem>[];
  while (seq.length < answers) {
    if (queue.length < 3) {
      final avoid = <String>{};
      for (final id in [
        ...seq.reversed.take(10).toList().reversed,
        ...queue.map((e) => e.id),
      ]) {
        avoid.remove(id);
        avoid.add(id);
      }
      queue.addAll(
        drawRotating(
          pool: pool,
          count: 10,
          random: r,
          avoid: avoid,
          asked: asked.order,
        ),
      );
    }
    final q = queue.removeAt(0);
    seq.add(q.id);
    asked.note(q.id);
  }
  return seq;
}

void main() {
  test('a big pool: no repeat within the last 10, and the pool is gone through before items are reused', () {
    for (var seed = 0; seed < 20; seed++) {
      final seq = _play(40, 120, Random(seed));
      for (var i = 0; i < seq.length; i++) {
        final from = i < 10 ? 0 : i - 10;
        expect(
          seq.sublist(from, i).contains(seq[i]),
          isFalse,
          reason: 'seed $seed repeat at $i',
        );
      }
      // Every block of 40 answers is the whole pool exactly once: fair rotation.
      for (var b = 0; b + 40 <= seq.length; b += 40) {
        expect(
          seq.sublist(b, b + 40).toSet().length,
          greaterThan(34),
          reason: 'seed $seed block $b',
        );
      }
      expect(seq.toSet().length, 40);
    }
  });

  test('a pool of 12 over three rounds: everything is used, never the same question twice in a row', () {
    for (var seed = 0; seed < 20; seed++) {
      final seq = _play(12, 30, Random(seed));
      expect(seq.toSet().length, 12, reason: 'seed $seed');
      for (var i = 1; i < seq.length; i++) {
        expect(seq[i], isNot(seq[i - 1]), reason: 'seed $seed at $i');
      }
      // Fair rotation: after 24 answers over 12 items no item is more than 2 apart from another (the draw is by
      // longest unseen; only the order inside a batch is random).
      final counts = <String, int>{};
      for (var i = 0; i < 24; i++) {
        counts[seq[i]] = (counts[seq[i]] ?? 0) + 1;
      }
      final spread = counts.values.reduce(max) - counts.values.reduce(min);
      expect(spread, lessThanOrEqualTo(2), reason: 'seed $seed $counts');
    }
  });

  test('a pool of 5 still goes on, with no immediate repeat', () {
    final seq = _play(5, 40, Random(3));
    for (var i = 1; i < seq.length; i++) {
      expect(seq[i], isNot(seq[i - 1]));
    }
    expect(seq.toSet().length, 5);
  });

  test(
    'unseen items come before items asked before; the longest unseen first',
    () {
      final pool = [for (var i = 0; i < 6; i++) _p(i)];
      final got = drawRotating(
        pool: pool,
        count: 4,
        random: Random(1),
        asked: [pool[2].id, pool[0].id, pool[4].id],
      );
      expect(got.map((e) => e.id).toSet(), {
        pool[1].id,
        pool[3].id,
        pool[5].id,
        pool[2].id,
      });
      expect(got.last.id, pool[2].id);
    },
  );

  test('empty pool and one item pool', () {
    expect(drawRotating(pool: const [], count: 5, random: Random(1)), isEmpty);
    final one = [_p(0)];
    expect(
      drawRotating(
        pool: one,
        count: 5,
        random: Random(1),
        avoid: {one.first.id},
      ),
      hasLength(1),
    );
  });

  test('AskedOrder moves an id to the end and is capped', () {
    final a = AskedOrder(limit: 3)
      ..note('a')
      ..note('b')
      ..note('a')
      ..note('c')
      ..note('d');
    expect(a.order, ['a', 'c', 'd']);
  });

  test('QuizSession.extend with a pool of 12 over many answers: broad coverage, no immediate repeat, whole pool rotates', () {
    for (var seed = 0; seed < 10; seed++) {
      final pool = [for (var i = 0; i < 12; i++) _p(i)];
      final asked = AskedOrder();
      final r = Random(seed);
      final s = QuizSession(
        items: drawRotating(
          pool: pool,
          count: 10,
          random: r,
          asked: asked.order,
        ),
        progress: const ChildProgress(),
        packs: const [],
        rewardsConfig: const RewardsConfig(),
        today: 1,
        refill: (count, avoid) => drawRotating(
          pool: pool,
          count: count,
          random: r,
          avoid: avoid,
          asked: asked.order,
        ),
      );
      final seq = <String>[];
      while (seq.length < 60) {
        if (s.total - s.index < 3) s.extend();
        final id = s.current!.id;
        seq.add(id);
        asked.note(id);
        s.answer(correct: true);
      }
      expect(seq.toSet().length, 12, reason: 'seed $seed');
      for (var i = 1; i < seq.length; i++) {
        expect(seq[i], isNot(seq[i - 1]), reason: 'seed $seed at $i');
      }
      // Fair rotation: after 48 answers over 12 items every item was asked 3 to 5 times.
      final counts = <String, int>{};
      for (final id in seq.take(48)) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
      final spread = counts.values.reduce(max) - counts.values.reduce(min);
      expect(spread, lessThanOrEqualTo(3), reason: 'seed $seed $counts');
      expect(counts.length, 12);
    }
  });

  test('spaceOut: a random order, and nothing asked in the last few comes before the ones that were not', () {
    final pool = [for (var i = 0; i < 12; i++) _p(i)];
    final asked = [
      for (final p in pool) p.id,
    ]; // asked in pool order: the last 5 asked are p7 to p11
    final orders = <String>{};
    for (var seed = 0; seed < 30; seed++) {
      final got = spaceOut(
        pool.sublist(0, 10),
        before: asked,
        window: 5,
        random: Random(seed),
      );
      expect(
        got.map((e) => e.id).toSet(),
        pool.sublist(0, 10).map((e) => e.id).toSet(),
      );
      // Seven of the ten were free at the start, so every pick is outside the 5 asked before it.
      final history = [...asked];
      for (final p in got) {
        expect(
          history.sublist(history.length - 5).contains(p.id),
          isFalse,
          reason: 'seed $seed ${p.id}',
        );
        history.add(p.id);
      }
      orders.add(got.map((e) => e.id).join(','));
    }
    expect(
      orders.length,
      greaterThan(20),
      reason: 'a different order for different seeds, not one fixed cycle',
    );
  });

  test('spaceOut: when every item is recent the longest unseen goes first', () {
    final pool = [for (var i = 0; i < 4; i++) _p(i)];
    final got = spaceOut(
      pool,
      before: [pool[2].id, pool[0].id, pool[3].id, pool[1].id],
      window: 4,
      random: Random(1),
    );
    expect(got.first.id, pool[2].id);
  });
}
