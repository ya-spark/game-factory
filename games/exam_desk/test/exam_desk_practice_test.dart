import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_exam_desk/exam_desk.dart';
import 'package:game_exam_desk/testing.dart';

import 'items.dart';

class _Flow extends RoundFlow {
  final List<String> rounds = [];
  @override
  String? get nextGameTitle => null;
  @override
  bool get canPlayAgain => false;
  @override
  void playNext() {}
  @override
  void playAgain() {}
  @override
  String? recordRound({
    required String gameId,
    required int stars,
    int? score,
  }) {
    rounds.add('$gameId:$stars');
    return null;
  }

  @override
  bool startAtOnce = false;
}

const _phone = Size(390, 844);
const _sideways = Size(844, 390);
const _laptop = Size(1280, 720);

Future<void> _tap(WidgetTester t, Key k) async {
  await t.ensureVisible(find.byKey(k).first);
  await t.pump();
  await t.tap(find.byKey(k).first);
  await t.pumpAndSettle();
}

String _progress(WidgetTester t) =>
    t.widget<Text>(find.byKey(ExamDeskIds.progress)).data!;

bool _canSubmit(WidgetTester t) =>
    t.widget<FilledButton>(find.byKey(ExamDeskIds.submit)).onPressed != null;

/// An endless run of multiple choice questions whose right option is the third.
QuizSession _endless({int first = 5}) {
  final s = examDeskSession([for (var i = 1; i <= first; i++) mcqItem(i)]);
  var n = first;
  s.refill = (count, avoid) => [
    for (var k = 0; k < count; k++)
      PoolItem(
        item: ContentItem(mcqItem(++n)),
        packId: 'exam',
        subject: 'maths',
        year: 7,
        topic: 't',
      ),
  ];
  return s;
}

void main() {
  testWidgets(
    'practice: Submit marks and reports at once, Next only, no timer, grid or flag',
    (t) async {
      final s = examDeskSession([mcqItem(1), mcqItem(2)]);
      final log = <AnswerResult>[];
      var exited = false;
      await pumpExamDesk(
        t,
        s,
        onAnswered: (r, _) => log.add(r),
        onExit: () => exited = true,
      );
      await _tap(t, ExamDeskIds.start);
      expect(_progress(t), '1 of 2');
      for (final k in [
        ExamDeskIds.timer,
        ExamDeskIds.navigator,
        ExamDeskIds.flag,
        ExamDeskIds.back,
        ExamDeskIds.calculator,
        ExamDeskIds.next,
      ]) {
        expect(find.byKey(k), findsNothing, reason: '$k');
      }
      expect(_canSubmit(t), isFalse);
      await _tap(t, ExamDeskIds.option(0));
      await _tap(t, ExamDeskIds.submit);
      expect(log.single.correct, isFalse);
      expect(log.single.chosen, '10');
      expect(log.single.expected, '12');
      expect(log.single.coins, 0);
      expect(log.single.item!.id, 'exam.1');
      expect(log.single.timeMs, isNotNull);
      expect(find.text('That is not right.'), findsOneWidget);
      expect(find.textContaining('Right answer: 12'), findsOneWidget);
      expect(find.text('Worked answer 1.'), findsOneWidget);
      expect(find.bySemanticsLabel('12, right answer'), findsOneWidget);
      expect(
        find.bySemanticsLabel('10, your answer, not right'),
        findsOneWidget,
      );
      // The answer is fixed now.
      await _tap(t, ExamDeskIds.option(2));
      expect(log.length, 1);
      await _tap(t, ExamDeskIds.next);
      expect(_progress(t), '2 of 2');
      await _tap(t, ExamDeskIds.option(2));
      await _tap(t, ExamDeskIds.submit);
      expect(find.text('That is right.'), findsOneWidget);
      expect(find.text('See results'), findsOneWidget);
      await _tap(t, ExamDeskIds.next);
      expect(find.text('You got 1 of 2 right (50%)'), findsOneWidget);
      expect(find.text('Practice finished'), findsOneWidget);
      await _tap(t, ExamDeskIds.done);
      expect(exited, isTrue);
    },
  );

  testWidgets('every answer style can be submitted and is marked', (t) async {
    final s = examDeskSession(sampleItems());
    final log = <AnswerResult>[];
    await pumpExamDesk(t, s, onAnswered: (r, _) => log.add(r), size: _laptop);
    await _tap(t, ExamDeskIds.start);
    const yes = 'That is right.', no = 'That is not right.';
    Future<void> submitNext(String right) async {
      await _tap(t, ExamDeskIds.submit);
      expect(find.byKey(ExamDeskIds.feedback), findsOneWidget);
      expect(find.text(right), findsOneWidget);
      expect(
        find.byIcon(right == yes ? Icons.check_circle : Icons.cancel),
        findsWidgets,
      );
      expect(t.takeException(), isNull);
      await _tap(t, ExamDeskIds.next);
    }

    await _tap(t, ExamDeskIds.option(2));
    await submitNext(yes);
    await _tap(t, ExamDeskIds.option(0));
    expect(_canSubmit(t), isFalse, reason: 'two answers are needed');
    await _tap(t, ExamDeskIds.option(1));
    await submitNext(no);
    await t.enterText(find.byKey(ExamDeskIds.numericField), '2.5');
    await t.pump();
    await submitNext(yes);
    await t.enterText(find.byKey(ExamDeskIds.clozeGap('1')), 'seven');
    await t.enterText(find.byKey(ExamDeskIds.clozeGap('2')), '15');
    await t.pump();
    await submitNext(no);
    await _tap(t, ExamDeskIds.clozeGap('1'));
    await t.tap(find.byKey(ExamDeskIds.clozeChoice('1', 0)).last);
    await t.pumpAndSettle();
    await _tap(t, ExamDeskIds.submit);
    await _tap(t, ExamDeskIds.next);
    await _tap(t, ExamDeskIds.categoryCell(0, 0));
    await _tap(t, ExamDeskIds.categoryCell(1, 1));
    await _tap(t, ExamDeskIds.categoryCell(2, 1));
    await submitNext(no);
    for (var step = 0; step < 4; step++) {
      await _tap(t, ExamDeskIds.seriesCard(step));
      await _tap(t, ExamDeskIds.seriesSlot(step));
    }
    await submitNext(yes);
    for (var i = 0; i < 3; i++) {
      await _tap(t, ExamDeskIds.pairLeft(i));
      await _tap(t, ExamDeskIds.pairRight((i + 1) % 3));
    }
    await submitNext(no);
    expect(log.length, 8);
    expect(find.byKey(ExamDeskIds.results), findsOneWidget);
  });

  testWidgets('an endless run ends when 8 of the last 10 are right', (t) async {
    final s = _endless();
    final log = <AnswerResult>[];
    await pumpExamDesk(t, s, onAnswered: (r, _) => log.add(r));
    await _tap(t, ExamDeskIds.start);
    expect(find.byKey(ExamDeskIds.lastTen), findsOneWidget);
    expect(_progress(t), '0 of last 10');
    // Two wrong, then right until the pass: the 10th answer makes 8 of 10.
    for (var i = 0; i < 10; i++) {
      await _tap(t, ExamDeskIds.option(i < 2 ? 0 : 2));
      await _tap(t, ExamDeskIds.submit);
      if (i < 9) {
        expect(find.text('Next'), findsOneWidget);
        await _tap(t, ExamDeskIds.next);
      }
    }
    expect(_progress(t), '8 of last 10');
    expect(find.text('See results'), findsOneWidget);
    await _tap(t, ExamDeskIds.next);
    expect(log.length, 10);
    expect(find.text('You completed it!'), findsOneWidget);
    expect(find.text('You got 8 of 10 right (80%)'), findsOneWidget);
  });

  testWidgets('a run the container moves starts the window afresh', (t) async {
    final s = _endless();
    var n = 0;
    await pumpExamDesk(
      t,
      s,
      onAnswered: (_, session) {
        if (++n == 3) session.replaceQueue();
      },
    );
    await _tap(t, ExamDeskIds.start);
    for (var i = 0; i < 3; i++) {
      await _tap(t, ExamDeskIds.option(2));
      await _tap(t, ExamDeskIds.submit);
      await _tap(t, ExamDeskIds.next);
    }
    expect(_progress(t), '0 of last 10');
  });

  testWidgets(
    'revise: fixed round, N of M, shared results with the review, no early end',
    (t) async {
      final s = examDeskSession([for (var i = 1; i <= 11; i++) mcqItem(i)]);
      final flow = _Flow()..startAtOnce = true;
      t.view.physicalSize = _laptop;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: RoundFlowScope(
            flow: flow,
            child: ExamDeskScreen(
              session: s,
              onExit: () {},
              flow: PlayFlow.revise,
              seed: 1,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // Started at once, without Start.
      expect(_progress(t), 'Question 1 of 11');
      expect(find.byKey(ExamDeskIds.lastTen), findsNothing);
      for (var i = 0; i < 11; i++) {
        await _tap(t, ExamDeskIds.option(2));
        await _tap(t, ExamDeskIds.submit);
        await _tap(t, ExamDeskIds.next);
      }
      expect(find.byType(RoundResults), findsOneWidget);
      expect(find.text('11 of 11 right'), findsOneWidget);
      expect(find.text('Revision finished'), findsOneWidget);
      expect(flow.rounds, ['exam_desk:3']);
      await _tap(t, ExamDeskIds.reviewOpen);
      expect(find.byKey(ExamDeskIds.reviewItem(0)), findsOneWidget);
      await _tap(t, ExamDeskIds.reviewBack);
      expect(find.byType(RoundResults), findsOneWidget);
    },
  );

  testWidgets('keyboard: number picks, Enter submits, Enter goes on', (
    t,
  ) async {
    final s = examDeskSession([mcqItem(1), mcqItem(2)]);
    final log = <AnswerResult>[];
    await pumpExamDesk(t, s, size: _laptop, onAnswered: (r, _) => log.add(r));
    Future<void> key(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await t.pumpAndSettle();
    }

    await key(LogicalKeyboardKey.enter);
    expect(_progress(t), 'Question 1 of 2');
    await key(LogicalKeyboardKey.enter); // nothing picked yet
    expect(log, isEmpty);
    await key(LogicalKeyboardKey.digit3);
    expect(find.text('Submit (Enter)'), findsOneWidget);
    await key(LogicalKeyboardKey.enter);
    expect(log.single.correct, isTrue);
    expect(find.text('Next (Enter)'), findsOneWidget);
    await key(LogicalKeyboardKey.enter);
    expect(_progress(t), 'Question 2 of 2');
    await key(LogicalKeyboardKey.escape);
    expect(find.byKey(ExamDeskIds.exitDialog), findsOneWidget);
  });

  testWidgets('after typing and Submit the keys are the game\'s again', (
    t,
  ) async {
    final s = examDeskSession([numericItem(1), mcqItem(2)]);
    await pumpExamDesk(t, s, size: _laptop);
    await _tap(t, ExamDeskIds.start);
    await _tap(t, ExamDeskIds.numericField);
    await t.enterText(find.byKey(ExamDeskIds.numericField), '2.5');
    await t.pumpAndSettle();
    await _tap(t, ExamDeskIds.submit);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(_progress(t), 'Question 2 of 2');
  });

  testWidgets('calculator only where needed, gone after Submit', (t) async {
    final s = examDeskSession([mcqItem(1), calcItem(2)]);
    await pumpExamDesk(t, s);
    await _tap(t, ExamDeskIds.start);
    expect(find.byKey(ExamDeskIds.calculator), findsNothing);
    await _tap(t, ExamDeskIds.option(2));
    await _tap(t, ExamDeskIds.submit);
    await _tap(t, ExamDeskIds.next);
    await _tap(t, ExamDeskIds.calculator);
    expect(find.byKey(ExamDeskIds.calcPanel), findsOneWidget);
    await _tap(t, ExamDeskIds.option(2));
    await _tap(t, ExamDeskIds.submit);
    expect(find.byKey(ExamDeskIds.calcPanel), findsNothing);
    expect(find.byKey(ExamDeskIds.calculator), findsNothing);
  });

  for (final size in [_phone, _sideways, _laptop]) {
    for (final endless in [true, false]) {
      testWidgets(
        '${endless ? 'endless practice' : 'revise'} fits at '
        '${size.width.toInt()}x${size.height.toInt()}, marked, largest text',
        (t) async {
          final items = [
            for (final j in sampleItems()) {...j, 'calculator': true},
          ];
          final s = examDeskSession(items);
          if (endless) s.refill = (count, avoid) => const [];
          await pumpExamDesk(
            t,
            s,
            size: size,
            flow: endless ? PlayFlow.practice : PlayFlow.revise,
          );
          await _tap(t, ExamDeskIds.start);
          for (var i = 0; i < 2; i++) {
            if (find.byKey(ExamDeskIds.zoom).evaluate().isNotEmpty) {
              await _tap(t, ExamDeskIds.zoom);
            } else {
              await _tap(t, ExamDeskIds.more);
              await t.tap(find.byKey(ExamDeskIds.moreZoom));
              await t.pumpAndSettle();
            }
          }
          void fits(String where) {
            expect(t.takeException(), isNull, reason: where);
            final top = t.getRect(find.byKey(ExamDeskIds.topBar));
            final bottom = t.getRect(find.byKey(ExamDeskIds.bottomBar));
            expect(top.top, greaterThanOrEqualTo(0));
            expect(bottom.bottom, lessThanOrEqualTo(size.height));
          }

          for (var q = 0; q < items.length; q++) {
            fits('question ${q + 1}');
            await _answerAnything(t, items[q]);
            await _tap(t, ExamDeskIds.submit);
            fits('marked ${q + 1}');
            // The feedback scrolls itself into view inside the frame.
            final box = t.getRect(find.byKey(ExamDeskIds.feedback));
            expect(
              box.bottom,
              lessThanOrEqualTo(
                t.getRect(find.byKey(ExamDeskIds.bottomBar)).top,
              ),
            );
            await _tap(t, ExamDeskIds.next);
          }
          expect(t.takeException(), isNull, reason: 'results');
        },
      );
    }
  }
}

/// Fills in a complete (not necessarily right) answer.
Future<void> _answerAnything(WidgetTester t, Map<String, dynamic> j) async {
  final item = ContentItem(j);
  switch (item.type) {
    case ItemType.mcq:
      await _tap(t, ExamDeskIds.option(0));
      if (deskTwoAnswers(item)) await _tap(t, ExamDeskIds.option(1));
    case ItemType.numeric:
      await t.ensureVisible(find.byKey(ExamDeskIds.numericField));
      await t.enterText(find.byKey(ExamDeskIds.numericField), '9');
      await t.pumpAndSettle();
    case ItemType.cloze:
      final choices = clozeChoices(item);
      for (final g in clozeGapIds(item)) {
        if (choices != null) {
          await _tap(t, ExamDeskIds.clozeGap(g));
          await t.tap(find.byKey(ExamDeskIds.clozeChoice(g, 1)).last);
        } else {
          await t.ensureVisible(find.byKey(ExamDeskIds.clozeGap(g)));
          await t.enterText(find.byKey(ExamDeskIds.clozeGap(g)), 'x');
        }
        await t.pumpAndSettle();
      }
    case ItemType.category:
      for (var r = 0; r < categoryRows(item).length; r++) {
        await _tap(t, ExamDeskIds.categoryCell(r, 0));
      }
    case ItemType.series:
      for (var i = 0; i < seriesSteps(item).length; i++) {
        await _tap(t, ExamDeskIds.seriesCard(i));
        await _tap(t, ExamDeskIds.seriesSlot(seriesSteps(item).length - 1 - i));
      }
    case ItemType.pairs:
      for (var i = 0; i < pairsOf(item).length; i++) {
        await _tap(t, ExamDeskIds.pairLeft(i));
        await _tap(t, ExamDeskIds.pairRight(i));
      }
    case ItemType.word:
      break;
  }
}
