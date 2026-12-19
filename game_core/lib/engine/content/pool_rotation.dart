/// Fair draws from a pool of questions (owner, 19 Dec 2026): the whole playable pool is used, every question comes
/// round before any is used again, and none repeats within the last 10 (the pass rule window) while the pool is big enough.
/// Pure Dart.
library;

import 'dart:math';

import 'progress.dart';

/// Draws up to [count] items from [pool] for an endless run.
///
///  * [avoid] are the ids asked or queued lately (oldest first; a `Set` keeps insertion order). None of them is drawn,
///    as long as that leaves enough items. A pool smaller than the window (or a window that leaves too few) lets the
///    OLDEST ids of [avoid] go first, but always keeps the newest one out, so a question never comes twice in a row.
///  * [asked] is the order the student met questions over the whole session, oldest first. Items never asked come
///    first (random order), then the ones asked longest ago: the pool is gone through before anything is reused.
///  * The drawn items come back in a random order that keeps repeats apart ([spaceOut]).
List<PoolItem> drawRotating({
  required List<PoolItem> pool,
  required int count,
  required Random random,
  Set<String> avoid = const {},
  List<String> asked = const [],
}) {
  if (count <= 0 || pool.isEmpty) return const [];
  // One entry per id.
  final seen = <String>{};
  final unique = [
    for (final p in pool)
      if (seen.add(p.id)) p,
  ];
  final avoidOrder = avoid.toList();
  final want = min(count, unique.length);
  // Items allowed: not in the avoid list. Let the oldest avoided ids go while too few are left, but keep the newest.
  var from = 0;
  List<PoolItem> allowed() {
    final out = avoidOrder.sublist(from).toSet();
    return [
      for (final p in unique)
        if (!out.contains(p.id)) p,
    ];
  }

  var candidates = allowed();
  while (candidates.length < want && from < avoidOrder.length - 1) {
    from++;
    candidates = allowed();
  }
  if (candidates.isEmpty) {
    // Only possible with a one item pool or a single avoided id that is the whole pool: nothing else exists.
    candidates = List.of(unique);
  }
  final age = {for (var i = 0; i < asked.length; i++) asked[i]: i};
  final fresh = [
    for (final p in candidates)
      if (!age.containsKey(p.id)) p,
  ]..shuffle(random);
  final old = [
    for (final p in candidates)
      if (age.containsKey(p.id)) p,
  ]..sort((a, b) => age[a.id]!.compareTo(age[b.id]!));
  final picked = [
    ...fresh,
    ...old,
  ].take(min(count, candidates.length)).toList();
  return spaceOut(
    picked,
    before: avoidOrder,
    window: min(10, unique.length ~/ 2),
    random: random,
  );
}

/// Puts [picked] in a random order that keeps repeats apart: each next question is random among the ones not in the
/// last [window] of the history ([before] oldest first, plus what this call already put out); when every one left is
/// that recent, the one asked longest ago goes first. So a small pool is not served in the same fixed cycle every round
/// and a question still never comes straight back.
List<PoolItem> spaceOut(
  List<PoolItem> picked, {
  List<String> before = const [],
  int window = 10,
  required Random random,
}) {
  final history = [...before];
  final left = List.of(picked)..shuffle(random);
  final out = <PoolItem>[];
  final w = max(1, window);
  while (left.isNotEmpty) {
    final recent =
        (history.length > w ? history.sublist(history.length - w) : history)
            .toSet();
    var at = left.indexWhere((p) => !recent.contains(p.id));
    if (at < 0) {
      at = 0;
      var oldest = history.length + 1;
      for (var i = 0; i < left.length; i++) {
        final seenAt = history.lastIndexOf(left[i].id);
        if (seenAt < oldest) {
          oldest = seenAt;
          at = i;
        }
      }
    }
    final p = left.removeAt(at);
    out.add(p);
    history.add(p.id);
  }
  return out;
}

/// What a session keeps of the questions met so far: [note] moves an id to the end, [order] is oldest first.
class AskedOrder {
  AskedOrder({this.limit = 400});
  final int limit;
  final List<String> _ids = [];

  List<String> get order => List.unmodifiable(_ids);

  void note(String id) {
    _ids.remove(id);
    _ids.add(id);
    if (_ids.length > limit) _ids.removeRange(0, _ids.length - limit);
  }
}
