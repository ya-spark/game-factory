/// Pack validator. Pure Dart: file access is injected through [AssetChecker].
library;

import 'expression.dart';
import 'format_limits.dart';
import 'lesson_validator.dart' show checkDiagram;
import 'models.dart';
import 'numeric.dart';
import 'skills.dart';
import 'spelling.dart';

/// Answers "does this asset exist" and "is it listed in assets/LICENSES.md".
class AssetChecker {
  const AssetChecker({required this.exists, required this.licensesText});
  final bool Function(String path) exists;
  final String licensesText;

  bool isListed(String path) => licensesText.contains(path);
}

final RegExp _idForm = RegExp(r'^[a-z0-9][a-z0-9_.-]*$');
final RegExp _gapForm = RegExp(r'\{\{(\d+)\}\}');
final RegExp _markupForm = RegExp(r'</?[A-Za-z][^>]*>|&[A-Za-z]+;|&#\d+;');
final RegExp _lettersOnly = RegExp(r'^\p{L}+$', unicode: true);

const _commonKeys = {
  'id',
  'seq',
  'difficulty',
  'type',
  'topic',
  'explanation',
  'image',
  'image_alt',
  'audio',
  'expression',
  'skill',
  'figure',
  'calculator',
};
const Map<ItemType, Set<String>> _typeKeys = {
  ItemType.mcq: {'prompt', 'options', 'correct'},
  ItemType.series: {'prompt', 'steps'},
  ItemType.pairs: {'prompt', 'pairs'},
  ItemType.word: {'answer', 'hint', 'letters'},
  ItemType.category: {'prompt', 'categories', 'items'},
  ItemType.numeric: {'prompt', 'answer', 'tolerance', 'unit'},
  ItemType.cloze: {'text', 'gaps', 'choices'},
};
const _packKeys = {
  'id',
  'version',
  'lang',
  'subject',
  'year',
  'topic',
  'title',
  'product_id',
  'tier',
  'status',
  'licence',
  'preview',
  'items',
};
const _previewKeys = {'description', 'outline', 'item_ids'};

/// Validates one pack (decoded JSON). Pass [assets] to check image and audio
/// files. [fileLabel] only names the pack in messages.
ValidationResult validatePack(
  Object? json, {
  required Topics topics,
  AssetChecker? assets,
  String? fileLabel,
}) {
  final v = _PackValidator(topics, assets, fileLabel);
  v.run(json);
  return ValidationResult(v.issues);
}

/// Validates many packs and adds the cross-pack checks (unique pack ids and
/// item ids across all packs).
ValidationResult validatePacks(
  List<MapEntry<String, Object?>> packs, {
  required Topics topics,
  AssetChecker? assets,
  SkillMap? skills,
}) {
  final issues = <ContentIssue>[];
  final packIds = <String, String>{};
  final itemIds = <String, String>{};
  for (final p in packs) {
    issues.addAll(
      validatePack(
        p.value,
        topics: topics,
        assets: assets,
        fileLabel: p.key,
      ).issues,
    );
    final j = p.value;
    if (j is! Map) continue;
    final pid = j['id'];
    if (pid is String) {
      final prev = packIds[pid];
      if (prev != null) {
        issues.add(
          ContentIssue(
            Severity.error,
            'duplicate_pack_id',
            p.key,
            'pack id "$pid" is also used by $prev',
          ),
        );
      }
      packIds[pid] = p.key;
    }
    final items = j['items'];
    if (items is List) {
      for (final it in items) {
        final id = it is Map ? it['id'] : null;
        if (id is! String) continue;
        final prev = itemIds[id];
        if (prev != null && prev != p.key) {
          issues.add(
            ContentIssue(
              Severity.error,
              'duplicate_id',
              p.key,
              'item id "$id" is also used in $prev',
            ),
          );
        }
        itemIds[id] = p.key;
      }
    }
  }
  if (skills != null) issues.addAll(validateSkillCoverage(packs, skills));
  return ValidationResult(issues);
}

class _PackValidator {
  _PackValidator(this.topics, this.assets, String? label) : label = label ?? '';
  final Topics topics;
  final AssetChecker? assets;
  final String label;
  final List<ContentIssue> issues = [];

  String _packWhere = '';

  void _err(String code, String where, String msg) =>
      issues.add(ContentIssue(Severity.error, code, where, msg));
  void _warn(String code, String where, String msg) =>
      issues.add(ContentIssue(Severity.warning, code, where, msg));

  bool _text(Object? v) => v is String && v.trim().isNotEmpty;

  /// A breach of the format envelope (`docs/FORMAT-CONSTRAINTS.md`); games rely on these limits.
  void _limit(String where, String msg) => _err('format_limit', where, msg);

  void _len(String? s, int max, String label, String w) {
    if (s != null && textLength(s) > max) {
      _limit(w, '$label is ${textLength(s)} characters; the limit is $max');
    }
  }

  void _count(int n, int min, int max, String label, String w) {
    if (n < min || n > max) {
      _limit(w, '$label has $n; it needs $min to $max');
    }
  }

  /// Prompt of a format that requires one, within the common limit.
  void _prompt(Map it, String w) {
    _len(_reqText(it, 'prompt', w), CommonLimits.promptMax, 'prompt', w);
  }

  /// Plain text only: no markup, no leading or trailing spaces. Emoji are allowed: Foundation items
  /// use them as simple pictures. Reported once per item.
  void _plainText(Map it, String w) {
    var space = false, markup = false;
    void scan(Object? v) {
      if (v is String) {
        if (v != v.trim()) space = true;
        if (_markupForm.hasMatch(v)) markup = true;
      } else if (v is List) {
        v.forEach(scan);
      } else if (v is Map) {
        for (final e in v.entries) {
          if (const {
            'id',
            'image',
            'audio',
            'type',
            'topic',
            'expression',
          }.contains(e.key)) {
            continue;
          }
          scan(e.value);
        }
      }
    }

    scan(it);
    if (space) _limit(w, 'text has a leading or trailing space');
    if (markup) _limit(w, 'text must be plain: no markup');
  }

  /// Requires a non-empty string field.
  String? _reqText(Map m, String key, String where, {String? code}) {
    final v = m[key];
    if (v == null || (v is String && v.trim().isEmpty)) {
      _err(
        code ?? (v == null ? 'schema' : 'empty_text'),
        where,
        '"$key" is ${v == null ? 'missing' : 'empty'}',
      );
      return null;
    }
    if (v is! String) {
      _err('schema', where, '"$key" must be text');
      return null;
    }
    return v;
  }

  List<String>? _textList(Map m, String key, String where, {int min = 1}) {
    final v = m[key];
    if (v is! List) {
      _err('schema', where, '"$key" must be a list');
      return null;
    }
    if (v.length < min) {
      _err('schema', where, '"$key" needs at least $min entries');
    }
    final out = <String>[];
    for (var i = 0; i < v.length; i++) {
      if (!_text(v[i])) {
        _err('empty_text', where, '"$key" entry ${i + 1} is empty or not text');
      } else {
        out.add(v[i] as String);
      }
    }
    return out;
  }

  void _unknownKeys(Map m, Set<String> allowed, String where) {
    for (final k in m.keys) {
      if (!allowed.contains(k)) _err('schema', where, 'unknown field "$k"');
    }
  }

  void run(Object? json) {
    final tag = label.isEmpty ? 'pack' : label;
    if (json is! Map) {
      _err('schema', tag, 'pack must be a JSON object');
      return;
    }
    final pack = json;
    _packWhere = pack['id'] is String ? '$tag(${pack['id']})' : tag;
    final w = _packWhere;
    _unknownKeys(pack, _packKeys, w);

    final id = _reqText(pack, 'id', w);
    if (id != null && !_idForm.hasMatch(id)) {
      _err('schema', w, 'id "$id" must be lowercase letters, digits, _ . -');
    }
    final version = pack['version'];
    if (version is! int || version < 1) {
      _err('schema', w, '"version" must be a whole number, 1 or more');
    }
    if (pack['lang'] != contentLang) {
      _err('schema', w, '"lang" must be "$contentLang"');
    }
    if (pack['licence'] != contentLicence) {
      _err('schema', w, '"licence" must be "$contentLicence"');
    }
    _reqText(pack, 'title', w);

    final subject = pack['subject'];
    final year = pack['year'];
    final topic = pack['topic'];
    var subjectOk = false;
    if (subject is! String || !topics.hasSubject(subject)) {
      _err(
        'unknown_subject',
        w,
        'subject "$subject" is not in the topics file',
      );
    } else {
      subjectOk = true;
    }
    var yearOk = false;
    if (year is! int || year < 0 || year > 12) {
      _err('schema', w, '"year" must be 0 (Foundation) to 12');
    } else {
      yearOk = true;
    }
    var allowed = <String>{};
    if (subjectOk && yearOk) {
      allowed = topics.topicsFor(subject as String, year as int);
    }
    if (!_text(topic)) {
      _err('schema', w, '"topic" is missing');
    } else if (subjectOk && yearOk && !allowed.contains(topic)) {
      _err(
        'unknown_topic',
        w,
        'topic "$topic" is not in the topics file for $subject year $year',
      );
    }

    final productId = pack['product_id'];
    if (productId != null && !_text(productId)) {
      _err('schema', w, '"product_id" must be null or a product id');
    }
    final isExtra = _text(productId);
    final status = pack['status'];
    if (status != null && status != 'draft' && status != 'live') {
      _err('schema', w, '"status" must be draft or live');
    }
    final tier = pack['tier'];
    if (tier != null && !_text(tier)) {
      _err('schema', w, '"tier" must be a price tier id');
    }

    final itemsRaw = pack['items'];
    final itemIds = <String>{};
    final topicCounts = <String, int>{};
    var itemCount = 0;
    if (itemsRaw is! List || itemsRaw.isEmpty) {
      _err('schema', w, '"items" must be a non-empty list');
    } else {
      itemCount = itemsRaw.length;
      final seqs = <int>{};
      for (var i = 0; i < itemsRaw.length; i++) {
        final it = itemsRaw[i];
        final where = '$w item ${i + 1}';
        if (it is! Map) {
          _err('schema', where, 'item must be a JSON object');
          continue;
        }
        _item(
          it,
          where,
          itemIds,
          seqs,
          allowed: allowed,
          topicsKnown: subjectOk && yearOk,
          packTopic: topic is String ? topic : null,
          topicCounts: topicCounts,
        );
      }
      if (itemCount < minPackItems) {
        _warn(
          'pack_size',
          w,
          'pack has $itemCount items; aim for $minPackItems to $maxPackItems',
        );
      } else if (itemCount > maxPackItems) {
        _warn(
          'pack_size',
          w,
          'pack has $itemCount items; aim for $minPackItems to $maxPackItems',
        );
      }
    }

    _preview(
      pack,
      w,
      isExtra,
      itemIds,
      topicCounts,
      allowed,
      topicsKnown: subjectOk && yearOk,
    );
  }

  void _preview(
    Map pack,
    String w,
    bool isExtra,
    Set<String> itemIds,
    Map<String, int> topicCounts,
    Set<String> allowed, {
    required bool topicsKnown,
  }) {
    final p = pack['preview'];
    if (p == null) {
      if (isExtra) _err('schema', w, 'an extra pack needs a "preview"');
      return;
    }
    final pw = '$w preview';
    if (p is! Map) {
      _err('schema', pw, 'preview must be an object');
      return;
    }
    _unknownKeys(p, _previewKeys, pw);
    _reqText(p, 'description', pw);

    final ids = p['item_ids'];
    if (ids is! List) {
      _err('schema', pw, '"item_ids" must be a list (may be empty)');
    } else {
      final seen = <String>{};
      for (final id in ids) {
        if (id is! String || !itemIds.contains(id)) {
          _err(
            'preview_id',
            pw,
            'preview id "$id" is not an item in this pack',
          );
        } else if (!seen.add(id)) {
          _err('preview_id', pw, 'preview id "$id" is listed twice');
        }
      }
    }

    final outline = p['outline'];
    if (outline is! List || outline.isEmpty) {
      _err('schema', pw, '"outline" must list topic names and item counts');
      return;
    }
    final declared = <String, int>{};
    for (var i = 0; i < outline.length; i++) {
      final o = outline[i];
      final ow = '$pw outline ${i + 1}';
      if (o is! Map) {
        _err('schema', ow, 'outline entry must be an object');
        continue;
      }
      _unknownKeys(o, {'topic', 'count'}, ow);
      final t = _reqText(o, 'topic', ow);
      final c = o['count'];
      if (c is! int || c < 0) {
        _err('schema', ow, '"count" must be a whole number');
        continue;
      }
      if (t == null) continue;
      if (topicsKnown && !allowed.contains(t)) {
        _err('unknown_topic', ow, 'topic "$t" is not in the topics file');
      }
      if (declared.containsKey(t)) {
        _err('outline_count', ow, 'topic "$t" is listed twice');
      }
      declared[t] = c;
    }
    final keys = {...declared.keys, ...topicCounts.keys};
    for (final t in keys) {
      if ((declared[t] ?? 0) != (topicCounts[t] ?? 0)) {
        _err(
          'outline_count',
          pw,
          'topic "$t": outline says ${declared[t] ?? 0}, the pack has ${topicCounts[t] ?? 0}',
        );
      }
    }
  }

  void _item(
    Map it,
    String where,
    Set<String> ids,
    Set<int> seqs, {
    required Set<String> allowed,
    required bool topicsKnown,
    required String? packTopic,
    required Map<String, int> topicCounts,
  }) {
    final id = it['id'];
    var w = where;
    if (_text(id)) {
      w = '$where (${it['id']})';
      if (!_idForm.hasMatch(id as String)) {
        _err('schema', w, 'id "$id" must be lowercase letters, digits, _ . -');
      }
      if (!ids.add(id)) _err('duplicate_id', w, 'id "$id" is used twice');
    } else {
      _err('schema', w, '"id" is missing');
    }

    final seq = it['seq'];
    if (seq is! int || seq < 1) {
      _err('schema', w, '"seq" must be a whole number, 1 or more');
    } else if (!seqs.add(seq)) {
      _err('duplicate_seq', w, 'seq $seq is used twice in this pack');
    }
    final d = it['difficulty'];
    if (d is! int || d < 1 || d > 5) {
      _err('schema', w, '"difficulty" must be 1 to 5');
    }
    if (it.containsKey('skill') && !_text(it['skill'])) {
      _err('schema', w, '"skill" must name a rung of the topic');
    }

    final itemTopic = it.containsKey('topic') ? it['topic'] : packTopic;
    if (it.containsKey('topic') && !_text(itemTopic)) {
      _err('schema', w, '"topic" is empty');
    } else if (itemTopic is String) {
      if (topicsKnown && !allowed.contains(itemTopic)) {
        _err(
          'unknown_topic',
          w,
          'topic "$itemTopic" is not in the topics file',
        );
      }
      topicCounts[itemTopic] = (topicCounts[itemTopic] ?? 0) + 1;
    }

    if (!it.containsKey('explanation') || it['explanation'] == null) {
      _err('missing_explanation', w, 'every item needs an "explanation"');
    } else if (!_text(it['explanation'])) {
      _err('missing_explanation', w, '"explanation" is empty');
    } else if (it['explanation'] is String) {
      _len(
        it['explanation'] as String,
        CommonLimits.explanationMax,
        'explanation',
        w,
      );
    }

    final type = ItemType.parse(it['type']);
    if (type == null) {
      _err(
        'schema',
        w,
        '"type" must be one of ${ItemType.values.map((t) => t.name).join(', ')}',
      );
      return;
    }
    _unknownKeys(it, {..._commonKeys, ..._typeKeys[type]!}, w);
    _assets(it, w);
    _plainText(it, w);
    _figure(it, w);
    if (it.containsKey('calculator') && it['calculator'] is! bool) {
      _err('schema', w, '"calculator" must be true or false');
    }

    switch (type) {
      case ItemType.mcq:
        _mcq(it, w);
      case ItemType.series:
        _series(it, w);
      case ItemType.pairs:
        _pairs(it, w);
      case ItemType.word:
        _word(it, w);
      case ItemType.category:
        _category(it, w);
      case ItemType.numeric:
        _numeric(it, w);
      case ItemType.cloze:
        _cloze(it, w);
    }
    _spelling(it, w);
  }

  void _assets(Map it, String w) {
    final image = it['image'];
    if (it.containsKey('image')) {
      if (!_text(image)) {
        _err('schema', w, '"image" is empty');
      } else {
        _asset(image as String, w);
        if (!_text(it['image_alt'])) {
          _err('missing_image_alt', w, 'an image needs "image_alt" text');
        } else {
          _len(
            it['image_alt'] as String,
            CommonLimits.imageAltMax,
            'image_alt',
            w,
          );
        }
      }
    } else if (it.containsKey('image_alt') && !_text(it['image_alt'])) {
      _err('empty_text', w, '"image_alt" is empty');
    }
    if (it.containsKey('audio')) {
      if (!_text(it['audio'])) {
        _err('schema', w, '"audio" is empty');
      } else {
        _asset(it['audio'] as String, w);
      }
    }
  }

  /// `figure`: a diagram with the lesson rules (`checkDiagram`), alt text 1 to [CommonLimits.imageAltMax]
  /// characters, and `needed` (optional, true or false).
  void _figure(Map it, String w) {
    if (!it.containsKey('figure')) return;
    final f = it['figure'];
    if (f is! Map) {
      _err('lesson_diagram', w, '"figure" must be a diagram object');
      return;
    }
    checkDiagram(
      issues,
      w,
      f,
      altMin: 1,
      altMax: CommonLimits.imageAltMax,
      extraKeys: const {'needed'},
    );
    if (f.containsKey('needed') && f['needed'] is! bool) {
      _err('schema', w, '"figure.needed" must be true or false');
    }
  }

  void _asset(String path, String w) {
    final a = assets;
    if (path.startsWith('/') || path.split('/').contains('..')) {
      _err('asset_path', w, 'asset path "$path" must be relative, no ".."');
      return;
    }
    if (a == null) return;
    if (!a.exists(path)) {
      _err('asset_missing', w, 'asset file "$path" does not exist');
    }
    if (!a.isListed(path)) {
      _err(
        'asset_license',
        w,
        'asset "$path" is not listed in assets/LICENSES.md',
      );
    }
  }

  void _mcq(Map it, String w) {
    _prompt(it, w);
    final options = _textList(it, 'options', w, min: 2);
    if (options != null) {
      if (options.length > McqLimits.optionsMax) {
        _count(
          options.length,
          McqLimits.optionsMin,
          McqLimits.optionsMax,
          'options',
          w,
        );
      }
      for (final o in options) {
        _len(o, McqLimits.optionMax, 'option "$o"', w);
      }
    }
    final correct = it['correct'];
    final idx = <int>[];
    if (correct is int) {
      idx.add(correct);
    } else if (correct is List && correct.isNotEmpty) {
      for (final c in correct) {
        if (c is int) {
          idx.add(c);
        } else {
          _err('bad_correct', w, '"correct" must hold option indexes');
        }
      }
    } else {
      _err('bad_correct', w, '"correct" must be an index or a list of indexes');
    }
    if (options == null) return;
    var good = true;
    for (final c in idx) {
      if (c < 0 || c >= (it['options'] as List).length) {
        _err('bad_correct', w, 'correct index $c is outside the options');
        good = false;
      }
    }
    if (idx.toSet().length != idx.length) {
      _err('bad_correct', w, '"correct" lists an index twice');
      good = false;
    }
    // Exactly two correct options only with exactly four options (exam-only items); otherwise exactly one.
    final optionCount = (it['options'] as List).length;
    if (idx.length == 2 && optionCount != McqLimits.twoCorrectOptions) {
      _limit(
        w,
        'two correct options need exactly ${McqLimits.twoCorrectOptions} options, not $optionCount',
      );
    } else if (idx.length > 2) {
      _limit(
        w,
        '"correct" must name one option (or two of four), not ${idx.length}',
      );
    }
    if (options.toSet().length != options.length) {
      _err('schema', w, 'two options have the same text');
    }
    if (it.containsKey('expression') && good && idx.length == 1) {
      final opt = (it['options'] as List)[idx.single];
      _expression(it, w, numericFromJson(opt));
    } else if (it.containsKey('expression') && idx.length != 1) {
      _err('expression', w, 'an expression needs exactly one correct option');
    }
  }

  void _series(Map it, String w) {
    _prompt(it, w);
    final steps = _textList(it, 'steps', w, min: 0);
    if (steps == null) return;
    _count(
      steps.length,
      SeriesLimits.stepsMin,
      SeriesLimits.stepsMax,
      'steps',
      w,
    );
    if (steps.toSet().length != steps.length) {
      _limit(w, 'two steps have the same text');
    }
    for (final t in steps) {
      _len(t, SeriesLimits.stepMax, 'step "$t"', w);
    }
  }

  void _pairs(Map it, String w) {
    if (it.containsKey('prompt')) _prompt(it, w);
    final pairs = it['pairs'];
    if (pairs is! List) {
      _err('schema', w, '"pairs" must be a list of left and right');
      return;
    }
    _count(
      pairs.length,
      PairsLimits.pairsMin,
      PairsLimits.pairsMax,
      'pairs',
      w,
    );
    final lefts = <String>{};
    final rights = <String>{};
    for (var i = 0; i < pairs.length; i++) {
      final p = pairs[i];
      if (p is! Map) {
        _err('schema', w, 'pair ${i + 1} must have "left" and "right"');
        continue;
      }
      _unknownKeys(p, {'left', 'right'}, '$w pair ${i + 1}');
      final l = _reqText(p, 'left', '$w pair ${i + 1}');
      final r = _reqText(p, 'right', '$w pair ${i + 1}');
      if (l != null && !lefts.add(l)) {
        _err('schema', w, 'left "$l" appears twice');
      }
      if (r != null && !rights.add(r)) {
        _limit(w, 'right "$r" appears twice, so matching would be ambiguous');
      }
      _len(l, PairsLimits.sideMax, 'left "$l"', w);
      _len(r, PairsLimits.sideMax, 'right "$r"', w);
    }
  }

  void _word(Map it, String w) {
    final answer = _reqText(it, 'answer', w);
    final hint = _reqText(it, 'hint', w);
    _len(hint, WordLimits.hintMax, 'hint', w);
    if (answer != null) {
      final n = textLength(answer);
      if (!_lettersOnly.hasMatch(answer)) {
        _limit(w, 'answer "$answer" must be one word of letters only');
      } else if (n < WordLimits.lettersMin || n > WordLimits.lettersMax) {
        _limit(
          w,
          'answer "$answer" has $n letters; it needs '
          '${WordLimits.lettersMin} to ${WordLimits.lettersMax}',
        );
      }
    }
    if (it.containsKey('letters')) {
      final l = it['letters'];
      final letters = l is String
          ? l.split('')
          : (l is List && l.every((e) => e is String)
                ? l.cast<String>()
                : null);
      if (letters == null || letters.isEmpty) {
        _err('schema', w, '"letters" must be text or a list of letters');
      } else if (answer != null) {
        final pool = [...letters.expand((e) => e.toLowerCase().split(''))];
        if (pool.length > WordLimits.poolMax) {
          _limit(
            w,
            '"letters" has ${pool.length} letters; the limit is ${WordLimits.poolMax}',
          );
        }
        for (final ch in answer.toLowerCase().split('')) {
          if (!pool.remove(ch)) {
            _err(
              'bad_letters',
              w,
              '"letters" is missing "$ch" needed to spell the answer',
            );
            break;
          }
        }
      }
    }
  }

  void _category(Map it, String w) {
    if (it.containsKey('prompt')) _prompt(it, w);
    final cats = _textList(it, 'categories', w, min: 2);
    if (cats != null) {
      if (cats.length > CategoryLimits.categoriesMax) {
        _count(
          cats.length,
          CategoryLimits.categoriesMin,
          CategoryLimits.categoriesMax,
          'categories',
          w,
        );
      }
      for (final c in cats) {
        _len(c, CategoryLimits.categoryNameMax, 'category "$c"', w);
      }
    }
    final items = it['items'];
    if (items is! List || items.isEmpty) {
      _err('schema', w, '"items" needs entries with "text" and "category"');
      return;
    }
    _count(
      items.length,
      CategoryLimits.itemsMin,
      CategoryLimits.itemsMax,
      'items',
      w,
    );
    final used = <String>{};
    for (var i = 0; i < items.length; i++) {
      final x = items[i];
      if (x is! Map) {
        _err('schema', w, 'item ${i + 1} must have "text" and "category"');
        continue;
      }
      _unknownKeys(x, {'text', 'category'}, '$w entry ${i + 1}');
      final t = _reqText(x, 'text', '$w entry ${i + 1}');
      _len(t, CategoryLimits.itemMax, 'item "$t"', w);
      final c = _reqText(x, 'category', '$w entry ${i + 1}');
      if (c != null && cats != null) {
        if (!cats.contains(c)) {
          _err(
            'bad_correct',
            w,
            'entry ${i + 1}: "$c" is not one of the categories',
          );
        } else {
          used.add(c);
        }
      }
    }
    if (cats != null && used.length < cats.length) {
      _err('bad_correct', w, 'every category needs at least one item');
    }
  }

  void _numeric(Map it, String w) {
    _prompt(it, w);
    final raw = it['answer'];
    double? answer;
    if (raw == null) {
      _err('numeric_answer', w, '"answer" is missing');
    } else {
      answer = numericFromJson(raw);
      if (answer == null) {
        _err(
          'numeric_answer',
          w,
          'answer "$raw" is not a number (integers and decimals only; use mcq for fractions)',
        );
      } else {
        final s = '$raw'.replaceAll(RegExp(r'[,\s-]'), '');
        final parts = s.split('.');
        final decimals = parts.length > 1 ? parts[1].length : 0;
        final digits = parts[0].length + decimals;
        if (digits > NumericLimits.digitsMax ||
            decimals > NumericLimits.decimalsMax) {
          _limit(
            w,
            'answer "$raw" has $digits digits and $decimals decimals; the limits are '
            '${NumericLimits.digitsMax} and ${NumericLimits.decimalsMax}',
          );
        }
      }
    }
    if (it.containsKey('tolerance')) {
      final t = it['tolerance'];
      if (t is! num || t < 0 || !t.isFinite) {
        _err('schema', w, '"tolerance" must be a number, 0 or more');
      }
    }
    if (it.containsKey('unit') && !_text(it['unit'])) {
      _err('empty_text', w, '"unit" is empty');
    } else if (it['unit'] is String) {
      _len(it['unit'] as String, NumericLimits.unitMax, 'unit', w);
    }
    if (it.containsKey('expression')) _expression(it, w, answer);
  }

  void _expression(Map it, String w, double? stated) {
    final e = it['expression'];
    if (!_text(e)) {
      _err('empty_text', w, '"expression" is empty');
      return;
    }
    try {
      final value = evaluateExpression(e as String);
      if (stated == null) {
        _err(
          'expression',
          w,
          'expression "$e" has no numeric answer to compare',
        );
      } else if (!numbersMatch(value, stated)) {
        _err(
          'expression',
          w,
          'expression "$e" evaluates to ${_fmt(value)}, the item states ${_fmt(stated)}',
        );
      }
    } on ExpressionException catch (x) {
      _err(
        'expression',
        w,
        'expression "$e" cannot be evaluated: ${x.message}',
      );
    }
  }

  String _fmt(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  void _cloze(Map it, String w) {
    final text = _reqText(it, 'text', w);
    _len(text, ClozeLimits.textMax, 'text', w);
    final gaps = it['gaps'];
    final inText = <String>{};
    if (text != null) {
      for (final m in _gapForm.allMatches(text)) {
        if (!inText.add(m.group(1)!)) {
          _err(
            'cloze_gap',
            w,
            'gap {{${m.group(1)}}} appears twice in the text',
          );
        }
      }
      if (inText.isEmpty) {
        _err('cloze_gap', w, 'the text needs at least one gap like {{1}}');
      }
    }
    if (gaps is! Map || gaps.isEmpty) {
      _err('cloze_gap', w, '"gaps" must map each gap number to accepted words');
      return;
    }
    final declared = gaps.keys.map((k) => '$k').toSet();
    if (text != null) {
      for (final g in inText.difference(declared)) {
        _err('cloze_gap', w, 'gap {{$g}} has no accepted words');
      }
      for (final g in declared.difference(inText)) {
        _err('cloze_gap', w, 'gaps lists "$g" but the text has no {{$g}}');
      }
    }
    _count(gaps.length, ClozeLimits.gapsMin, ClozeLimits.gapsMax, 'gaps', w);
    for (final e in gaps.entries) {
      final v = e.value;
      if (v is! List || v.isEmpty || v.any((x) => !_text(x))) {
        _err(
          'cloze_gap',
          w,
          'gap ${e.key} needs a non-empty list of accepted words',
        );
      } else {
        _count(
          v.length,
          ClozeLimits.formsMin,
          ClozeLimits.formsMax,
          'gap ${e.key} accepted forms',
          w,
        );
        for (final f in v) {
          _len(f as String, ClozeLimits.formMax, 'gap ${e.key} form "$f"', w);
        }
      }
    }
    if (it.containsKey('choices')) _clozeChoices(it['choices'], gaps, w);
  }

  /// `choices` (optional): a drop-down list for every gap, 2 to 4 distinct choices of up to 20 characters, and
  /// the gap's first accepted form is one of them.
  void _clozeChoices(Object? choices, Map gaps, String w) {
    if (choices is! Map) {
      _err('cloze_gap', w, '"choices" must map each gap number to its choices');
      return;
    }
    final gapKeys = gaps.keys.map((k) => '$k').toSet();
    final keys = choices.keys.map((k) => '$k').toSet();
    for (final g in gapKeys.difference(keys)) {
      _err('cloze_gap', w, 'gap $g has no "choices" entry');
    }
    for (final g in keys.difference(gapKeys)) {
      _err('cloze_gap', w, '"choices" lists "$g" but there is no such gap');
    }
    for (final e in choices.entries) {
      final v = e.value;
      if (v is! List || v.any((x) => !_text(x))) {
        _err('cloze_gap', w, 'choices of gap ${e.key} must be a list of words');
        continue;
      }
      _count(
        v.length,
        ClozeLimits.choicesMin,
        ClozeLimits.choicesMax,
        'gap ${e.key} choices',
        w,
      );
      if (v.toSet().length != v.length) {
        _limit(w, 'gap ${e.key} lists a choice twice');
      }
      for (final c in v) {
        _len(c as String, ClozeLimits.choiceMax, 'gap ${e.key} choice "$c"', w);
      }
      final forms = gaps[e.key] ?? gaps[int.tryParse('${e.key}')];
      if (forms is List && forms.isNotEmpty && !v.contains(forms.first)) {
        _err(
          'cloze_gap',
          w,
          'gap ${e.key}: the first accepted form "${forms.first}" is not one of its choices',
        );
      }
    }
  }

  void _spelling(Map it, String w) {
    final seen = <String>{};
    void scan(Object? v) {
      if (v is String) {
        for (final h in findUsSpellings(v)) {
          if (seen.add(h.found.toLowerCase())) {
            _warn(
              'us_spelling',
              w,
              'US spelling "${h.found}"; Australian is "${h.suggest}"',
            );
          }
        }
      } else if (v is List) {
        v.forEach(scan);
      } else if (v is Map) {
        for (final e in v.entries) {
          if (e.key == 'id' || e.key == 'image' || e.key == 'audio') continue;
          scan(e.value);
        }
      }
    }

    scan(it);
  }
}
