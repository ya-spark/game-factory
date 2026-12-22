import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_exam_desk/exam_desk.dart';
import 'package:game_exam_desk/testing.dart';

import 'items.dart';

class FakeReader implements GameReadAloud {
  final List<String> said = [];
  @override
  Future<void> read(String text, {String? audioRef}) async => said.add(text);
  @override
  Future<void> stop() async {}
}

class FakeFlow extends RoundFlow {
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
  }) => null;
}

const phone = Size(390, 844);
const phoneSideways = Size(844, 390);
const laptop = Size(1280, 720);

Future<void> tap(WidgetTester t, Key k) async {
  await t.ensureVisible(find.byKey(k).first);
  await t.pump();
  await t.tap(find.byKey(k).first);
  await t.pump();
}

Future<void> start(WidgetTester t) async {
  await tap(t, ExamDeskIds.start);
  expect(find.byKey(ExamDeskIds.topBar), findsOneWidget);
}

String progress(WidgetTester t) =>
    t.widget<Text>(find.byKey(ExamDeskIds.progress)).data!;

void noOverflow(WidgetTester t, String where) =>
    expect(t.takeException(), isNull, reason: where);

void main() {
  testWidgets(
    'answers every style, flags, ends, finishes and reports each answer in order',
    (t) async {
      final s = examDeskSession(sampleItems());
      final log = <AnswerResult>[];
      var exited = false;
      await pumpExamDesk(
        t,
        s,
        flow: PlayFlow.timed,
        onAnswered: (r, _) => log.add(r),
        onExit: () => exited = true,
      );
      expect(find.byKey(ExamDeskIds.intro), findsOneWidget);
      await start(t);
      expect(progress(t), '1 of 8');

      // 1 mcq: radio
      await tap(t, ExamDeskIds.option(2));
      await tap(t, ExamDeskIds.flag);
      expect(find.text('Flagged'), findsOneWidget);
      await tap(t, ExamDeskIds.next);
      // 2 two answers: tick boxes
      expect(find.byKey(ExamDeskIds.twoNote), findsOneWidget);
      await tap(t, ExamDeskIds.option(0));
      await tap(t, ExamDeskIds.option(3));
      await tap(t, ExamDeskIds.next);
      // 3 numeric with a needed figure
      expect(find.byKey(ExamDeskIds.figure), findsOneWidget);
      await tap(t, ExamDeskIds.figure);
      expect(find.byKey(ExamDeskIds.figureDialog), findsOneWidget);
      await tap(t, ExamDeskIds.figureClose);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(ExamDeskIds.numericField), '2.5');
      await t.pump();
      await tap(t, ExamDeskIds.next);
      // 4 cloze typed
      await t.enterText(find.byKey(ExamDeskIds.clozeGap('1')), 'seven');
      await t.enterText(find.byKey(ExamDeskIds.clozeGap('2')), '14');
      await t.pump();
      await tap(t, ExamDeskIds.next);
      // 5 cloze drop-down
      await tap(t, ExamDeskIds.clozeGap('1'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(ExamDeskIds.clozeChoice('1', 0)).last);
      await t.pumpAndSettle();
      await tap(t, ExamDeskIds.next);
      // 6 category grid
      await tap(t, ExamDeskIds.categoryCell(0, 0));
      await tap(t, ExamDeskIds.categoryCell(1, 1));
      await tap(t, ExamDeskIds.categoryCell(2, 1)); // wrong on purpose
      await tap(t, ExamDeskIds.next);
      // 7 series: tap a card then a place; one by dragging
      for (var step = 0; step < 3; step++) {
        await tap(t, ExamDeskIds.seriesCard(step));
        await tap(t, ExamDeskIds.seriesSlot(step));
      }
      await t.ensureVisible(find.byKey(ExamDeskIds.seriesSlot(3)));
      await t.pump();
      final card = t.getCenter(find.byKey(ExamDeskIds.seriesCard(3)));
      final slot = t.getCenter(find.byKey(ExamDeskIds.seriesSlot(3)));
      await t.timedDragFrom(
        card,
        slot - card,
        const Duration(milliseconds: 400),
      );
      await t.pumpAndSettle();
      await tap(t, ExamDeskIds.next);
      // 8 pairs: tap left then right
      for (var i = 0; i < 3; i++) {
        await tap(t, ExamDeskIds.pairLeft(i));
        await tap(t, ExamDeskIds.pairRight(i));
      }
      // Next on the last question: the end page
      await tap(t, ExamDeskIds.next);
      expect(find.byKey(ExamDeskIds.endPage), findsOneWidget);
      expect(
        find.text('You have reached the end of the test.'),
        findsOneWidget,
      );
      await tap(t, ExamDeskIds.endFilter('flagged'));
      expect(find.byKey(ExamDeskIds.endTile(0)), findsOneWidget);
      expect(find.byKey(ExamDeskIds.endTile(1)), findsNothing);
      await tap(t, ExamDeskIds.endFilter('answered'));
      expect(find.byKey(ExamDeskIds.endTile(7)), findsOneWidget);
      // Back to question 1 from a tile, then Next to 2 and the end again through the navigator
      await tap(t, ExamDeskIds.endTile(0));
      expect(progress(t), '1 of 8');
      await tap(t, ExamDeskIds.navigator);
      expect(find.byKey(ExamDeskIds.navigatorDialog), findsOneWidget);
      await tap(t, ExamDeskIds.navTile(7));
      await t.pumpAndSettle();
      expect(progress(t), '8 of 8');
      await tap(t, ExamDeskIds.next);
      expect(log, isEmpty, reason: 'nothing is marked before Finish');
      await tap(t, ExamDeskIds.finish);
      expect(find.byKey(ExamDeskIds.finishDialog), findsOneWidget);
      await tap(t, ExamDeskIds.finishConfirm);
      await t.pumpAndSettle();

      expect(log.length, 8);
      expect(log.map((r) => r.item!.id), [
        for (var i = 1; i <= 8; i++) 'exam.$i',
      ]);
      expect(log.map((r) => r.correct), [
        true,
        true,
        true,
        true,
        true,
        false,
        true,
        true,
      ]);
      expect(log.every((r) => r.coins == 0), isTrue);
      expect(log[0].chosen, '12');
      expect(log[1].chosen, '4 and 9');
      expect(log[2].chosen, '2.5 m');
      expect(log[2].expected, '2.5 m');
      expect(log[5].expected, '12: Even; 7: Odd; 30: Even');
      expect(log.every((r) => r.timeMs != null), isTrue);
      expect(s.finished, isTrue);

      expect(find.byKey(ExamDeskIds.results), findsOneWidget);
      expect(find.text('You got 7 of 8 right (88%)'), findsOneWidget);
      expect(find.byKey(ExamDeskIds.reviewItem(0)), findsOneWidget);
      await t.scrollUntilVisible(
        find.byKey(ExamDeskIds.done),
        300,
        scrollable: find.descendant(
          of: find.byKey(ExamDeskIds.review),
          matching: find.byType(Scrollable),
        ),
      );
      await tap(t, ExamDeskIds.done);
      expect(exited, isTrue);
    },
  );

  testWidgets('the calculator shows only on questions that need it', (t) async {
    final s = examDeskSession([mcqItem(1), calcItem(2), mcqItem(3)]);
    await pumpExamDesk(t, s, size: laptop, flow: PlayFlow.timed);
    await start(t);
    expect(find.byKey(ExamDeskIds.calculator), findsNothing);
    await tap(t, ExamDeskIds.next);
    await tap(t, ExamDeskIds.calculator);
    for (final k in ['1', '2', 'multiply', '3', 'equals']) {
      await tap(t, ExamDeskIds.calcKey(k));
    }
    expect(t.widget<Text>(find.byKey(ExamDeskIds.calcDisplay)).data, '36');
    await tap(t, ExamDeskIds.next);
    expect(find.byKey(ExamDeskIds.calculator), findsNothing);
    expect(find.byKey(ExamDeskIds.calcPanel), findsNothing);
  });

  testWidgets(
    'the clock: hide time, and at zero the test closes and is marked at once',
    (t) async {
      final s = examDeskSession([mcqItem(1), mcqItem(2)]);
      final log = <AnswerResult>[];
      await pumpExamDesk(
        t,
        s,
        flow: PlayFlow.timed,
        onAnswered: (r, _) => log.add(r),
      );
      await start(t);
      expect(t.widget<Text>(find.byKey(ExamDeskIds.timer)).data, '03:00');
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<Text>(find.byKey(ExamDeskIds.timer)).data, '02:59');
      await tap(t, ExamDeskIds.hideTime);
      expect(t.widget<Text>(find.byKey(ExamDeskIds.timer)).data, '');
      await tap(t, ExamDeskIds.hideTime);
      await tap(t, ExamDeskIds.option(2));
      // A dialog is open when the time runs out: it closes too.
      await tap(t, ExamDeskIds.navigator);
      await t.pump(const Duration(seconds: 180));
      await t.pumpAndSettle();
      expect(find.byKey(ExamDeskIds.navigatorDialog), findsNothing);
      expect(find.byKey(ExamDeskIds.endPage), findsNothing);
      expect(find.byKey(ExamDeskIds.results), findsOneWidget);
      expect(find.byKey(ExamDeskIds.timeUpNote), findsOneWidget);
      expect(log.map((r) => r.correct), [true, false]);
      expect(log.map((r) => r.timedOut), [false, true]);
      expect(log[1].chosen, isNull);
    },
  );

  testWidgets('the clock runs on while the app is hidden', (t) async {
    final s = examDeskSession([mcqItem(1), mcqItem(2)]);
    final log = <AnswerResult>[];
    var now = DateTime(2027);
    await pumpExamDesk(
      t,
      s,
      flow: PlayFlow.timed,
      timeLimit: const Duration(minutes: 10),
      onAnswered: (r, _) => log.add(r),
    );
    QuizSession.clock = () => now;
    await start(t);
    expect(t.widget<Text>(find.byKey(ExamDeskIds.timer)).data, '10:00');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 4));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(t.widget<Text>(find.byKey(ExamDeskIds.timer)).data, '06:00');
    now = now.add(const Duration(hours: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.byKey(ExamDeskIds.timeUpNote), findsOneWidget);
    expect(log.length, 2);
    expect(log.every((r) => r.timedOut), isTrue);
  });

  testWidgets('results in the web flow: shared results, then the review', (
    t,
  ) async {
    final s = examDeskSession([mcqItem(1), twoItem(2)]);
    t.view.physicalSize = laptop;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final flow = FakeFlow();
    await t.pumpWidget(
      MaterialApp(
        home: RoundFlowScope(
          flow: flow,
          child: ExamDeskScreen(
            session: s,
            onExit: () {},
            seed: 1,
            flow: PlayFlow.timed,
          ),
        ),
      ),
    );
    await t.pump();
    await start(t);
    await tap(t, ExamDeskIds.option(2));
    await tap(t, ExamDeskIds.next);
    await tap(t, ExamDeskIds.next);
    await tap(t, ExamDeskIds.finish);
    await tap(t, ExamDeskIds.finishConfirm);
    await t.pumpAndSettle();
    expect(find.byType(RoundResults), findsOneWidget);
    await tap(t, ExamDeskIds.reviewOpen);
    expect(find.byKey(ExamDeskIds.reviewItem(1)), findsOneWidget);
    expect(find.textContaining('Your answer: Not answered'), findsOneWidget);
    await tap(t, ExamDeskIds.reviewBack);
    expect(find.byType(RoundResults), findsOneWidget);
  });

  testWidgets(
    'keyboard on a laptop: arrows, number keys, Q reads, Esc asks to leave',
    (t) async {
      final reader = FakeReader();
      final s = examDeskSession([mcqItem(1), mcqItem(2), mcqItem(3)]);
      var exited = false;
      await pumpExamDesk(
        t,
        s,
        size: laptop,
        reader: reader,
        flow: PlayFlow.timed,
        onExit: () => exited = true,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(progress(t), 'Question 1 of 3');
      await t.sendKeyEvent(LogicalKeyboardKey.digit3);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.keyQ);
      await t.pump();
      expect(reader.said.single, contains('what is 3 × 4?'));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump();
      expect(progress(t), 'Question 2 of 3');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pump();
      await tap(t, ExamDeskIds.navigator);
      // tile 1 shows answered (dark fill, white number)
      final tile = find.descendant(
        of: find.byKey(ExamDeskIds.navTile(0)),
        matching: find.text('1'),
      );
      expect(t.widget<Text>(tile).style!.color, Colors.white);
      await tap(t, ExamDeskIds.navigatorClose);
      await t.pumpAndSettle();
      expect(
        find.text('Next (→)'),
        findsOneWidget,
        reason: 'key tips on a laptop',
      );
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byKey(ExamDeskIds.exitDialog), findsOneWidget);
      await tap(t, ExamDeskIds.exitConfirm);
      expect(exited, isTrue);
    },
  );

  testWidgets(
    'typing in a box keeps the keys: digits go in the box, not to the game',
    (t) async {
      final s = examDeskSession([numericItem(1), mcqItem(2)]);
      await pumpExamDesk(t, s, size: laptop, flow: PlayFlow.timed);
      await start(t);
      await t.tap(find.byKey(ExamDeskIds.numericField));
      await t.pump();
      await t.enterText(find.byKey(ExamDeskIds.numericField), '2');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump();
      expect(progress(t), 'Question 1 of 2');
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextField>(),
        isNotNull,
      );
    },
  );

  testWidgets(
    'no key tips on a phone; the compact bar folds zoom and read aloud',
    (t) async {
      final s = examDeskSession(sampleItems());
      await pumpExamDesk(t, s, reader: FakeReader(), flow: PlayFlow.timed);
      await start(t);
      expect(find.text('Next'), findsOneWidget);
      expect(find.byKey(ExamDeskIds.zoom), findsNothing);
      expect(find.byKey(ExamDeskIds.speak), findsNothing);
      await tap(t, ExamDeskIds.more);
      await t.pumpAndSettle();
      expect(find.byKey(ExamDeskIds.moreSpeak), findsOneWidget);
      await t.tap(find.byKey(ExamDeskIds.moreZoom));
      await t.pumpAndSettle();
      final scale = MediaQuery.textScalerOf(
        t.element(find.byKey(ExamDeskIds.prompt)),
      ).scale(10);
      expect(scale, closeTo(12.5, .01));
    },
  );

  for (final size in [phone, phoneSideways, laptop]) {
    testWidgets(
      'every question style fits at ${size.width.toInt()}x${size.height.toInt()} '
      '(largest text, calculator open), and the page never scrolls',
      (t) async {
        final s = examDeskSession([
          for (final j in sampleItems()) {...j, 'calculator': true},
        ]);
        await pumpExamDesk(
          t,
          s,
          size: size,
          reader: FakeReader(),
          flow: PlayFlow.timed,
        );
        noOverflow(t, 'intro');
        await start(t);
        if (find.byKey(ExamDeskIds.zoom).evaluate().isNotEmpty) {
          await tap(t, ExamDeskIds.zoom);
          await tap(t, ExamDeskIds.zoom);
        } else {
          for (var i = 0; i < 2; i++) {
            await tap(t, ExamDeskIds.more);
            await t.pumpAndSettle();
            await t.tap(find.byKey(ExamDeskIds.moreZoom));
            await t.pumpAndSettle();
          }
        }
        await tap(t, ExamDeskIds.calculator);
        expect(find.byKey(ExamDeskIds.calcPanel), findsOneWidget);
        for (var q = 0; q < 8; q++) {
          noOverflow(t, 'question ${q + 1}');
          // The bars stay inside the window: the frame never scrolls.
          final top = t.getRect(find.byKey(ExamDeskIds.topBar));
          final bottom = t.getRect(find.byKey(ExamDeskIds.bottomBar));
          expect(top.top, greaterThanOrEqualTo(0));
          expect(bottom.bottom, lessThanOrEqualTo(size.height));
          final calc = t.getRect(find.byKey(ExamDeskIds.calcPanel));
          expect(calc.bottom, lessThanOrEqualTo(bottom.top));
          expect(calc.top, greaterThanOrEqualTo(top.bottom));
          await tap(t, ExamDeskIds.next);
        }
        expect(find.byKey(ExamDeskIds.endPage), findsOneWidget);
        noOverflow(t, 'end page');
        await tap(t, ExamDeskIds.navigator);
        noOverflow(t, 'navigator');
        await tap(t, ExamDeskIds.navigatorClose);
        await t.pumpAndSettle();
        await tap(t, ExamDeskIds.finish);
        await tap(t, ExamDeskIds.finishConfirm);
        await t.pumpAndSettle();
        noOverflow(t, 'results');
      },
    );
  }
}
