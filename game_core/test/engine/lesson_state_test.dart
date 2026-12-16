import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';

void main() {
  test(
    'lesson state round trips in the progress blob; old saves have none',
    () {
      const p = ChildProgress();
      expect(p.lessons, isEmpty);
      expect(p.toJson().containsKey('lessons'), isFalse);
      final q = p.copyWith(
        lessons: {
          'maths/7/fractions_ratios': const LessonState(
            seen: 1,
            lastSection: 3,
          ),
        },
      );
      final back = ChildProgress.fromJson(
        jsonDecode(jsonEncode(q.toJson())) as Map<String, Object?>,
      );
      expect(back.lessons['maths/7/fractions_ratios']!.seen, 1);
      expect(back.lessons['maths/7/fractions_ratios']!.opensFirst, isFalse);
      expect(const LessonState().opensFirst, isTrue);
      expect(const LessonState(skipped: true).opensFirst, isFalse);
      expect(ChildProgress.fromJson(<String, Object?>{}).lessons, isEmpty);
    },
  );

  test('BuiltInContentSource loads a pack lesson through the index, and ignores a broken one', () async {
    final lesson = File('test/fixtures/lessons/sample_times_tables.lesson.json')
        .readAsBytesSync();
    final pack = File('test/fixtures/sample_times_tables.json');
    Map<String, Object?> entry(Uint8List lessonBytes) => {
      'id': 'sample_times_tables',
      'version': 1,
      'subject': 'maths',
      'year': 3,
      'topic': 'times_tables',
      'title': 'T',
      'items': 1,
      'file': {
        'path': 'packs/sample_times_tables.json',
        'sha256': 'x',
        'size': 1,
      },
      'lesson': {
        'path': 'packs/sample_times_tables.lesson.json',
        'sha256': sha256Hex(lessonBytes),
        'size': lessonBytes.length,
      },
    };
    Future<Lesson?> load(Uint8List bytes) {
      final index = utf8.encode(
        jsonEncode({
          'format': 1,
          'app': 'a',
          'version': 1,
          'packs': [entry(bytes)],
          'bundles': [],
        }),
      );
      final src = BuiltInContentSource(
        (path) async =>
            path.endsWith('index.json') ? Uint8List.fromList(index) : bytes,
        appId: 'a',
      );
      return src.loadLesson('sample_times_tables');
    }

    final ok = await load(Uint8List.fromList(lesson));
    expect(ok, isNotNull);
    expect(ok!.sections.last.type, LessonSectionType.tryIt);
    final broken = jsonDecode(utf8.decode(lesson)) as Map<String, dynamic>
      ..['lang'] = 'xx';
    expect(
      await load(Uint8List.fromList(utf8.encode(jsonEncode(broken)))),
      isNull,
    );
    final hidden = jsonDecode(utf8.decode(lesson)) as Map<String, dynamic>
      ..['hidden'] = true;
    expect(
      await load(Uint8List.fromList(utf8.encode(jsonEncode(hidden)))),
      isNull,
    );
    expect(pack.path, isNotEmpty);
  });
}
