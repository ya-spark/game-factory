/// Question format limits (envelope) and the derived size class. Pure Dart.
///
/// The envelope is the shape every item of a format may be relied on to have, so games can
/// play any item without checking. The validator enforces it as errors. The numbers are in
/// `docs/FORMAT-CONSTRAINTS.md` in the studio repo; this file is the one place they live.
library;

import 'models.dart';

/// Limits that apply to every format.
abstract final class CommonLimits {
  static const int promptMax = 300;
  static const int explanationMax = 250;
  static const int imageAltMax = 120;
}

/// Limits of `mcq`: true or false is the 2-option case, and one option is correct. Exactly two correct options
/// are allowed only when the item has exactly [twoCorrectOptions] options (an exam-only item, see `isExamOnly`).
abstract final class McqLimits {
  static const int optionsMin = 2;
  static const int optionsMax = 4;
  static const int optionMax = 150;
  static const int twoCorrectOptions = 4;
}

abstract final class SeriesLimits {
  static const int stepsMin = 3;
  static const int stepsMax = 8;
  static const int stepMax = 80;
}

abstract final class PairsLimits {
  static const int pairsMin = 3;
  static const int pairsMax = 6;
  static const int sideMax = 60;
}

abstract final class CategoryLimits {
  static const int categoriesMin = 2;
  static const int categoriesMax = 4;
  static const int categoryNameMax = 30;
  static const int itemsMin = 3;
  static const int itemsMax = 12;
  static const int itemMax = 80;
}

abstract final class WordLimits {
  static const int lettersMin = 3;
  static const int lettersMax = 14;
  static const int hintMax = 100;
  static const int poolMax = 20;
}

abstract final class NumericLimits {
  static const int digitsMax = 8;
  static const int decimalsMax = 3;
  static const int unitMax = 20;
}

abstract final class ClozeLimits {
  static const int gapsMin = 1;
  static const int gapsMax = 3;
  static const int formsMin = 1;
  static const int formsMax = 6;
  static const int formMax = 20;
  static const int textMax = 200;

  /// Optional `choices` (a drop-down per gap): 2 to 4 distinct choices of 1 to 20 characters.
  static const int choicesMin = 2;
  static const int choicesMax = 4;
  static const int choiceMax = 20;
}

/// The `data_table` figure kind (a diagram): 2 to 6 columns, 1 to 10 rows, short cells.
abstract final class DataTableLimits {
  static const int columnsMin = 2;
  static const int columnsMax = 6;
  static const int rowsMin = 1;
  static const int rowsMax = 10;
  static const int cellMax = 24;
  static const int captionMax = 60;
}

/// Thresholds of the `short` size class, the same in every app.
abstract final class ShortLimits {
  static const int prompt = 150;
  static const int mcqOption = 30;
  static const int tile = 24;
}

/// How much text an item carries. Derived from the item, never authored and never stored in
/// packs. Action games take `short` only; card-style games take both.
enum SizeClass { short, long }

/// Characters in [s] (code points, so a symbol counts once).
int textLength(String s) => s.runes.length;

extension ItemSize on ContentItem {
  /// `short` when the prompt is at most [ShortLimits.prompt] characters, every `mcq` option at
  /// most [ShortLimits.mcqOption] and every tile (series step, pair side, category item) at
  /// most [ShortLimits.tile]; otherwise `long`.
  SizeClass get sizeClass => sizeClassOfJson(json);
}

/// [sizeClassOfJson] works on the item's JSON, so the validator and tools can use it too.
SizeClass sizeClassOfJson(Map<String, dynamic> j) {
  bool over(Object? v, int max) => v is String && textLength(v) > max;
  bool anyOver(Object? list, int max) =>
      list is List && list.any((e) => over(e, max));

  if (over(j['prompt'], ShortLimits.prompt) ||
      over(j['text'], ShortLimits.prompt) ||
      over(j['hint'], ShortLimits.prompt)) {
    return SizeClass.long;
  }
  switch (ItemType.parse(j['type'])) {
    case ItemType.mcq:
      if (anyOver(j['options'], ShortLimits.mcqOption)) return SizeClass.long;
    case ItemType.series:
      if (anyOver(j['steps'], ShortLimits.tile)) return SizeClass.long;
    case ItemType.pairs:
      final pairs = j['pairs'];
      if (pairs is List &&
          pairs.any(
            (p) =>
                p is Map &&
                (over(p['left'], ShortLimits.tile) ||
                    over(p['right'], ShortLimits.tile)),
          )) {
        return SizeClass.long;
      }
    case ItemType.category:
      final items = j['items'];
      if (items is List &&
          items.any((p) => p is Map && over(p['text'], ShortLimits.tile))) {
        return SizeClass.long;
      }
    case ItemType.word:
    case ItemType.numeric:
    case ItemType.cloze:
    case null:
      break;
  }
  return SizeClass.short;
}

/// Lesson limits (spec docs/specs/learn-lessons.md section 3). Checked by `lesson_validator.dart`.
abstract final class LessonLimits {
  static const int titleMin = 3, titleMax = 60;
  static const int summaryMin = 10, summaryMax = 120;
  static const int readMinutesMin = 1, readMinutesMax = 10;
  static const int sectionsMin = 3, sectionsMax = 12;
  static const int headingMin = 3, headingMax = 50;
  static const int paragraphMin = 20, paragraphMax = 320;
  static const int paragraphsMax = 4;
  static const int stepMin = 5, stepMax = 200;
  static const int stepsMin = 2, stepsMaxPerExample = 6;
  static const int problemMin = 5, problemMax = 160;
  static const int answerMin = 1, answerMax = 40;
  static const int tipMin = 10, tipMax = 200;
  static const int keyTermsMax = 4;
  static const int termMin = 2, termMax = 30;
  static const int meaningMin = 5, meaningMax = 100;
  static const int altMin = 10, altMax = 140;
  static const int tryMin = 3, tryMax = 8;
  static const int totalCharsMax = 3500;
  static const int totalCharsWarn = 3000;
  static const int questionsMin = 8;
  static const int labelMax = 30;

  /// App names the web must not show (whole words, any case).
  static const List<String> bannedWords = [
    'craft',
    'scout',
    'ranger',
    'champion',
    'mind',
    'ember',
    'presto',
  ];

  /// Living-being words refused in `alt` and diagram labels (the art has no people or animals).
  static const List<String> livingWords = [
    'person',
    'people',
    'boy',
    'girl',
    'man',
    'woman',
    'men',
    'women',
    'kid',
    'kids',
    'child',
    'children',
    'baby',
    'dog',
    'cat',
    'bird',
    'fish',
    'horse',
    'cow',
    'pig',
    'sheep',
    'rabbit',
    'animal',
    'human',
    'student',
    'teacher',
    'player',
    'face',
  ];
}
