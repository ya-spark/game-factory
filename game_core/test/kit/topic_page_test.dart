import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';
import 'package:game_core/kit/kit.dart';

Lesson sample() => Lesson.fromJson(
  jsonDecode(
    File('test/fixtures/lessons/sample_times_tables.lesson.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>,
);

Future<void> pump(
  WidgetTester t,
  Size size, {
  bool updated = false,
  bool seen = false,
  double scale = 1,
  VoidCallback? onRead,
  VoidCallback? onStart,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: TopicLessonPage(
        title: 'Times tables',
        lesson: sample(),
        updated: updated,
        seen: seen,
        onRead: onRead ?? () {},
        onStart: onStart ?? () {},
        onBack: () {},
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the topic page offers the lesson and the questions', (t) async {
    var read = 0, start = 0;
    await pump(
      t,
      const Size(390, 844),
      onRead: () => read++,
      onStart: () => start++,
    );
    expect(find.byKey(LessonIds.topicPage), findsOneWidget);
    expect(find.text('Times tables'), findsOneWidget);
    expect(find.textContaining('Read the lesson (about'), findsOneWidget);
    expect(find.text('Start the questions'), findsOneWidget);
    expect(find.byKey(LessonIds.updatedDot), findsNothing);
    await t.tap(find.byKey(LessonIds.topicRead));
    await t.tap(find.byKey(LessonIds.topicStart));
    expect([read, start], [1, 1]);
  });

  testWidgets('the Lesson updated dot shows only when the lesson changed', (
    t,
  ) async {
    await pump(t, const Size(390, 844), updated: true, seen: true);
    expect(find.byKey(LessonIds.updatedDot), findsOneWidget);
    expect(find.text('Lesson updated'), findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(844, 390), Size(1280, 720)]) {
    testWidgets('no overflow at ${size.width}x${size.height} and 150% text', (
      t,
    ) async {
      await pump(t, size, scale: 1.5, updated: true);
      expect(t.takeException(), isNull);
      expect(find.byKey(LessonIds.topicStart), findsOneWidget);
    });
  }

  test('LessonState says when a lesson changed after it was read', () {
    expect(const LessonState(seen: 1).updatedFor(2), isTrue);
    expect(const LessonState(seen: 2).updatedFor(2), isFalse);
    expect(
      const LessonState().updatedFor(2),
      isFalse,
    ); // never read: first visit
    expect(const LessonState(skipped: true).updatedFor(2), isFalse);
  });
}
