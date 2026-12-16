/// Lesson model (pure Dart): the text a child reads before the questions of a topic.
/// File: `packs/<pack>/<pack>.lesson.json` in game-content. Spec: docs/specs/learn-lessons.md.
library;

/// A flat diagram request: [kind] picks a painter, [data] is validated by `lesson_validator.dart`.
class LessonDiagram {
  const LessonDiagram(this.kind, this.data, this.alt);
  final String kind;
  final Map<String, dynamic> data;
  final String alt;

  static LessonDiagram? from(Object? o) {
    if (o is! Map) return null;
    return LessonDiagram(
      '${o['kind']}',
      Map<String, dynamic>.from((o['data'] as Map?) ?? const {}),
      '${o['alt'] ?? ''}',
    );
  }
}

class KeyTerm {
  const KeyTerm(this.term, this.meaning);
  final String term;
  final String meaning;
}

class LessonStep {
  const LessonStep(this.text, this.diagram);
  final String text;
  final LessonDiagram? diagram;
}

enum LessonSectionType { explain, example, tip, tryIt }

class LessonSection {
  const LessonSection({
    required this.type,
    this.heading = '',
    this.text = const [],
    this.diagram,
    this.keyTerms = const [],
    this.problem = '',
    this.steps = const [],
    this.answer = '',
    this.count = 5,
  });
  final LessonSectionType type;
  final String heading;
  final List<String> text;
  final LessonDiagram? diagram;
  final List<KeyTerm> keyTerms;
  final String problem;
  final List<LessonStep> steps;
  final String answer;
  final int count;
}

class Lesson {
  const Lesson({
    required this.id,
    required this.pack,
    required this.version,
    required this.title,
    required this.summary,
    required this.readMinutes,
    required this.sections,
    this.hidden = false,
  });
  final String id;
  final String pack;
  final int version;
  final String title;
  final String summary;
  final int readMinutes;
  final List<LessonSection> sections;
  final bool hidden;

  /// How many questions the last card offers (the `try` section).
  int get tryCount => sections
      .where((s) => s.type == LessonSectionType.tryIt)
      .map((s) => s.count)
      .followedBy(const [5])
      .first;

  /// Parses a file that already passed `validateLesson`. Unknown shapes throw [FormatException].
  factory Lesson.fromJson(Map<String, dynamic> j) {
    try {
      return Lesson(
        id: j['id'] as String,
        pack: j['pack'] as String,
        version: j['version'] as int,
        title: j['title'] as String,
        summary: j['summary'] as String,
        readMinutes: j['readMinutes'] as int,
        hidden: j['hidden'] == true,
        sections: [
          for (final s in (j['sections'] as List).cast<Map>()) _section(s),
        ],
      );
    } on TypeError catch (e) {
      throw FormatException('bad lesson file: $e');
    }
  }

  static LessonSection _section(Map s) {
    final type = switch (s['type']) {
      'explain' => LessonSectionType.explain,
      'example' => LessonSectionType.example,
      'tip' => LessonSectionType.tip,
      'try' => LessonSectionType.tryIt,
      final t => throw FormatException('unknown section type $t'),
    };
    return LessonSection(
      type: type,
      heading: '${s['heading'] ?? ''}',
      text: switch (s['text']) {
        final String t => [t],
        final List l => [for (final p in l) '$p'],
        _ => const <String>[],
      },
      diagram: LessonDiagram.from(s['diagram']),
      keyTerms: [
        for (final k in ((s['keyTerms'] as List?) ?? const []).cast<Map>())
          KeyTerm('${k['term']}', '${k['meaning']}'),
      ],
      problem: '${s['problem'] ?? ''}',
      steps: [
        for (final st in ((s['steps'] as List?) ?? const []).cast<Map>())
          LessonStep('${st['text']}', LessonDiagram.from(st['diagram'])),
      ],
      answer: '${s['answer'] ?? ''}',
      count: (s['count'] as int?) ?? 5,
    );
  }
}
