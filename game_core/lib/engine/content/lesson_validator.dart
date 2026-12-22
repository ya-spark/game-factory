/// Lesson checker (pure Dart). Errors stop a save or a build; warnings do not.
/// Spec: docs/specs/learn-lessons.md section 3. [item] in an issue's `where` is the section number.
library;

import 'format_limits.dart';
import 'models.dart';

/// Diagram kinds the kit can draw. Add a kind here and in `lesson_diagram_rules` together.
const Set<String> lessonDiagramKinds = {
  'number_line',
  'fraction_bar',
  'grid_array',
  'shape_dims',
  'angle',
  'bar_chart',
  'ratio_blocks',
  // wave 2 and 3
  'fraction_circle',
  'pie_chart',
  'dot_plot',
  'balance',
  'tile_pattern',
  'factor_tree',
  'coord_plane',
  'coins_notes',
  'price_compare',
  'spinner_dice',
  'probability_bar',
  'clock_face',
  'rate_table',
  // exam figures (Exam desk), also usable in lessons
  'data_table',
};

/// The coin and note values (in dollars) `coins_notes` can draw.
const List<num> lessonMoneyValues = [
  0.05,
  0.1,
  0.2,
  0.5,
  1,
  2,
  5,
  10,
  20,
  50,
  100,
];

final RegExp _tagChars = RegExp(r'[<>]');
final RegExp _url = RegExp(
  r'(https?:|www\.|\.com\b|\.org\b|\.net\b)',
  caseSensitive: false,
);
final RegExp _control = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]',
);
final RegExp _frac = RegExp(r'\{(\d+)/(\d+)\}');
final RegExp _braces = RegExp(r'[{}]');

class _Ctx {
  _Ctx(this.issues);
  final List<ContentIssue> issues;
  int chars = 0;
  void err(String code, String where, String msg) =>
      issues.add(ContentIssue(Severity.error, code, where, msg));
  void warn(String code, String where, String msg) =>
      issues.add(ContentIssue(Severity.warning, code, where, msg));
}

bool _isInt(Object? o) => o is int || (o is double && o == o.roundToDouble());
num? _num(Object? o) => o is num ? o : null;

/// Checks one lesson file's decoded JSON. [packId] is the folder name; [fileName] the file's name;
/// [questionCount] is the number of items in the topic's pack when known (for the warnings).
ValidationResult validateLesson(
  Object? json, {
  String? fileName,
  Set<String>? packIds,
  int? questionCount,
}) {
  final issues = <ContentIssue>[];
  final c = _Ctx(issues);
  const w = 'lesson';
  if (json is! Map) {
    c.err('lesson_shape', w, 'a lesson file is one JSON object');
    return ValidationResult(issues);
  }
  const top = {
    'id',
    'pack',
    'version',
    'lang',
    'title',
    'summary',
    'readMinutes',
    'sections',
    'status',
    'hidden',
  };
  for (final k in json.keys) {
    if (!top.contains(k)) {
      c.err('lesson_unknown_field', w, 'unknown field "$k"');
    }
  }
  final pack = json['pack'];
  if (pack is! String || pack.isEmpty) {
    c.err('lesson_pack', w, 'pack must name a pack folder');
  } else {
    if (packIds != null && !packIds.contains(pack)) {
      c.err('lesson_pack', w, 'pack "$pack" is not an existing pack');
    }
    if (fileName != null && fileName != '$pack.lesson.json') {
      c.err(
        'lesson_file_name',
        w,
        'file must be named $pack.lesson.json, not $fileName',
      );
    }
    if (json['id'] != '$pack.lesson') {
      c.err('lesson_id', w, 'id must be "$pack.lesson"');
    }
  }
  if (json['lang'] != contentLang) {
    c.err('lesson_lang', w, 'lang must be $contentLang');
  }
  final version = json['version'];
  if (!_isInt(version) || (version as num) < 1) {
    c.err('lesson_version', w, 'version is a whole number, at least 1');
  }
  _text(
    c,
    w,
    'title',
    json['title'],
    LessonLimits.titleMin,
    LessonLimits.titleMax,
  );
  _text(
    c,
    w,
    'summary',
    json['summary'],
    LessonLimits.summaryMin,
    LessonLimits.summaryMax,
  );
  final rm = json['readMinutes'];
  if (!_isInt(rm) ||
      (rm as num) < LessonLimits.readMinutesMin ||
      rm > LessonLimits.readMinutesMax) {
    c.err(
      'lesson_read_minutes',
      w,
      'readMinutes is ${LessonLimits.readMinutesMin} to ${LessonLimits.readMinutesMax}',
    );
  }
  if (json.containsKey('hidden') && json['hidden'] is! bool) {
    c.err('lesson_hidden', w, 'hidden is true or false');
  }

  final sections = json['sections'];
  if (sections is! List) {
    c.err('lesson_sections', w, 'sections is a list');
    return ValidationResult(issues);
  }
  if (sections.length < LessonLimits.sectionsMin ||
      sections.length > LessonLimits.sectionsMax) {
    c.err(
      'lesson_sections',
      w,
      '${LessonLimits.sectionsMin} to ${LessonLimits.sectionsMax} sections, found ${sections.length}',
    );
  }
  var explains = 0, examples = 0, tries = 0;
  final terms = <String>[];
  var lastIsTry = false;
  final sentenceWords = <int>[];
  final longWords = <String>{};
  for (var i = 0; i < sections.length; i++) {
    final s = sections[i];
    final where = 'section ${i + 1}';
    lastIsTry = false;
    if (s is! Map) {
      c.err('lesson_section_shape', where, 'a section is an object');
      continue;
    }
    switch (s['type']) {
      case 'explain':
        explains++;
        _only(c, where, s, const {
          'type',
          'heading',
          'text',
          'diagram',
          'keyTerms',
        });
        _text(
          c,
          where,
          'heading',
          s['heading'],
          LessonLimits.headingMin,
          LessonLimits.headingMax,
        );
        final t = s['text'];
        if (t is! List || t.isEmpty || t.length > LessonLimits.paragraphsMax) {
          c.err(
            'lesson_paragraphs',
            where,
            'text is 1 to ${LessonLimits.paragraphsMax} paragraphs',
          );
        } else {
          for (final p in t) {
            _text(
              c,
              where,
              'paragraph',
              p,
              LessonLimits.paragraphMin,
              LessonLimits.paragraphMax,
            );
            if (p is String) _reading(p, sentenceWords, longWords);
          }
        }
        _diagram(c, where, s['diagram']);
        final kt = s['keyTerms'];
        if (kt != null) {
          if (kt is! List || kt.length > LessonLimits.keyTermsMax) {
            c.err(
              'lesson_key_terms',
              where,
              'keyTerms is at most ${LessonLimits.keyTermsMax} entries',
            );
          } else {
            for (final k in kt) {
              if (k is! Map) {
                c.err('lesson_key_terms', where, 'a key term is an object');
                continue;
              }
              _only(c, where, k, const {'term', 'meaning'});
              _text(
                c,
                where,
                'term',
                k['term'],
                LessonLimits.termMin,
                LessonLimits.termMax,
              );
              _text(
                c,
                where,
                'meaning',
                k['meaning'],
                LessonLimits.meaningMin,
                LessonLimits.meaningMax,
              );
              if (k['term'] is String) {
                terms.add((k['term'] as String).toLowerCase());
              }
            }
          }
        }
      case 'example':
        examples++;
        _only(c, where, s, const {
          'type',
          'heading',
          'problem',
          'steps',
          'answer',
          'diagram',
        });
        _text(
          c,
          where,
          'heading',
          s['heading'],
          LessonLimits.headingMin,
          LessonLimits.headingMax,
        );
        _text(
          c,
          where,
          'problem',
          s['problem'],
          LessonLimits.problemMin,
          LessonLimits.problemMax,
        );
        _text(
          c,
          where,
          'answer',
          s['answer'],
          LessonLimits.answerMin,
          LessonLimits.answerMax,
        );
        _diagram(c, where, s['diagram']);
        final st = s['steps'];
        if (st is! List ||
            st.length < LessonLimits.stepsMin ||
            st.length > LessonLimits.stepsMaxPerExample) {
          c.err(
            'lesson_steps',
            where,
            'an example has ${LessonLimits.stepsMin} to ${LessonLimits.stepsMaxPerExample} steps',
          );
        } else {
          for (final step in st) {
            if (step is! Map) {
              c.err('lesson_steps', where, 'a step is an object');
              continue;
            }
            _only(c, where, step, const {'text', 'diagram'});
            _text(
              c,
              where,
              'step',
              step['text'],
              LessonLimits.stepMin,
              LessonLimits.stepMax,
            );
            _diagram(c, where, step['diagram']);
          }
          final last = (st.last is Map ? (st.last as Map)['text'] : null);
          final ans = s['answer'];
          if (last is String &&
              ans is String &&
              ans.isNotEmpty &&
              !_norm(last).contains(_norm(ans))) {
            c.warn(
              'lesson_answer_not_in_last_step',
              where,
              'the answer "$ans" does not appear in the last step',
            );
          }
        }
      case 'tip':
        _only(c, where, s, const {'type', 'text'});
        _text(
          c,
          where,
          'tip',
          s['text'],
          LessonLimits.tipMin,
          LessonLimits.tipMax,
        );
        if (s['text'] is String) {
          _reading(s['text'] as String, sentenceWords, longWords);
        }
      case 'try':
        tries++;
        lastIsTry = true;
        _only(c, where, s, const {'type', 'text', 'count'});
        if (s['text'] != null) _text(c, where, 'text', s['text'], 3, 100);
        final n = s['count'];
        if (n != null &&
            (!_isInt(n) ||
                (n as num) < LessonLimits.tryMin ||
                n > LessonLimits.tryMax)) {
          c.err(
            'lesson_try_count',
            where,
            'count is ${LessonLimits.tryMin} to ${LessonLimits.tryMax}',
          );
        } else if (n is num && questionCount != null && n > questionCount) {
          c.warn(
            'lesson_try_more_than_questions',
            where,
            'asks $n questions, the pack has $questionCount',
          );
        }
      default:
        c.err(
          'lesson_section_type',
          where,
          'type must be explain, example, tip or try, not "${s['type']}"',
        );
    }
  }
  if (explains == 0) {
    c.err('lesson_needs_explain', w, 'at least one explain section');
  }
  if (examples == 0) {
    c.err('lesson_needs_example', w, 'at least one example section');
  }
  if (tries != 1 || (sections.isNotEmpty && !lastIsTry)) {
    c.err('lesson_try_last', w, 'exactly one try section, and it is last');
  }
  if (c.chars > LessonLimits.totalCharsMax) {
    c.err(
      'lesson_too_long',
      w,
      '${c.chars} characters of text, at most ${LessonLimits.totalCharsMax}',
    );
  } else if (c.chars > LessonLimits.totalCharsWarn) {
    c.warn(
      'lesson_long',
      w,
      '${c.chars} characters of text (over ${LessonLimits.totalCharsWarn})',
    );
  }
  if (sentenceWords.isNotEmpty) {
    final avg = sentenceWords.reduce((a, b) => a + b) / sentenceWords.length;
    if (avg > 18) {
      c.warn(
        'lesson_reading_level',
        w,
        'average sentence is ${avg.toStringAsFixed(1)} words (aim for 12 to 15)',
      );
    }
  }
  for (final lw in longWords) {
    if (!terms.any((t) => lw.toLowerCase().contains(t))) {
      c.warn(
        'lesson_long_word',
        w,
        'word "$lw" is over 14 letters and not a key term',
      );
    }
  }
  if (questionCount != null && questionCount < LessonLimits.questionsMin) {
    c.warn(
      'lesson_few_questions',
      w,
      'the topic has $questionCount questions (under ${LessonLimits.questionsMin})',
    );
  }
  return ValidationResult(issues);
}

String _norm(String s) => s
    .replaceAll(RegExp(r'[\s*]'), '')
    .replaceAll('{', '')
    .replaceAll('}', '')
    .toLowerCase();

void _only(_Ctx c, String where, Map m, Set<String> allowed) {
  for (final k in m.keys) {
    if (!allowed.contains(k)) {
      c.err('lesson_unknown_field', where, 'unknown field "$k"');
    }
  }
}

void _reading(String t, List<int> sentences, Set<String> longWords) {
  for (final s in t.split(RegExp(r'(?<=[.!?])\s+'))) {
    final words = s.split(RegExp(r'\s+')).where((x) => x.isNotEmpty);
    if (words.isNotEmpty) sentences.add(words.length);
  }
  for (final m in RegExp(r"[A-Za-z]{15,}").allMatches(t)) {
    longWords.add(m.group(0)!);
  }
}

/// Text rules shared by every text field. [living] adds the no-living-beings word list.
void _text(
  _Ctx c,
  String where,
  String field,
  Object? v,
  int min,
  int max, {
  bool living = false,
}) {
  if (v is! String) {
    c.err('lesson_text', where, '$field must be text');
    return;
  }
  if (v.trim().isEmpty) {
    c.err('lesson_text_empty', where, '$field is empty');
    return;
  }
  final len = v.runes.length;
  c.chars += len;
  if (len < min || len > max) {
    c.err(
      'lesson_text_length',
      where,
      '$field is $len characters, must be $min to $max',
    );
  }
  if (v.contains('{{')) c.err('lesson_text_gap', where, '$field has "{{"');
  if (_tagChars.hasMatch(v)) {
    c.err('lesson_text_markup', where, '$field has < or >');
  }
  if (_url.hasMatch(v)) {
    c.err('lesson_text_url', where, '$field has a web address');
  }
  if (_control.hasMatch(v)) {
    c.err('lesson_text_control', where, '$field has a control character');
  }
  final noFrac = v.replaceAll(_frac, '');
  if (_braces.hasMatch(noFrac)) {
    c.err(
      'lesson_text_braces',
      where,
      '$field has a brace that is not a {n/d} fraction',
    );
  }
  for (final m in _frac.allMatches(v)) {
    final d = int.parse(m.group(2)!);
    if (d < 2 || d > 20 || m.group(1)!.length > 6) {
      c.err(
        'lesson_fraction_token',
        where,
        '${m.group(0)}: the bottom number is 2 to 20',
      );
    }
  }
  final low = v.toLowerCase();
  for (final b in LessonLimits.bannedWords) {
    if (RegExp('\\b$b\\b').hasMatch(low)) {
      c.err('lesson_banned_word', where, '$field uses "$b" (an app name)');
    }
  }
  if (living) {
    for (final b in LessonLimits.livingWords) {
      if (RegExp('\\b$b\\b').hasMatch(low)) {
        c.err(
          'lesson_living_word',
          where,
          '$field uses "$b" (no living beings in diagrams)',
        );
      }
    }
  }
}

/// Checks one diagram object (`{kind, data, alt}`) with the lesson rules and adds what it finds to [issues]. The
/// pack validator uses it for an item's `figure`: [altMin] and [altMax] are the alt text limits there, and
/// [extraKeys] the fields the caller checks itself (`needed`).
void checkDiagram(
  List<ContentIssue> issues,
  String where,
  Object? d, {
  int altMin = LessonLimits.altMin,
  int altMax = LessonLimits.altMax,
  Set<String> extraKeys = const {},
}) => _diagram(
  _Ctx(issues),
  where,
  d,
  altMin: altMin,
  altMax: altMax,
  extraKeys: extraKeys,
);

void _diagram(
  _Ctx c,
  String where,
  Object? d, {
  int altMin = LessonLimits.altMin,
  int altMax = LessonLimits.altMax,
  Set<String> extraKeys = const {},
}) {
  if (d == null) return;
  if (d is! Map) {
    c.err('lesson_diagram', where, 'diagram is an object');
    return;
  }
  _only(c, where, d, {'kind', 'data', 'alt', ...extraKeys});
  final kind = d['kind'];
  _text(c, where, 'alt', d['alt'], altMin, altMax, living: true);
  if (kind is! String || !lessonDiagramKinds.contains(kind)) {
    c.err('lesson_diagram_kind', where, 'unknown diagram kind "$kind"');
    return;
  }
  final data = d['data'];
  if (data is! Map) {
    c.err('lesson_diagram_data', where, 'diagram data is an object');
    return;
  }
  _diagramData(c, where, kind, data);
}

void _intIn(
  _Ctx c,
  String where,
  String kind,
  Map m,
  String key,
  int lo,
  int hi, {
  bool required = true,
}) {
  final v = m[key];
  if (v == null && !required) return;
  if (!_isInt(v) || (v as num) < lo || v > hi) {
    c.err(
      'lesson_diagram_data',
      where,
      '$kind: $key is a whole number $lo to $hi',
    );
  }
}

void _label(_Ctx c, String where, String kind, Object? v, String field) {
  if (v == null) return;
  _text(c, where, '$kind $field', v, 1, LessonLimits.labelMax, living: true);
}

void _diagramData(_Ctx c, String where, String kind, Map m) {
  void bad(String msg) => c.err('lesson_diagram_data', where, '$kind: $msg');
  void allowed(Set<String> keys) {
    for (final k in m.keys) {
      if (!keys.contains(k)) bad('unknown field "$k"');
    }
  }

  switch (kind) {
    case 'number_line':
      allowed({'min', 'max', 'step', 'points', 'jumps', 'showZero'});
      final mn = _num(m['min']), mx = _num(m['max']), st = _num(m['step']);
      if (mn == null ||
          mx == null ||
          st == null ||
          mn >= mx ||
          st <= 0 ||
          (mx - mn) / st > 40) {
        bad('min < max, step > 0 and at most 40 steps');
        return;
      }
      final pts = m['points'];
      if (pts != null) {
        if (pts is! List || pts.length > 8) {
          bad('points is a list of up to 8 numbers');
        } else {
          for (final p in pts) {
            final n = p is Map ? _num(p['at']) : _num(p);
            if (n == null || n < mn || n > mx) {
              bad('a point is outside min to max');
            }
            if (p is Map) _label(c, where, kind, p['label'], 'point label');
          }
        }
      }
      final jumps = m['jumps'];
      if (jumps != null) {
        if (jumps is! List || jumps.length > 4) {
          bad('jumps is a list of up to 4');
        } else {
          for (final j in jumps) {
            if (j is! Map) {
              bad('a jump is {from, to, label}');
              continue;
            }
            final a = _num(j['from']), b = _num(j['to']);
            if (a == null ||
                b == null ||
                a < mn ||
                a > mx ||
                b < mn ||
                b > mx) {
              bad('a jump is outside min to max');
            }
            _label(c, where, kind, j['label'], 'jump label');
          }
        }
      }
      if (m['showZero'] != null && m['showZero'] is! bool) {
        bad('showZero is true or false');
      }
    case 'fraction_bar':
      allowed({'parts', 'shaded', 'label'});
      _intIn(c, where, kind, m, 'parts', 2, 20);
      _intIn(
        c,
        where,
        kind,
        m,
        'shaded',
        0,
        _isInt(m['parts']) ? (m['parts'] as num).toInt() : 20,
      );
      _label(c, where, kind, m['label'], 'label');
    case 'grid_array':
      allowed({'rows', 'cols', 'shaded', 'labels'});
      _intIn(c, where, kind, m, 'rows', 1, 20);
      _intIn(c, where, kind, m, 'cols', 1, 20);
      if (_isInt(m['rows']) && _isInt(m['cols'])) {
        _intIn(
          c,
          where,
          kind,
          m,
          'shaded',
          0,
          (m['rows'] as num).toInt() * (m['cols'] as num).toInt(),
        );
      }
      final l = m['labels'];
      if (l != null) {
        if (l is! Map) {
          bad('labels is {rows, cols}');
        } else {
          _label(c, where, kind, l['rows'], 'rows label');
          _label(c, where, kind, l['cols'], 'cols label');
        }
      }
    case 'shape_dims':
      allowed({'shape', 'sides', 'height', 'showArea', 'showPerimeter'});
      if (!const [
        'rectangle',
        'triangle',
        'parallelogram',
      ].contains(m['shape'])) {
        bad('shape is rectangle, triangle or parallelogram');
      }
      final sides = m['sides'];
      if (sides is! List || sides.isEmpty || sides.length > 4) {
        bad('sides is 1 to 4 labels or numbers');
      } else {
        for (final s in sides) {
          if (s is String) {
            _label(c, where, kind, s, 'side');
          } else if (s is! num) {
            bad('a side is a number or a label');
          }
        }
      }
      final h = m['height'];
      if (h != null && h is! num && h is! String) {
        bad('height is a number or a label');
      }
      if (h is String) _label(c, where, kind, h, 'height');
      for (final k in const ['showArea', 'showPerimeter']) {
        if (m[k] != null && m[k] is! bool) bad('$k is true or false');
      }
    case 'angle':
      allowed({'angles', 'labelStyle', 'triangle', 'unknown'});
      final a = m['angles'];
      if (a is! List || a.isEmpty || a.length > 4) {
        bad('angles is 1 to 4 numbers');
      } else {
        num sum = 0;
        for (final v in a) {
          final n = _num(v);
          if (n == null || n <= 0 || n > 360) {
            bad('an angle is above 0 and at most 360');
          } else {
            sum += n;
          }
        }
        if (m['triangle'] == true && (a.length != 3 || sum != 180)) {
          bad('a triangle has 3 angles that add to 180');
        }
        if (m['triangle'] != true && sum > 360) {
          bad('angles add to at most 360');
        }
      }
      if (m['labelStyle'] != null &&
          !const ['degrees', 'letters', 'none'].contains(m['labelStyle'])) {
        bad('labelStyle is degrees, letters or none');
      }
      if (m['unknown'] != null &&
          (!_isInt(m['unknown']) ||
              (m['unknown'] as num) < 0 ||
              (m['unknown'] as num) > 3)) {
        bad('unknown is the index (0 to 3) of the angle drawn as "?"');
      }
    case 'bar_chart':
      allowed({'categories', 'values', 'axisLabel', 'unit'});
      final cats = m['categories'], vals = m['values'];
      if (cats is! List ||
          vals is! List ||
          cats.length < 2 ||
          cats.length > 8 ||
          cats.length != vals.length) {
        bad('categories and values are lists of the same length, 2 to 8');
      } else {
        for (final x in cats) {
          _text(c, where, '$kind category', x, 1, 14, living: true);
        }
        for (final v in vals) {
          final n = _num(v);
          if (n == null || n < 0 || n > 10000) bad('a value is 0 to 10000');
        }
      }
      _label(c, where, kind, m['axisLabel'], 'axisLabel');
      if (m['unit'] != null) _text(c, where, '$kind unit', m['unit'], 1, 10);
    case 'ratio_blocks':
      allowed({'rows', 'perBlock'});
      final rows = m['rows'];
      if (rows is! List || rows.isEmpty || rows.length > 3) {
        bad('rows is 1 to 3 rows');
      } else {
        for (final r in rows) {
          if (r is! Map) {
            bad('a row is {count, label}');
            continue;
          }
          _intIn(c, where, kind, r, 'count', 1, 20);
          _label(c, where, kind, r['label'], 'row label');
        }
      }
      if (m['perBlock'] != null) {
        _text(c, where, '$kind perBlock', m['perBlock'], 1, 12);
      }

    case 'fraction_circle':
      allowed({'parts', 'shaded', 'label'});
      _intIn(c, where, kind, m, 'parts', 2, 12);
      _intIn(
        c,
        where,
        kind,
        m,
        'shaded',
        0,
        _isInt(m['parts']) ? (m['parts'] as num).toInt() : 12,
      );
      _label(c, where, kind, m['label'], 'label');
    case 'pie_chart':
      allowed({'slices', 'unit'});
      final sl = m['slices'];
      if (sl is! List || sl.length < 2 || sl.length > 6) {
        bad('slices is 2 to 6 slices {label, value}');
      } else {
        for (final x in sl) {
          if (x is! Map) {
            bad('a slice is {label, value}');
            continue;
          }
          _text(c, where, '$kind slice label', x['label'], 1, 12, living: true);
          final v = _num(x['value']);
          if (v == null || v <= 0 || v > 10000) {
            bad('a slice value is above 0 and at most 10000');
          }
        }
      }
      if (m['unit'] != null) _text(c, where, '$kind unit', m['unit'], 1, 10);
    case 'dot_plot':
      allowed({'min', 'max', 'values', 'label'});
      final mnO = m['min'], mxO = m['max'], vals = m['values'];
      final mn = _num(mnO), mx = _num(mxO);
      if (!_isInt(mnO) || !_isInt(mxO) || mn! >= mx! || mx - mn > 20) {
        bad('min and max are whole numbers, min < max, at most 20 apart');
      } else if (vals is! List || vals.length != (mx - mn).toInt() + 1) {
        bad('values has one count for each number from min to max');
      } else {
        for (final v in vals) {
          if (!_isInt(v) || (v as num) < 0 || v > 12) {
            bad('each count is a whole number 0 to 12');
          }
        }
      }
      _label(c, where, kind, m['label'], 'label');
    case 'balance':
      allowed({'left', 'right', 'unknownLabel'});
      for (final side in const ['left', 'right']) {
        final l = m[side];
        if (l is! List || l.isEmpty || l.length > 6) {
          bad('$side is 1 to 6 blocks');
          continue;
        }
        for (final b in l) {
          if (b is String) {
            _text(c, where, '$kind block', b, 1, 6, living: true);
          } else if (b is! num || b < 0 || b > 999) {
            bad('a block is a number 0 to 999 or a short label');
          }
        }
      }
      _label(c, where, kind, m['unknownLabel'], 'unknownLabel');
    case 'tile_pattern':
      allowed({'terms', 'showTable', 'perRow'});
      final t = m['terms'];
      if (t is! List || t.length < 2 || t.length > 5) {
        bad('terms is 2 to 5 tile counts');
      } else {
        for (final v in t) {
          if (!_isInt(v) || (v as num) < 1 || v > 30) {
            bad('a tile count is a whole number 1 to 30');
          }
        }
      }
      if (m['showTable'] != null && m['showTable'] is! bool) {
        bad('showTable is true or false');
      }
      _intIn(c, where, kind, m, 'perRow', 1, 10, required: false);
    case 'factor_tree':
      allowed({'n'});
      final n = m['n'];
      if (!_isInt(n) || (n as num) < 4 || n > 999) {
        bad('n is a whole number 4 to 999');
      } else {
        final f = lessonPrimeFactors(n.toInt());
        if (f.length < 2) {
          bad('n must not be a prime number');
        } else if (f.length > 6) {
          bad('n has too many prime factors to draw (at most 6)');
        }
      }
    case 'coord_plane':
      allowed({'range', 'points', 'polygon', 'image', 'mirrorLine'});
      _intIn(c, where, kind, m, 'range', 2, 10);
      final r = _isInt(m['range']) ? (m['range'] as num).toInt() : 10;
      bool inRange(Object? v) {
        final n = _num(v);
        return n != null && n >= -r && n <= r;
      }

      final pts = m['points'];
      if (pts != null) {
        if (pts is! List || pts.length > 8) {
          bad('points is up to 8 points {x, y, label}');
        } else {
          for (final p in pts) {
            if (p is! Map || !inRange(p['x']) || !inRange(p['y'])) {
              bad('a point is {x, y} inside the range');
              continue;
            }
            _label(c, where, kind, p['label'], 'point label');
          }
        }
      }
      for (final key in const ['polygon', 'image']) {
        final poly = m[key];
        if (poly == null) continue;
        if (poly is! List || poly.length < 3 || poly.length > 6) {
          bad('$key is 3 to 6 corners [x, y]');
          continue;
        }
        for (final v in poly) {
          if (v is! List || v.length != 2 || !inRange(v[0]) || !inRange(v[1])) {
            bad('a $key corner is [x, y] inside the range');
          }
        }
      }
      final ml = m['mirrorLine'];
      if (ml != null) {
        if (ml is! Map ||
            (ml['axis'] != 'x' && ml['axis'] != 'y') ||
            !inRange(ml['at'])) {
          bad('mirrorLine is {axis: x or y, at: a number in the range}');
        }
      }
    case 'coins_notes':
      allowed({'items', 'total'});
      final it = m['items'];
      if (it is! List || it.isEmpty || it.length > 6) {
        bad('items is 1 to 6 entries {value, count}');
      } else {
        var all = 0;
        for (final x in it) {
          if (x is! Map) {
            bad('an entry is {value, count}');
            continue;
          }
          final v = _num(x['value']);
          if (v == null || !lessonMoneyValues.contains(v)) {
            bad(
              'a value is one of 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100',
            );
          }
          _intIn(c, where, kind, x, 'count', 1, 10);
          if (_isInt(x['count'])) all += (x['count'] as num).toInt();
        }
        if (all > 12) bad('at most 12 coins and notes in all');
      }
      if (m['total'] != null && m['total'] is! bool) {
        bad('total is true or false');
      }
    case 'price_compare':
      allowed({'a', 'b', 'perSize'});
      for (final side in const ['a', 'b']) {
        final x = m[side];
        if (x is! Map) {
          bad('$side is {price, size, unit}');
          continue;
        }
        for (final k in x.keys) {
          if (!const {'price', 'size', 'unit', 'label'}.contains(k)) {
            bad('unknown field "$k" in $side');
          }
        }
        final pr = _num(x['price']), sz = _num(x['size']);
        if (pr == null || pr < 0.01 || pr > 1000) {
          bad('$side price is 0.01 to 1000');
        }
        if (sz == null || sz <= 0 || sz > 100000) {
          bad('$side size is above 0 and at most 100000');
        }
        _text(c, where, '$kind unit', x['unit'], 1, 8, living: true);
        if (x['label'] != null) {
          _text(c, where, '$kind label', x['label'], 1, 10, living: true);
        }
      }
      if (m['perSize'] != null &&
          !const [1, 10, 100, 1000].contains(m['perSize'])) {
        bad('perSize is 1, 10, 100 or 1000');
      }
    case 'spinner_dice':
      allowed({'sectors', 'faces'});
      final sec = m['sectors'], fc = m['faces'];
      if ((sec == null) == (fc == null)) {
        bad('give either sectors or faces');
      } else if (sec != null) {
        if (sec is! List || sec.length < 2 || sec.length > 12) {
          bad('sectors is 2 to 12 sectors {label, size}');
        } else {
          for (final x in sec) {
            if (x is! Map) {
              bad('a sector is {label, size}');
              continue;
            }
            _text(
              c,
              where,
              '$kind sector label',
              x['label'],
              1,
              8,
              living: true,
            );
            _intIn(c, where, kind, x, 'size', 1, 12, required: false);
          }
        }
      } else {
        if (fc is! List || fc.isEmpty || fc.length > 6) {
          bad('faces is 1 to 6 die faces');
        } else {
          for (final v in fc) {
            if (!_isInt(v) || (v as num) < 1 || v > 6) {
              bad('a die face is a whole number 1 to 6');
            }
          }
        }
      }
    case 'probability_bar':
      allowed({'marks', 'words'});
      final mk = m['marks'];
      if (mk == null) {
        bad('marks is 1 to 5 marks {at, label}');
      } else {
        if (mk is! List || mk.isEmpty || mk.length > 5) {
          bad('marks is 1 to 5 marks {at, label}');
        } else {
          for (final x in mk) {
            if (x is! Map) {
              bad('a mark is {at, label}');
              continue;
            }
            final at = _num(x['at']);
            if (at == null || at < 0 || at > 1) bad('a mark is at 0 to 1');
            _text(
              c,
              where,
              '$kind mark label',
              x['label'],
              1,
              14,
              living: true,
            );
          }
        }
      }
      if (m['words'] != null && m['words'] is! bool) {
        bad('words is true or false');
      }
    case 'clock_face':
      allowed({'hour', 'minute', 'span', 'label'});
      _intIn(c, where, kind, m, 'hour', 1, 12);
      _intIn(c, where, kind, m, 'minute', 0, 59);
      _intIn(c, where, kind, m, 'span', 1, 180, required: false);
      _label(c, where, kind, m['label'], 'label');
    case 'rate_table':
      allowed({'rows', 'rowLabels', 'factor'});
      final rw = m['rows'];
      if (rw is! List || rw.length != 2 || rw[0] is! List || rw[1] is! List) {
        bad('rows is two lists of cells');
      } else {
        final a = rw[0] as List, b = rw[1] as List;
        if (a.length != b.length || a.length < 2 || a.length > 5) {
          bad('each row has the same 2 to 5 cells');
        } else {
          for (final v in [...a, ...b]) {
            if (v is String) {
              _text(c, where, '$kind cell', v, 1, 8, living: true);
            } else if (v is! num) {
              bad('a cell is a number or a short label');
            }
          }
        }
      }
      final rl = m['rowLabels'];
      if (rl != null) {
        if (rl is! List || rl.length != 2) {
          bad('rowLabels is two short labels');
        } else {
          for (final v in rl) {
            _text(c, where, '$kind row label', v, 1, 12, living: true);
          }
        }
      }
      if (m['factor'] != null) {
        _text(c, where, '$kind factor', m['factor'], 1, 8);
      }
    case 'data_table':
      allowed({'headers', 'rows', 'caption'});
      final hs = m['headers'];
      if (hs is! List ||
          hs.length < DataTableLimits.columnsMin ||
          hs.length > DataTableLimits.columnsMax) {
        bad(
          'headers is a list of ${DataTableLimits.columnsMin} to '
          '${DataTableLimits.columnsMax} labels',
        );
        return;
      }
      for (final h in hs) {
        _text(
          c,
          where,
          '$kind header',
          h,
          1,
          DataTableLimits.cellMax,
          living: true,
        );
      }
      final rs = m['rows'];
      if (rs is! List ||
          rs.length < DataTableLimits.rowsMin ||
          rs.length > DataTableLimits.rowsMax) {
        bad(
          'rows is a list of ${DataTableLimits.rowsMin} to '
          '${DataTableLimits.rowsMax} rows',
        );
      } else {
        for (final r in rs) {
          if (r is! List || r.length != hs.length) {
            bad('every row has one cell per header');
            continue;
          }
          for (final v in r) {
            if (v is String) {
              _text(
                c,
                where,
                '$kind cell',
                v,
                1,
                DataTableLimits.cellMax,
                living: true,
              );
            } else if (v is! num || !v.isFinite) {
              bad('a cell is a number or a short label');
            }
          }
        }
      }
      if (m['caption'] != null) {
        _text(
          c,
          where,
          '$kind caption',
          m['caption'],
          1,
          DataTableLimits.captionMax,
          living: true,
        );
      }
  }
}

/// The prime factors of [n] in order (2 x 2 x 3 for 12). Used by the checker and the `factor_tree` painter.
List<int> lessonPrimeFactors(int n) {
  final out = <int>[];
  var x = n;
  for (var p = 2; p * p <= x; p++) {
    while (x % p == 0) {
      out.add(p);
      x ~/= p;
    }
  }
  if (x > 1) out.add(x);
  return out;
}

/// One valid `data` object per kind: used by tests, the editor preview and the diagram gallery.
const Map<String, Map<String, dynamic>> lessonDiagramSamples = {
  'number_line': {
    'min': -10,
    'max': 10,
    'step': 1,
    'points': [-6, 4],
    'jumps': [
      {'from': -6, 'to': 4, 'label': '+10'},
    ],
  },
  'fraction_bar': {'parts': 4, 'shaded': 3, 'label': '3 of 4 parts'},
  'grid_array': {
    'rows': 3,
    'cols': 5,
    'shaded': 15,
    'labels': {'rows': '3 rows', 'cols': '5 columns'},
  },
  'shape_dims': {
    'shape': 'triangle',
    'sides': [10],
    'height': 6,
    'showArea': true,
  },
  'angle': {
    'angles': [50, 60, 70],
    'triangle': true,
    'labelStyle': 'degrees',
    'unknown': 2,
  },
  'bar_chart': {
    'categories': ['2', '3', '4'],
    'values': [1, 3, 1],
    'axisLabel': 'Number',
  },
  'ratio_blocks': {
    'rows': [
      {'count': 2, 'label': 'red'},
      {'count': 3, 'label': 'blue'},
    ],
  },
  'fraction_circle': {'parts': 8, 'shaded': 3, 'label': '3 of 8 parts'},
  'pie_chart': {
    'slices': [
      {'label': 'Red', 'value': 8},
      {'label': 'Blue', 'value': 6},
      {'label': 'Green', 'value': 4},
      {'label': 'Gold', 'value': 2},
    ],
  },
  'dot_plot': {
    'min': 1,
    'max': 6,
    'values': [1, 2, 4, 3, 2, 1],
    'label': 'Score',
  },
  'balance': {
    'left': ['x', 3],
    'right': [8],
    'unknownLabel': 'x + 3 = 8',
  },
  'tile_pattern': {
    'terms': [3, 5, 7],
    'showTable': true,
    'perRow': 1,
  },
  'factor_tree': {'n': 60},
  'coord_plane': {
    'range': 5,
    'polygon': [
      [1, 1],
      [3, 1],
      [3, 3],
    ],
    'image': [
      [-1, 1],
      [-3, 1],
      [-3, 3],
    ],
    'mirrorLine': {'axis': 'x', 'at': 0},
  },
  'coins_notes': {
    'items': [
      {'value': 5, 'count': 1},
      {'value': 0.5, 'count': 2},
      {'value': 0.1, 'count': 3},
    ],
    'total': true,
  },
  'price_compare': {
    'a': {'price': 2.4, 'size': 300, 'unit': 'g'},
    'b': {'price': 3.6, 'size': 500, 'unit': 'g'},
    'perSize': 100,
  },
  'spinner_dice': {
    'sectors': [
      {'label': 'Red', 'size': 3},
      {'label': 'Blue', 'size': 2},
      {'label': 'Green', 'size': 1},
    ],
  },
  'probability_bar': {
    'marks': [
      {'at': 0.5, 'label': 'coin: heads'},
      {'at': 0.17, 'label': 'roll a 6'},
    ],
  },
  'clock_face': {'hour': 3, 'minute': 25, 'span': 40},
  'rate_table': {
    'rows': [
      [1, 2, 3],
      [4, 8, 12],
    ],
    'rowLabels': ['Packs', 'Pens'],
    'factor': '× 2',
  },
  'data_table': {
    'headers': ['Day', 'Rain (mm)', 'Top (°C)'],
    'rows': [
      ['Monday', 12, 21.5],
      ['Tuesday', 0, 24],
      ['Wednesday', 3.5, 19],
    ],
    'caption': 'Weather this week',
  },
};
