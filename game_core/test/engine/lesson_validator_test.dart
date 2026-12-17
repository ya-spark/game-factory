import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/cli/content_cli.dart';
import 'package:game_core/engine/engine.dart';

Map<String, dynamic> good() => jsonDecode(
  File('test/fixtures/lessons/sample_times_tables.lesson.json')
      .readAsStringSync(),
) as Map<String, dynamic>;

List<String> codes(Map<String, dynamic> j, {int? questions}) => [
  for (final i in validateLesson(
    j,
    fileName: 'sample_times_tables.lesson.json',
    packIds: {'sample_times_tables'},
    questionCount: questions,
  ).errors)
    i.code,
];

Map<String, dynamic> sec(Map<String, dynamic> j, int i) =>
    (j['sections'] as List)[i] as Map<String, dynamic>;

void main() {
  test('the good lesson passes with no errors and parses', () {
    final r = validateLesson(
      good(),
      fileName: 'sample_times_tables.lesson.json',
      packIds: {'sample_times_tables'},
    );
    expect(r.errors, isEmpty, reason: '${r.issues}');
    final l = Lesson.fromJson(good());
    expect(l.sections.last.type, LessonSectionType.tryIt);
    expect(l.tryCount, 5);
    expect(l.sections.first.diagram?.kind, 'fraction_bar');
  });

  group('top level', () {
    test('pack, id, file name, lang, version', () {
      var j = good()..['id'] = 'other.lesson';
      expect(codes(j), contains('lesson_id'));
      j = good()..['lang'] = 'en-US';
      expect(codes(j), contains('lesson_lang'));
      j = good()..['version'] = 0;
      expect(codes(j), contains('lesson_version'));
      j = good()..['pack'] = 'no_such_pack';
      expect(codes(j), contains('lesson_pack'));
      j = good()..['extra'] = 1;
      expect(codes(j), contains('lesson_unknown_field'));
      expect(
        validateLesson(
          good(),
          fileName: 'wrong.lesson.json',
          packIds: {'sample_times_tables'},
        ).errors.map((e) => e.code),
        contains('lesson_file_name'),
      );
    });
    test('title, summary and readMinutes limits', () {
      expect(codes(good()..['title'] = 'ab'), contains('lesson_text_length'));
      expect(
        codes(good()..['title'] = 'abc'),
        isNot(contains('lesson_text_length')),
      );
      expect(
        codes(good()..['summary'] = 'x' * 121),
        contains('lesson_text_length'),
      );
      expect(
        codes(good()..['readMinutes'] = 0),
        contains('lesson_read_minutes'),
      );
      expect(
        codes(good()..['readMinutes'] = 11),
        contains('lesson_read_minutes'),
      );
    });
  });

  group('sections', () {
    test('needs explain, example and one last try', () {
      var j = good();
      (j['sections'] as List).removeWhere(
        (s) => (s as Map)['type'] == 'explain',
      );
      expect(codes(j), contains('lesson_needs_explain'));
      j = good();
      (j['sections'] as List).removeWhere(
        (s) => (s as Map)['type'] == 'example',
      );
      expect(codes(j), contains('lesson_needs_example'));
      j = good();
      (j['sections'] as List).add(sec(good(), 0));
      expect(codes(j), contains('lesson_try_last'));
      j = good();
      (j['sections'] as List).removeLast();
      expect(codes(j), contains('lesson_try_last'));
    });
    test('count of sections', () {
      final j = good();
      j['sections'] = [sec(good(), 0), sec(good(), 1)];
      expect(codes(j), contains('lesson_sections'));
    });
    test('paragraph length is 20 to 320', () {
      var j = good();
      sec(j, 0)['text'] = ['too short'];
      expect(codes(j), contains('lesson_text_length'));
      j = good();
      sec(j, 0)['text'] = ['x' * 321];
      expect(codes(j), contains('lesson_text_length'));
      j = good();
      sec(j, 0)['text'] = ['x' * 320];
      expect(codes(j), isNot(contains('lesson_text_length')));
    });
    test('step, problem, answer, tip, key term limits', () {
      var j = good();
      ((sec(j, 1)['steps'] as List)[0] as Map)['text'] = 'abcd';
      expect(codes(j), contains('lesson_text_length'));
      j = good();
      sec(j, 1)['answer'] = 'x' * 41;
      expect(codes(j), contains('lesson_text_length'));
      j = good();
      sec(j, 1)['steps'] = [(sec(j, 1)['steps'] as List).first];
      expect(codes(j), contains('lesson_steps'));
      j = good();
      sec(j, 0)['keyTerms'] = List.generate(
        5,
        (i) => {'term': 'term$i', 'meaning': 'a meaning'},
      );
      expect(codes(j), contains('lesson_key_terms'));
    });
    test('try count is 3 to 8', () {
      for (final n in [2, 9]) {
        final j = good();
        sec(j, (j['sections'] as List).length - 1)['count'] = n;
        expect(codes(j), contains('lesson_try_count'));
      }
    });
    test('whole lesson at most 3500 characters of text', () {
      final j = good();
      (j['sections'] as List).insertAll(1, [
        for (var i = 0; i < 9; i++) {'type': 'tip', 'text': 'y' * 200},
      ]);
      expect(codes(j), contains('lesson_too_long'));
    });
  });

  group('text rules', () {
    test('no braces, tags, urls or app names', () {
      for (final bad in [
        'This has {{1}} gaps in it.',
        'A <b>tag</b> in the text.',
        'See www.example.com now please.',
        'Craft is an app name here ok.',
        'Keep it in mind at all times.',
        'A stray { brace in the text.',
      ]) {
        final j = good();
        sec(j, 0)['text'] = [bad];
        expect(
          codes(j).where((c) => c != 'lesson_text_length'),
          isNotEmpty,
          reason: bad,
        );
      }
    });
    test('fraction token needs a bottom number of 2 to 20', () {
      var j = good();
      sec(j, 0)['text'] = ['A fraction like {3/1} is not allowed.'];
      expect(codes(j), contains('lesson_fraction_token'));
      j = good();
      sec(j, 0)['text'] = ['A fraction like {3/21} is not allowed.'];
      expect(codes(j), contains('lesson_fraction_token'));
      j = good();
      sec(j, 0)['text'] = ['A fraction like {3/20} is allowed here.'];
      expect(codes(j), isNot(contains('lesson_fraction_token')));
    });
    test('alt text is required and has no living beings', () {
      var j = good();
      (sec(j, 0)['diagram'] as Map)['alt'] = 'short';
      expect(codes(j), contains('lesson_text_length'));
      j = good();
      (sec(j, 0)['diagram'] as Map)['alt'] =
          'A dog next to a bar cut into parts.';
      expect(codes(j), contains('lesson_living_word'));
    });
  });

  group('diagrams', () {
    test('unknown kind and bad data are errors', () {
      var j = good();
      (sec(j, 0)['diagram'] as Map)['kind'] = 'pizza';
      expect(codes(j), contains('lesson_diagram_kind'));
      j = good();
      ((sec(j, 0)['diagram'] as Map)['data'] as Map)['shaded'] = 9;
      expect(codes(j), contains('lesson_diagram_data'));
      j = good();
      ((sec(j, 0)['diagram'] as Map)['data'] as Map)['parts'] = 1;
      expect(codes(j), contains('lesson_diagram_data'));
    });
    for (final k in lessonDiagramKinds) {
      test('$k: a sample passes and an empty data object fails', () {
        final data = lessonDiagramSamples[k]!;
        final j = good();
        sec(j, 0)['diagram'] = {
          'kind': k,
          'data': data,
          'alt': 'A sample diagram of the $k kind.',
        };
        expect(codes(j), isEmpty, reason: '$k sample');
        sec(j, 0)['diagram'] = {
          'kind': k,
          'data': <String, dynamic>{},
          'alt': 'A sample diagram of the $k kind.',
        };
        expect(codes(j), contains('lesson_diagram_data'));
      });
    }
    test('wave 2 and 3 kinds: bad data is refused', () {
      Map<String, dynamic> withDiagram(String kind, Map<String, dynamic> data) {
        final j = good();
        sec(j, 0)['diagram'] = {
          'kind': kind,
          'data': data,
          'alt': 'A diagram with a long enough alt text.',
        };
        return j;
      }

      final bad = <String, Map<String, dynamic>>{
        'fraction_circle': {'parts': 13, 'shaded': 1},
        'pie_chart': {
          'slices': [
            {'label': 'A', 'value': 0},
            {'label': 'B', 'value': 1},
          ],
        },
        'dot_plot': {
          'min': 1,
          'max': 3,
          'values': [1, 2],
        },
        'balance': {
          'left': [],
          'right': [3],
        },
        'tile_pattern': {
          'terms': [3],
        },
        'factor_tree': {'n': 13},
        'coord_plane': {
          'range': 3,
          'points': [
            {'x': 4, 'y': 0},
          ],
        },
        'coins_notes': {
          'items': [
            {'value': 3, 'count': 1},
          ],
        },
        'price_compare': {
          'a': {'price': 1, 'size': 0, 'unit': 'g'},
          'b': {'price': 1, 'size': 5, 'unit': 'g'},
        },
        'spinner_dice': {
          'sectors': [
            {'label': 'A'},
            {'label': 'B'},
          ],
          'faces': [1],
        },
        'probability_bar': {
          'marks': [
            {'at': 1.5, 'label': 'x'},
          ],
        },
        'clock_face': {'hour': 13, 'minute': 0},
        'rate_table': {
          'rows': [
            [1, 2],
            [3],
          ],
        },
      };
      for (final e in bad.entries) {
        expect(
          codes(withDiagram(e.key, e.value)),
          contains('lesson_diagram_data'),
          reason: e.key,
        );
      }
      // too many prime factors to draw, and a living-being word on a label
      expect(
        codes(withDiagram('factor_tree', {'n': 128})),
        contains('lesson_diagram_data'),
      );
      expect(
        codes(
          withDiagram('pie_chart', {
            'slices': [
              {'label': 'Dog', 'value': 1},
              {'label': 'Red', 'value': 1},
            ],
          }),
        ),
        contains('lesson_living_word'),
      );
    });

    test('number line, angle and bar chart ranges', () {
      Map<String, dynamic> withDiagram(String kind, Map<String, dynamic> data) {
        final j = good();
        sec(j, 0)['diagram'] = {
          'kind': kind,
          'data': data,
          'alt': 'A diagram with a long enough alt text.',
        };
        return j;
      }

      expect(
        codes(withDiagram('number_line', {'min': 0, 'max': 10, 'step': 0})),
        contains('lesson_diagram_data'),
      );
      expect(
        codes(
          withDiagram('number_line', {
            'min': 0,
            'max': 10,
            'step': 1,
            'points': [11],
          }),
        ),
        contains('lesson_diagram_data'),
      );
      expect(
        codes(
          withDiagram('angle', {
            'angles': [361],
          }),
        ),
        contains('lesson_diagram_data'),
      );
      expect(
        codes(
          withDiagram('angle', {
            'angles': [50, 60, 80],
            'triangle': true,
          }),
        ),
        contains('lesson_diagram_data'),
      );
      expect(
        codes(
          withDiagram('bar_chart', {
            'categories': ['a', 'b'],
            'values': [1],
          }),
        ),
        contains('lesson_diagram_data'),
      );
    });
  });

  group('warnings', () {
    test(
      'answer not in the last step, few questions, try more than questions',
      () {
        final j = good();
        sec(j, 1)['answer'] = '99';
        final r = validateLesson(
          j,
          fileName: 'sample_times_tables.lesson.json',
          packIds: {'sample_times_tables'},
          questionCount: 4,
        );
        final w = r.warnings.map((e) => e.code);
        expect(w, contains('lesson_answer_not_in_last_step'));
        expect(w, contains('lesson_few_questions'));
        expect(w, contains('lesson_try_more_than_questions'));
        expect(r.errors, isEmpty);
      },
    );
    test('a very long sentence warns about reading level', () {
      final j = good();
      final long = List.filled(100, 'a').join(' ');
      sec(j, 0)['text'] = [long, long, long, long];
      final r = validateLesson(
        j,
        fileName: 'sample_times_tables.lesson.json',
        packIds: {'sample_times_tables'},
      );
      expect(r.warnings.map((e) => e.code), contains('lesson_reading_level'));
    });
  });

  group('content_cli', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('lesson_cli_test'));
    tearDown(() => tmp.deleteSync(recursive: true));

    Future<(int, String)> run(List<String> a) async {
      final out = StringBuffer(), err = StringBuffer();
      final c = await runCli(
        [...a, '--topics', 'test/fixtures/topics.yaml'],
        env: const {},
        out: out,
        err: err,
      );
      return (c, '$out$err');
    }

    test(
      'validate skips *.lesson.json as packs; validate-lessons checks it',
      () async {
        final pack = Directory('${tmp.path}/sample_times_tables')..createSync();
        var r = await run([
          'from-csv',
          'test/fixtures/sample_pack.csv',
          '--out',
          pack.path,
        ]);
        expect(r.$1, 0, reason: r.$2);
        File('${pack.path}/sample_times_tables.lesson.json').writeAsStringSync(
          File('test/fixtures/lessons/sample_times_tables.lesson.json')
              .readAsStringSync(),
        );
        r = await run(['validate', tmp.path]);
        expect(r.$1, 0, reason: r.$2);
        expect(r.$2, contains('1 pack(s)'));
        expect(r.$2, contains('1 lesson(s): 0 error(s)'));
        r = await run(['validate-lessons', tmp.path]);
        expect(r.$1, 0, reason: r.$2);
        // a broken lesson fails validate
        final bad = good()..['lang'] = 'xx';
        File('${pack.path}/sample_times_tables.lesson.json')
            .writeAsStringSync(jsonEncode(bad));
        r = await run(['validate', tmp.path]);
        expect(r.$1, 1);
        expect(r.$2, contains('lesson_lang'));
      },
    );
  });
}
