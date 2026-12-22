/// Pure-Dart rules of Exam desk (no Flutter, hard rule 3): the answers of each question type, marking, the
/// test (order, states, flags, the non-calculator part, the clock) and its report. Spec: `docs/SPEC.md`.
library;

import 'dart:math';

import 'package:game_core/engine/engine.dart';

const String examDeskId = 'exam_desk';

/// Seconds on the countdown per question.
const int examSecondsPerQuestion = 90;

/// The question text scales the zoom button cycles through.
const List<double> examTextScales = [1.0, 1.25, 1.5];

/// A test with at least this many questions starts with a non-calculator part.
const int examNonCalcMinQuestions = 10;

/// The share of the questions in the non-calculator part (rounded).
const double examNonCalcShare = 0.3;

/// The item types Exam desk plays.
const Set<ItemType> examDeskTypes = {
  ItemType.mcq,
  ItemType.numeric,
  ItemType.cloze,
  ItemType.category,
  ItemType.series,
  ItemType.pairs,
};

/// The navigator state of a question.
enum DeskQuestionState { notRead, notAnswered, answered }

// ---- item helpers -------------------------------------------------------------------------------------------

/// The question text of [item] (the cloze sentence has its gaps as "____").
String deskPrompt(ContentItem item) {
  final j = item.json;
  if (item.type == ItemType.cloze) {
    return '${j['text']}'.replaceAll(RegExp(r'\{\{\d+\}\}'), '____');
  }
  final p = j['prompt'];
  if (p is String && p.isNotEmpty) return p;
  return switch (item.type) {
    ItemType.category => 'Put each one in the right group.',
    ItemType.pairs => 'Match each item on the left with one on the right.',
    ItemType.series => 'Put these in order.',
    _ => '',
  };
}

/// True when [item] is an `mcq` with two correct options: tick boxes, exactly two to tick.
bool deskTwoAnswers(ContentItem item) =>
    item.type == ItemType.mcq && mcqCorrectIndexes(item).length > 1;

/// A piece of a cloze sentence: plain text, or the gap with that number.
class ClozePart {
  const ClozePart.text(this.text) : gap = null;
  const ClozePart.gap(String this.gap) : text = '';
  final String text;
  final String? gap;
}

/// The sentence of a cloze item cut into text and gaps.
List<ClozePart> clozeParts(ContentItem item) {
  final text = '${item.json['text']}';
  final out = <ClozePart>[];
  var at = 0;
  for (final m in RegExp(r'\{\{(\d+)\}\}').allMatches(text)) {
    if (m.start > at) out.add(ClozePart.text(text.substring(at, m.start)));
    out.add(ClozePart.gap(m.group(1)!));
    at = m.end;
  }
  if (at < text.length) out.add(ClozePart.text(text.substring(at)));
  return out;
}

/// The gap numbers of a cloze item in the order of the sentence.
List<String> clozeGapIds(ContentItem item) => [
  for (final p in clozeParts(item))
    if (p.gap != null) p.gap!,
];

/// The accepted forms of each gap.
Map<String, List<String>> clozeAccepted(ContentItem item) => {
  for (final e in (item.json['gaps'] as Map).entries)
    '${e.key}': [for (final f in e.value as List) '$f'],
};

/// The drop-down choices of each gap, or null when the gaps are typed.
Map<String, List<String>>? clozeChoices(ContentItem item) {
  final c = item.json['choices'];
  if (c is! Map) return null;
  return {
    for (final e in c.entries)
      '${e.key}': [for (final f in e.value as List) '$f'],
  };
}

/// True when [given] is one of [accepted] (case and outer spaces ignored).
bool clozeFormMatches(String given, List<String> accepted) {
  final g = given.trim().toLowerCase();
  if (g.isEmpty) return false;
  return accepted.any((a) => a.trim().toLowerCase() == g);
}

List<String> categoryNames(ContentItem item) => [
  for (final c in item.json['categories'] as List) '$c',
];

/// The rows of a category item: (text, right category).
List<(String, String)> categoryRows(ContentItem item) => [
  for (final r in item.json['items'] as List)
    ('${(r as Map)['text']}', '${r['category']}'),
];

/// The steps of a series item in the right order.
List<String> seriesSteps(ContentItem item) => [
  for (final s in item.json['steps'] as List) '$s',
];

/// The pairs of a pairs item: (left, right) in the authored order.
List<(String, String)> pairsOf(ContentItem item) => [
  for (final p in item.json['pairs'] as List)
    ('${(p as Map)['left']}', '${p['right']}'),
];

String? numericUnit(ContentItem item) {
  final u = item.json['unit'];
  return u is String && u.isNotEmpty ? u : null;
}

String _num(Object? v) {
  if (v is num) {
    final d = v.toDouble();
    return d == d.roundToDouble() ? '${d.round()}' : '$v';
  }
  return '$v';
}

// ---- the answer to one question -----------------------------------------------------------------------------

/// What the student has entered for one question. Only the fields of the item's type are used.
class DeskAnswer {
  DeskAnswer(this.item, {Random? random})
    : slots = List<int?>.filled(
        item.type == ItemType.series ? seriesSteps(item).length : 0,
        null,
      ) {
    final r = random ?? Random(0);
    if (item.type == ItemType.series) {
      final n = seriesSteps(item).length;
      trayOrder = _shuffled(n, r);
    } else if (item.type == ItemType.pairs) {
      rightOrder = _shuffled(pairsOf(item).length, r);
    }
  }

  final ContentItem item;

  /// mcq: the ticked option indexes.
  final Set<int> picked = {};

  /// numeric: the typed text.
  String text = '';

  /// cloze: the text (typed or chosen) of each gap.
  final Map<String, String> gaps = {};

  /// category: the category picked for each row.
  final Map<int, String> rows = {};

  /// series: the step (its index in the right order) in each slot, null while empty.
  final List<int?> slots;

  /// series: the steps in the order the tray shows them.
  List<int> trayOrder = const [];

  /// pairs: the right side (its authored index) joined to each left index.
  final Map<int, int> links = {};

  /// pairs: the right column in the order it is shown.
  List<int> rightOrder = const [];

  static List<int> _shuffled(int n, Random r) {
    final l = List<int>.generate(n, (i) => i);
    // A shuffle that leaves everything in place gives the answer away: try again (a few times).
    for (var t = 0; t < 6; t++) {
      l.shuffle(r);
      var same = true;
      for (var i = 0; i < n; i++) {
        if (l[i] != i) same = false;
      }
      if (!same || n < 2) break;
    }
    return l;
  }

  // ---- editing ----

  /// mcq: picks option [i]. One answer: it replaces the pick. Two answers: it toggles, and a third tick is
  /// refused (returns false).
  bool pick(int i) {
    if (deskTwoAnswers(item)) {
      if (picked.contains(i)) {
        picked.remove(i);
        return true;
      }
      if (picked.length >= 2) return false;
      picked.add(i);
      return true;
    }
    picked
      ..clear()
      ..add(i);
    return true;
  }

  /// series: the steps still in the tray, in tray order.
  List<int> get inTray => [
    for (final s in trayOrder)
      if (!slots.contains(s)) s,
  ];

  /// series: puts [step] in [slot]. A step already in another slot moves; the step that was in [slot] goes to
  /// the moved step's old slot (a swap), or back to the tray.
  void place(int step, int slot) {
    if (slot < 0 || slot >= slots.length) return;
    final from = slots.indexOf(step);
    final old = slots[slot];
    if (from >= 0) slots[from] = old;
    slots[slot] = step;
  }

  /// series: empties [slot] (its step goes back to the tray).
  void clearSlot(int slot) {
    if (slot >= 0 && slot < slots.length) slots[slot] = null;
  }

  /// pairs: joins left [left] to right [right]; a right that was joined to another left moves here.
  void link(int left, int right) {
    links.removeWhere((l, r) => r == right);
    links[left] = right;
  }

  void unlink(int left) => links.remove(left);

  // ---- state ----

  /// True when the answer is complete: every part has something.
  bool get answered {
    switch (item.type) {
      case ItemType.mcq:
        return picked.length == (deskTwoAnswers(item) ? 2 : 1);
      case ItemType.numeric:
        return text.trim().isNotEmpty;
      case ItemType.cloze:
        return clozeGapIds(item)
            .every((g) => (gaps[g] ?? '').trim().isNotEmpty);
      case ItemType.category:
        return rows.length == categoryRows(item).length;
      case ItemType.series:
        return slots.every((s) => s != null);
      case ItemType.pairs:
        return links.length == pairsOf(item).length;
      case ItemType.word:
        return false;
    }
  }

  /// True when anything at all has been entered.
  bool get started {
    switch (item.type) {
      case ItemType.mcq:
        return picked.isNotEmpty;
      case ItemType.numeric:
        return text.trim().isNotEmpty;
      case ItemType.cloze:
        return gaps.values.any((v) => v.trim().isNotEmpty);
      case ItemType.category:
        return rows.isNotEmpty;
      case ItemType.series:
        return slots.any((s) => s != null);
      case ItemType.pairs:
        return links.isNotEmpty;
      case ItemType.word:
        return false;
    }
  }

  /// Marks the answer. An incomplete answer is not correct.
  bool get correct {
    if (!answered) return false;
    switch (item.type) {
      case ItemType.mcq:
        return mcqIsCorrect(item, picked);
      case ItemType.numeric:
        final tol = numericFromJson(item.json['tolerance']) ?? 0;
        return isNumericAnswerCorrect(
          text,
          item.json['answer'] as Object,
          tolerance: tol,
        );
      case ItemType.cloze:
        final acc = clozeAccepted(item);
        return clozeGapIds(item)
            .every((g) => clozeFormMatches(gaps[g] ?? '', acc[g] ?? const []));
      case ItemType.category:
        final r = categoryRows(item);
        for (var i = 0; i < r.length; i++) {
          if (rows[i] != r[i].$2) return false;
        }
        return true;
      case ItemType.series:
        for (var i = 0; i < slots.length; i++) {
          if (slots[i] != i) return false;
        }
        return true;
      case ItemType.pairs:
        final n = pairsOf(item).length;
        for (var i = 0; i < n; i++) {
          if (links[i] != i) return false;
        }
        return true;
      case ItemType.word:
        return false;
    }
  }

  /// The student's answer as text for the report, or null when nothing was entered.
  String? get chosenText {
    if (!started) return null;
    switch (item.type) {
      case ItemType.mcq:
        final o = mcqOptions(item);
        return [for (final i in picked.toList()..sort()) o[i]].join(' and ');
      case ItemType.numeric:
        final u = numericUnit(item);
        return u == null ? text.trim() : '${text.trim()} $u';
      case ItemType.cloze:
        return _filled((g) => (gaps[g] ?? '').trim());
      case ItemType.category:
        final r = categoryRows(item);
        return [
          for (var i = 0; i < r.length; i++) '${r[i].$1}: ${rows[i] ?? '—'}',
        ].join('; ');
      case ItemType.series:
        final s = seriesSteps(item);
        return [for (final x in slots) x == null ? '—' : s[x]].join(' → ');
      case ItemType.pairs:
        final p = pairsOf(item);
        return [
          for (var i = 0; i < p.length; i++)
            '${p[i].$1} = ${links[i] == null ? '—' : p[links[i]!].$2}',
        ].join('; ');
      case ItemType.word:
        return null;
    }
  }

  /// The right answer as text.
  String get expectedText => deskExpected(item);

  String _filled(String Function(String gap) value) {
    final b = StringBuffer();
    for (final p in clozeParts(item)) {
      if (p.gap == null) {
        b.write(p.text);
      } else {
        final v = value(p.gap!);
        b.write(v.isEmpty ? '____' : v);
      }
    }
    return b.toString();
  }
}

/// The right answer of [item] as text.
String deskExpected(ContentItem item) {
  switch (item.type) {
    case ItemType.mcq:
      final o = mcqOptions(item);
      return [for (final i in mcqCorrectIndexes(item).toList()..sort()) o[i]]
          .join(' and ');
    case ItemType.numeric:
      final u = numericUnit(item);
      final a = _num(item.json['answer']);
      return u == null ? a : '$a $u';
    case ItemType.cloze:
      final acc = clozeAccepted(item);
      final b = StringBuffer();
      for (final p in clozeParts(item)) {
        b.write(p.gap == null ? p.text : (acc[p.gap!]?.first ?? ''));
      }
      return b.toString();
    case ItemType.category:
      return [for (final r in categoryRows(item)) '${r.$1}: ${r.$2}']
          .join('; ');
    case ItemType.series:
      return seriesSteps(item).join(' → ');
    case ItemType.pairs:
      return [for (final p in pairsOf(item)) '${p.$1} = ${p.$2}'].join('; ');
    case ItemType.word:
      return '${item.json['answer']}';
  }
}

// ---- the test -----------------------------------------------------------------------------------------------

/// The marked result of one question.
class DeskResult {
  const DeskResult({
    required this.index,
    required this.item,
    required this.correct,
    required this.answered,
    required this.chosen,
    required this.expected,
    required this.timeMs,
  });
  final int index;
  final ContentItem item;
  final bool correct;
  final bool answered;
  final String? chosen;
  final String expected;
  final int timeMs;
}

/// One practice test: the questions in order, the answers, the flags, the non-calculator part and the clock.
class ExamDeskTest {
  ExamDeskTest(
    List<ContentItem> items, {
    int seed = 0,
    this.secondsPerQuestion = examSecondsPerQuestion,
  }) : items = List.unmodifiable(items) {
    final r = Random(seed);
    answers = [for (final i in this.items) DeskAnswer(i, random: r)];
    _timeMs = List<int>.filled(this.items.length, 0);
    secondsLeft = this.items.length * secondsPerQuestion;
  }

  final List<ContentItem> items;
  final int secondsPerQuestion;
  late final List<DeskAnswer> answers;
  late final List<int> _timeMs;
  final Set<int> flagged = {};
  final Set<int> _opened = {};

  int _current = 0;
  bool _nonCalcLocked = false;
  bool _finished = false;

  /// Seconds left on the countdown.
  late int secondsLeft;

  int get total => items.length;
  int get current => _current;
  bool get finished => _finished;
  bool get timeUp => secondsLeft <= 0;

  /// How many questions open the test without a calculator (0: no such part).
  int get nonCalcCount => total >= examNonCalcMinQuestions
      ? (total * examNonCalcShare).round().clamp(1, total - 1)
      : 0;

  /// True once the student has left the non-calculator part (its questions are locked).
  bool get nonCalcLocked => _nonCalcLocked;

  bool isLocked(int i) => _nonCalcLocked && i < nonCalcCount;

  /// The calculator may be used on question [i].
  bool calculatorAllowed(int i) => i >= nonCalcCount;

  /// True when moving from the current question to [target] (a question index, or [total] for the end page)
  /// leaves the non-calculator part: the student must confirm, and its questions lock.
  bool leavesNonCalc(int target) =>
      !_nonCalcLocked &&
      nonCalcCount > 0 &&
      _current < nonCalcCount &&
      target >= nonCalcCount;

  /// Opens question [i] (marks it read). Returns false when it is locked, out of range or the test is over.
  /// Moving past the non-calculator part locks it: ask first with [leavesNonCalc].
  bool goTo(int i) {
    if (_finished || timeUp || i < 0 || i >= total || isLocked(i)) {
      return false;
    }
    if (leavesNonCalc(i)) _nonCalcLocked = true;
    _current = i;
    _opened.add(i);
    return true;
  }

  /// Moves on to the end page from the last question (locks the non-calculator part when it is left).
  void toEnd() {
    if (leavesNonCalc(total)) _nonCalcLocked = true;
  }

  /// The first question that is not locked (where Back from the end page and the tiles start).
  int get firstOpen => _nonCalcLocked ? nonCalcCount : 0;

  bool get canGoBack => _current > firstOpen;
  bool get atLast => _current == total - 1;

  DeskQuestionState stateOf(int i) {
    if (answers[i].answered) return DeskQuestionState.answered;
    return _opened.contains(i)
        ? DeskQuestionState.notAnswered
        : DeskQuestionState.notRead;
  }

  int count(DeskQuestionState s) => [
    for (var i = 0; i < total; i++)
      if (stateOf(i) == s) i,
  ].length;

  void toggleFlag(int i) {
    if (!flagged.remove(i)) flagged.add(i);
  }

  /// Answers can change while the test runs and the question is not locked.
  bool canEdit(int i) => !_finished && !timeUp && !isLocked(i);

  /// [seconds] passed; [onQuestion] is the question on screen (null: the end page). Returns true when the time
  /// has just run out.
  bool tick(int seconds, {int? onQuestion}) {
    if (_finished || timeUp) return false;
    if (onQuestion != null && onQuestion >= 0 && onQuestion < total) {
      _timeMs[onQuestion] += seconds * 1000;
    }
    secondsLeft = max(0, secondsLeft - seconds);
    return timeUp;
  }

  int timeMsOf(int i) => _timeMs[i];

  /// Ends the test and marks every question, in order.
  List<DeskResult> finish() {
    _finished = true;
    return results;
  }

  List<DeskResult> get results => [
    for (var i = 0; i < total; i++)
      DeskResult(
        index: i,
        item: items[i],
        correct: answers[i].correct,
        answered: answers[i].started,
        chosen: answers[i].chosenText,
        expected: answers[i].expectedText,
        timeMs: _timeMs[i],
      ),
  ];

  int get score => [
    for (final a in answers)
      if (a.correct) a,
  ].length;
}

/// "MM:SS", or "H:MM:SS" from an hour.
String formatClock(int seconds) {
  final s = max(0, seconds);
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(x)}' : '${two(m)}:${two(x)}';
}
