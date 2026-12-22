/// Test helpers for containers and for this package's own tests: a session from plain item maps and a harness.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'src/exam_desk_screen.dart';

/// A session over [items] (item JSON maps), in the given order.
QuizSession examDeskSession(
  List<Map<String, dynamic>> items, {
  String subject = 'maths',
  int year = 7,
}) {
  final packs = [
    LoadedPack(
      ContentPack({
        'id': 'exam',
        'version': 1,
        'lang': 'en-AU',
        'subject': subject,
        'year': year,
        'topic': 't',
        'title': 'Exam',
        'items': items,
      }),
    ),
  ];
  return QuizSession(
    items: [
      for (final i in packs.single.pack.items)
        PoolItem(
          item: i,
          packId: 'exam',
          subject: subject,
          year: year,
          topic: 't',
        ),
    ],
    progress: const ChildProgress(),
    packs: packs,
    rewardsConfig: const RewardsConfig(),
    today: 100,
    gameId: 'exam_desk',
  );
}

/// Pumps Exam desk at [size] (a phone by default) with the default (no-op) host.
Future<void> pumpExamDesk(
  WidgetTester tester,
  QuizSession session, {
  Size size = const Size(390, 844),
  VoidCallback? onExit,
  void Function(AnswerResult, QuizSession)? onAnswered,
  GameReadAloud? reader,
  int seed = 1,
  PlayFlow flow = PlayFlow.practice,
  Duration? timeLimit,
}) async {
  // The timed test's countdown reads the wall clock: follow the test's own.
  final clock = QuizSession.clock;
  QuizSession.clock = () => tester.binding.clock.now();
  addTearDown(() => QuizSession.clock = clock);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: ExamDeskScreen(
        session: session,
        onExit: onExit ?? () {},
        onAnswered: onAnswered,
        reader: reader,
        seed: seed,
        flow: flow,
        timeLimit: timeLimit,
      ),
    ),
  );
  await tester.pump();
}
