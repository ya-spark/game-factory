import 'package:game_core/game_core.dart';
import 'package:flutter_test/flutter_test.dart';

QuizSession _session() {
  final item = ContentItem({
    'id': 'q.1',
    'seq': 1,
    'difficulty': 1,
    'type': 'mcq',
    'explanation': 'e',
    'prompt': 'p',
    'options': ['a', 'b'],
    'correct': 0,
  });
  final p = PoolItem(
    item: item,
    packId: 'q',
    subject: 'maths',
    year: 3,
    topic: 't',
    skillKey: 'maths/3/a',
  );
  return QuizSession(
    items: [p],
    progress: const ChildProgress(),
    packs: const [],
    rewardsConfig: const RewardsConfig(),
    today: 100,
  );
}

void main() {
  test('skillEvidence false records the item but adds no skill evidence (Judge bot)', () {
    final light = _session();
    final r = light.answer(correct: true, skillEvidence: false);
    expect(r.correct, isTrue);
    expect(light.progress.items['q.1']!.passed, isTrue);
    expect(light.progress.skills, isEmpty);
    final normal = _session()..answer(correct: true);
    expect(normal.progress.skills['maths/3/a']!.evidence, hasLength(1));
  });

  test('the answer carries the item, the chosen text and the time since markShown (student report)', () {
    var t = DateTime(2026, 12, 21, 10);
    final old = QuizSession.clock;
    QuizSession.clock = () => t;
    addTearDown(() => QuizSession.clock = old);
    final s = _session();
    t = t.add(const Duration(seconds: 30)); // an intro before the question
    s.markShown();
    t = t.add(const Duration(milliseconds: 4200));
    final r = s.answer(correct: false, chosen: 'b', hinted: true);
    expect(r.item?.id, 'q.1');
    expect(r.chosen, 'b');
    expect(r.hinted, isTrue);
    expect(r.timeMs, 4200);
    expect(r.shown, isNull);
    expect(r.expected, isNull);
  });

  test('without markShown the time runs from the start of the round', () {
    var t = DateTime(2026, 12, 21, 10);
    final old = QuizSession.clock;
    QuizSession.clock = () => t;
    addTearDown(() => QuizSession.clock = old);
    final s = _session();
    t = t.add(const Duration(seconds: 3));
    final r = s.answer(correct: true, shown: 'claim', expected: 'True');
    expect(r.timeMs, 3000);
    expect(r.chosen, isNull);
    expect(r.shown, 'claim');
    expect(r.expected, 'True');
  });
}
