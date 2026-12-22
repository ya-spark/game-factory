import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';
import 'package:game_exam_desk/exam_desk.dart';

import 'items.dart';

void main() {
  group('marking by type', () {
    test('mcq, one correct', () {
      final a = DeskAnswer(ContentItem(mcqItem(1)));
      expect(a.answered, isFalse);
      a.pick(0);
      expect(a.answered, isTrue);
      expect(a.correct, isFalse);
      a.pick(2);
      expect(a.picked, {2});
      expect(a.correct, isTrue);
      expect(a.chosenText, '12');
      expect(a.expectedText, '12');
    });

    test('mcq, two correct: exactly two ticks, both must match', () {
      final a = DeskAnswer(ContentItem(twoItem(1)));
      expect(deskTwoAnswers(a.item), isTrue);
      a.pick(0);
      expect(a.answered, isFalse);
      a.pick(1);
      expect(a.answered, isTrue);
      expect(a.correct, isFalse);
      expect(a.pick(3), isFalse, reason: 'a third tick is refused');
      a.pick(1); // untick
      a.pick(3);
      expect(a.picked, {0, 3});
      expect(a.correct, isTrue);
      expect(a.chosenText, '4 and 9');
      expect(a.expectedText, '4 and 9');
    });

    test('numeric with tolerance and unit', () {
      final a = DeskAnswer(ContentItem(numericItem(1)));
      a.text = ' 2.50 ';
      expect(a.correct, isTrue);
      a.text = '2.6';
      expect(a.correct, isFalse);
      expect(a.chosenText, '2.6 m');
      expect(a.expectedText, '2.5 m');
      a.text = 'abc';
      expect(a.correct, isFalse);
    });

    test('cloze: every gap, case and spaces ignored', () {
      final a = DeskAnswer(ContentItem(clozeItem(1)));
      a.gaps['1'] = ' Seven ';
      expect(a.answered, isFalse);
      a.gaps['2'] = '14';
      expect(a.correct, isTrue);
      a.gaps['2'] = '15';
      expect(a.correct, isFalse);
      expect(a.expectedText, 'Half of 14 is 7 and double 7 is 14.');
      expect(a.chosenText, 'Half of 14 is Seven and double 7 is 15.');
    });

    test('cloze with choices', () {
      final item = ContentItem(clozeChoicesItem(1));
      expect(clozeChoices(item)!['1'], ['greater', 'less', 'equal']);
      final a = DeskAnswer(item)..gaps['1'] = 'greater';
      expect(a.correct, isTrue);
    });

    test('category: every row', () {
      final a = DeskAnswer(ContentItem(categoryItem(1)));
      a.rows[0] = 'Even';
      a.rows[1] = 'Odd';
      expect(a.answered, isFalse);
      a.rows[2] = 'Even';
      expect(a.correct, isTrue);
      a.rows[2] = 'Odd';
      expect(a.correct, isFalse);
    });

    test('series: place, move and swap; the order must match', () {
      final a = DeskAnswer(ContentItem(seriesItem(1)));
      expect(a.trayOrder.toSet(), {0, 1, 2, 3});
      a.place(1, 0);
      a.place(0, 1);
      a.place(2, 2);
      a.place(3, 3);
      expect(a.answered, isTrue);
      expect(a.correct, isFalse);
      a.place(0, 0); // swap: 1 goes to slot 1
      expect(a.slots, [0, 1, 2, 3]);
      expect(a.correct, isTrue);
      a.clearSlot(3);
      expect(a.inTray, [3]);
      expect(a.answered, isFalse);
    });

    test('pairs: join, move a right, all must match', () {
      final a = DeskAnswer(ContentItem(pairsItem(1)));
      expect(a.rightOrder.toSet(), {0, 1, 2});
      a.link(0, 1);
      a.link(1, 1); // the right moves to left 1
      expect(a.links, {1: 1});
      a.link(0, 0);
      a.link(2, 2);
      expect(a.correct, isTrue);
      a.unlink(2);
      expect(a.answered, isFalse);
      expect(a.correct, isFalse);
    });

    test('nothing entered reports null', () {
      for (final j in sampleItems()) {
        final a = DeskAnswer(ContentItem(j));
        expect(a.chosenText, isNull, reason: j['id'] as String);
        expect(a.correct, isFalse);
      }
    });
  });

  group('the test', () {
    ExamDeskTest test20() =>
        ExamDeskTest([for (var i = 1; i <= 20; i++) ContentItem(mcqItem(i))]);

    test('20 questions: 6 non-calculator questions that lock once left', () {
      final t = test20();
      expect(t.nonCalcCount, 6);
      expect(t.secondsLeft, 20 * 90);
      expect(t.goTo(0), isTrue);
      expect(t.calculatorAllowed(0), isFalse);
      expect(t.calculatorAllowed(6), isTrue);
      expect(t.leavesNonCalc(5), isFalse);
      expect(t.leavesNonCalc(6), isTrue);
      t.goTo(5);
      expect(t.leavesNonCalc(6), isTrue);
      t.goTo(6);
      expect(t.nonCalcLocked, isTrue);
      expect(t.isLocked(5), isTrue);
      expect(t.goTo(5), isFalse);
      expect(t.canGoBack, isFalse);
      expect(t.firstOpen, 6);
      expect(t.leavesNonCalc(t.total), isFalse);
    });

    test('fewer than 10 questions: no non-calculator part', () {
      final t = ExamDeskTest([
        for (var i = 1; i <= 9; i++) ContentItem(mcqItem(i)),
      ]);
      expect(t.nonCalcCount, 0);
      expect(t.calculatorAllowed(0), isTrue);
      expect(t.leavesNonCalc(5), isFalse);
      expect(
        ExamDeskTest([for (var i = 1; i <= 10; i++) ContentItem(mcqItem(i))])
            .nonCalcCount,
        3,
      );
    });

    test('states: not read, not answered, answered; flags; counts', () {
      final t = test20();
      expect(t.stateOf(0), DeskQuestionState.notRead);
      t.goTo(0);
      expect(t.stateOf(0), DeskQuestionState.notAnswered);
      t.answers[0].pick(2);
      expect(t.stateOf(0), DeskQuestionState.answered);
      t.toggleFlag(3);
      expect(t.flagged, {3});
      t.toggleFlag(3);
      expect(t.flagged, isEmpty);
      expect(t.count(DeskQuestionState.notRead), 19);
      expect(t.count(DeskQuestionState.answered), 1);
    });

    test(
      'the clock counts down, adds time to the question and ends at zero',
      () {
        final t = ExamDeskTest([
          ContentItem(mcqItem(1)),
        ], secondsPerQuestion: 3);
        t.goTo(0);
        expect(t.tick(1, onQuestion: 0), isFalse);
        expect(t.tick(1, onQuestion: 0), isFalse);
        expect(t.tick(1, onQuestion: 0), isTrue);
        expect(t.timeUp, isTrue);
        expect(t.canEdit(0), isFalse);
        expect(t.goTo(0), isFalse);
        expect(t.timeMsOf(0), 3000);
        expect(t.tick(1), isFalse);
      },
    );

    test('finish marks every question in order', () {
      final t = test20();
      t.goTo(0);
      t.answers[0].pick(2);
      t.answers[1].pick(0);
      final r = t.finish();
      expect(r.length, 20);
      expect(r[0].correct, isTrue);
      expect(r[1].correct, isFalse);
      expect(r[1].answered, isTrue);
      expect(r[2].answered, isFalse);
      expect(r[2].chosen, isNull);
      expect(r[2].expected, '12');
      expect(t.score, 1);
      expect(t.finished, isTrue);
      expect(t.canEdit(10), isFalse);
    });
  });

  test('formatClock', () {
    expect(formatClock(0), '00:00');
    expect(formatClock(95), '01:35');
    expect(formatClock(30 * 60), '30:00');
    expect(formatClock(3600 + 61), '1:01:01');
  });

  test('every sample item is valid content and plays in Exam desk', () {
    final topics = Topics.parse('maths:\n  7:\n    t: Test topic\n');
    final pack = {
      'id': 'exam',
      'version': 1,
      'lang': 'en-AU',
      'licence': 'original',
      'subject': 'maths',
      'year': 7,
      'topic': 't',
      'title': 'Exam',
      'items': sampleItems(),
    };
    expect(validatePack(pack, topics: topics).errors, isEmpty);
    for (final j in sampleItems()) {
      final p = PoolItem(
        item: ContentItem(j),
        packId: 'exam',
        subject: 'maths',
        year: 7,
        topic: 't',
      );
      expect(examDeskGame.canPlay(p), isTrue, reason: j['id'] as String);
    }
    expect(examDeskGame.examItems, isTrue);
    expect(examDeskGame.minPool, 20);
    expect(examDeskGame.access, GameAccess.freeWithAds);
  });
}
