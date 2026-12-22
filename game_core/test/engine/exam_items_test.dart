import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';

/// Exam-only items (Exam desk): `figure`, two correct options, cloze `choices`, and the rule that keeps them out
/// of every other game and selector.
final Topics topics = Topics.parse(
  File('test/fixtures/topics.yaml').readAsStringSync(),
);

Map<String, dynamic> samplePack() => jsonDecode(
  File('test/fixtures/sample_times_tables.json').readAsStringSync(),
) as Map<String, dynamic>;

Map<String, dynamic> first(Map<String, dynamic> p, String type) =>
    (p['items'] as List).cast<Map<String, dynamic>>().firstWhere(
      (i) => i['type'] == type,
    );

ValidationResult run(String type, void Function(Map<String, dynamic>) edit) {
  final p = samplePack();
  edit(first(p, type));
  return validatePack(p, topics: topics);
}

Set<String> codes(ValidationResult r) => {for (final e in r.errors) e.code};

Map<String, dynamic> table({bool? needed}) => {
  'kind': 'data_table',
  'data': {
    'headers': ['Day', 'Rain (mm)'],
    'rows': [
      ['Monday', 12],
      ['Tuesday', 3.5],
    ],
    'caption': 'Rain this week',
  },
  'alt': 'A table of rain on two days.',
  'needed': ?needed,
};

Map<String, dynamic> mcq(String id, {Object correct = 1, Object? figure}) => {
  'id': id,
  'seq': int.parse(id.split('.').last),
  'difficulty': 1,
  'type': 'mcq',
  'explanation': 'Because.',
  'prompt': 'Pick one',
  'options': ['a', 'b', 'c', 'd'],
  'correct': correct,
  'figure': ?figure,
};

PoolItem pool(Map<String, dynamic> j, {String type = 'mcq'}) => PoolItem(
  item: ContentItem({...j, 'type': type}),
  packId: 'p',
  subject: 'maths',
  year: 7,
  topic: 't',
);

void main() {
  group('figure', () {
    test('a valid data_table figure passes, needed or not', () {
      expect(run('mcq', (i) => i['figure'] = table()).errors, isEmpty);
      expect(
        run('mcq', (i) => i['figure'] = table(needed: true)).errors,
        isEmpty,
      );
      expect(
        run('numeric', (i) => i['figure'] = table(needed: false)).errors,
        isEmpty,
      );
    });

    test('every lesson diagram kind is a valid figure', () {
      for (final k in lessonDiagramKinds) {
        final r = run(
          'mcq',
          (i) => i['figure'] = {
            'kind': k,
            'data': lessonDiagramSamples[k],
            'alt': 'A figure',
          },
        );
        expect(r.errors, isEmpty, reason: k);
      }
    });

    test('bad figures are refused with the lesson codes', () {
      expect(
        codes(run('mcq', (i) => i['figure'] = 'a table')),
        contains('lesson_diagram'),
      );
      expect(
        codes(run('mcq', (i) => i['figure'] = {...table(), 'kind': 'photo'})),
        contains('lesson_diagram_kind'),
      );
      expect(
        codes(run('mcq', (i) => i['figure'] = {...table(), 'alt': ''})),
        contains('lesson_text_empty'),
      );
      expect(
        codes(run('mcq', (i) => i['figure'] = {...table(), 'alt': 'x' * 121})),
        contains('lesson_text_length'),
      );
      expect(
        codes(run('mcq', (i) => i['figure'] = {...table(), 'needed': 'yes'})),
        contains('schema'),
      );
      expect(
        codes(run('mcq', (i) => i['figure'] = {...table(), 'size': 3})),
        contains('lesson_unknown_field'),
      );
    });

    test('data_table: shape rules', () {
      ValidationResult data(Map<String, dynamic> d) => run(
        'mcq',
        (i) => i['figure'] = {'kind': 'data_table', 'data': d, 'alt': 'T'},
      );
      expect(
        data({
          'headers': ['A'],
          'rows': [
            [1],
          ],
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
          'rows': [
            [1, 2, 3, 4, 5, 6, 7],
          ],
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'B'],
          'rows': [
            [1],
          ],
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'B'],
          'rows': [
            for (var i = 0; i < 11; i++) [i, i],
          ],
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'x' * 25],
          'rows': [
            [1, 2],
          ],
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'B'],
          'rows': [
            [1, true],
          ],
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'B'],
          'rows': [
            [1, 2],
          ],
          'caption': 'x' * 61,
        }).errors,
        isNotEmpty,
      );
      expect(
        data({
          'headers': ['A', 'B'],
          'rows': [
            [1, 'two'],
          ],
        }).errors,
        isEmpty,
      );
    });

    test('ContentItem.figure and figureNeeded', () {
      final plain = ContentItem(mcq('q.1'));
      expect(plain.figure, isNull);
      expect(plain.figureNeeded, isFalse);
      final f = ContentItem(mcq('q.2', figure: table(needed: true)));
      expect(f.figure!.kind, 'data_table');
      expect(f.figure!.alt, 'A table of rain on two days.');
      expect((f.figure!.data['headers'] as List).length, 2);
      expect(f.figureNeeded, isTrue);
      expect(ContentItem(mcq('q.3', figure: table())).figureNeeded, isFalse);
    });

    test('a lesson diagram still refuses the needed field', () {
      final issues = <ContentIssue>[];
      checkDiagram(issues, 'x', table(needed: true));
      expect(issues.map((i) => i.code), contains('lesson_unknown_field'));
      issues.clear();
      checkDiagram(issues, 'x', table(needed: true), extraKeys: {'needed'});
      // The lesson alt minimum is 10 characters; this alt is longer, so it passes.
      expect(issues, isEmpty);
    });
  });

  group('cloze choices', () {
    void choices(Map<String, dynamic> i, Object c) => i['choices'] = c;
    test('a drop-down for every gap passes', () {
      expect(
        run(
          'cloze',
          (i) => choices(i, {
            '1': ['4', '5', '6'],
            '2': ['5', '6'],
          }),
        ).errors,
        isEmpty,
      );
    });
    test('missing gap, unknown gap, size, duplicates and the first form', () {
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['4', '5'],
            }),
          ),
        ),
        contains('cloze_gap'),
      );
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['4', '5'],
              '2': ['5', '6'],
              '3': ['1', '2'],
            }),
          ),
        ),
        contains('cloze_gap'),
      );
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['4'],
              '2': ['5', '6'],
            }),
          ),
        ),
        contains('format_limit'),
      );
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['4', '1', '2', '3', '7'],
              '2': ['5', '6'],
            }),
          ),
        ),
        contains('format_limit'),
      );
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['4', '4'],
              '2': ['5', '6'],
            }),
          ),
        ),
        contains('format_limit'),
      );
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['4', 'x' * 21],
              '2': ['5', '6'],
            }),
          ),
        ),
        contains('format_limit'),
      );
      // "four" is accepted but the first form "4" is not offered.
      expect(
        codes(
          run(
            'cloze',
            (i) => choices(i, {
              '1': ['four', '3'],
              '2': ['5', '6'],
            }),
          ),
        ),
        contains('cloze_gap'),
      );
      expect(
        codes(run('cloze', (i) => choices(i, ['4', '5']))),
        contains('cloze_gap'),
      );
    });
  });

  group('exam-only items stay out of other games', () {
    final two = pool(mcq('q.1', correct: [0, 2]));
    final needed = pool(mcq('q.2', figure: table(needed: true)));
    final shown = pool(mcq('q.3', figure: table()));
    final plain = pool(mcq('q.4'));
    final neededNumeric = pool({
      'id': 'q.5',
      'seq': 5,
      'difficulty': 1,
      'explanation': 'Because.',
      'prompt': 'How much?',
      'answer': 3,
      'figure': table(needed: true),
    }, type: 'numeric');

    test('isExamOnly', () {
      expect(isExamOnly(two.item), isTrue);
      expect(isExamOnly(needed.item), isTrue);
      expect(isExamOnly(neededNumeric.item), isTrue);
      expect(isExamOnly(shown.item), isFalse);
      expect(isExamOnly(plain.item), isFalse);
      expect(isExamOnly(pool(mcq('q.6', correct: [1])).item), isFalse);
    });

    MiniGame game({bool exam = false}) => MiniGame(
      id: 'g',
      title: 'G',
      itemTypes: const {ItemType.mcq, ItemType.numeric},
      build: (_) => Object(),
      examItems: exam,
    );

    test('MiniGame.canPlay rejects them unless examItems', () {
      for (final p in [two, needed, neededNumeric]) {
        expect(game().canPlay(p), isFalse, reason: p.id);
        expect(game(exam: true).canPlay(p), isTrue, reason: p.id);
      }
      expect(game().canPlay(shown), isTrue);
      expect(game().canPlay(plain), isTrue);
      expect(
        game(exam: true).withAccess(GameAccess.coins, 5).examItems,
        isTrue,
      );
    });

    test('Quick quiz, the skip check and Exam practice leave them out', () {
      expect(quickQuizPlays(two), isFalse);
      expect(quickQuizPlays(needed), isFalse);
      expect(quickQuizPlays(plain), isTrue);
      final picked = SkipCheck.pick(
        [two, needed, shown, plain],
        SkillRules.ranger,
        Random(1),
      );
      expect(picked.map((p) => p.id), isNot(contains('q.1')));
      expect(picked.map((p) => p.id), isNot(contains('q.2')));
      final eligible = ExamSession.eligible(
        [two, needed, shown, plain, neededNumeric],
        subject: 'maths',
        year: 7,
      );
      expect(eligible.map((p) => p.id), ['q.3', 'q.4']);
    });

    test('QuizSession.start leaves them out unless examItems', () {
      final open = [
        two,
        needed,
        shown,
        plain,
        neededNumeric,
        for (var i = 10; i < 16; i++) pool(mcq('q.$i')),
      ];
      QuizSession? start({bool exam = false}) => QuizSession.start(
        open: open,
        progress: const ChildProgress(),
        packs: const [],
        rewardsConfig: const RewardsConfig(),
        subject: 'maths',
        year: 7,
        today: 1,
        random: Random(3),
        count: 20,
        examItems: exam,
      );
      final normal = start()!;
      expect(normal.items.where((p) => isExamOnly(p.item)), isEmpty);
      expect(normal.items.length, 8);
      final exam = start(exam: true)!;
      expect(exam.items.length, 11);
    });
  });

  test('calculator: an optional boolean on any item, from the CSV too', () {
    final ok = run('mcq', (i) => i['calculator'] = true);
    expect(ok.errors, isEmpty);
    expect(codes(run('mcq', (i) => i['calculator'] = 'yes')), {'schema'});
    expect(ContentItem({'calculator': true}).calculator, isTrue);
    expect(ContentItem({}).calculator, isFalse);
    final csv = convertCsv(
      '#meta,id,p\n'
      'type,prompt,answer,explanation,calculator\n'
      'numeric,What is 3.75 × 12.4?,46.5,Because.,yes\n'
      'numeric,What is 2 + 2?,4,Because.,\n',
    );
    expect(csv.problems, isEmpty);
    final items = (csv.pack['items'] as List).cast<Map<String, dynamic>>();
    expect(items[0]['calculator'], isTrue);
    expect(items[1].containsKey('calculator'), isFalse);
    expect(
      convertCsv('#meta,id,p\ntype,calculator\nnumeric,maybe\n').problems,
      contains('row 3: calculator must be yes or no'),
    );
  });
}
