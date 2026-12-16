import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';
import 'package:flutter_game_template/ui/lesson_screen.dart';
import 'package:flutter_game_template/ui/test_ids.dart';

Lesson sample() => Lesson.fromJson(
  jsonDecode(
    File(
      '../../game_core/test/fixtures/lessons/sample_times_tables.lesson.json',
    ).readAsStringSync(),
  ) as Map<String, dynamic>,
);

Future<void> pump(
  WidgetTester t,
  Size size, {
  double textScale = 1,
  void Function()? onSkip,
  void Function(int)? onTry,
  bool reduceMotion = false,
  Brightness brightness = Brightness.light,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: brightness,
        ),
      ),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: child!,
      ),
      home: LessonScreen(
        lesson: sample(),
        onSkip: onSkip ?? () {},
        onTry: onTry ?? (_) {},
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> readAll(WidgetTester t) async {
  for (
    var guard = 0;
    guard < 60 && t.any(find.byKey(TestIds.lessonNext));
    guard++
  ) {
    await t.tap(find.byKey(TestIds.lessonNext));
    await t.pumpAndSettle();
  }
}

void main() {
  const sizes = {
    'phone': Size(390, 844),
    'landscape': Size(844, 390),
    'laptop': Size(1280, 720),
  };
  for (final e in sizes.entries) {
    testWidgets('${e.key}: no overflow, Skip visible, reads to the last card', (
      t,
    ) async {
      await pump(t, e.value);
      expect(find.byKey(TestIds.lessonScreen), findsOneWidget);
      expect(find.byKey(TestIds.lessonSkip), findsOneWidget);
      expect(
        t.getRect(find.byKey(TestIds.lessonSkip)).bottom,
        lessThan(e.value.height),
      );
      await readAll(t);
      expect(t.takeException(), isNull);
      expect(find.byKey(TestIds.lessonTry), findsOneWidget);
      expect(find.text('Try 5 questions'), findsOneWidget);
    });
    testWidgets('${e.key}: text scale 1.5 and dark theme do not overflow', (
      t,
    ) async {
      await pump(t, e.value, textScale: 1.5, brightness: Brightness.dark);
      await readAll(t);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Next and Back move between cards; Back is off on the first card',
    (t) async {
      await pump(t, sizes['phone']!);
      expect(
        t.widget<OutlinedButton>(find.byKey(TestIds.lessonPrev)).onPressed,
        isNull,
      );
      await t.tap(find.byKey(TestIds.lessonNext));
      await t.pumpAndSettle();
      expect(
        t.widget<OutlinedButton>(find.byKey(TestIds.lessonPrev)).onPressed,
        isNotNull,
      );
      await t.tap(find.byKey(TestIds.lessonPrev));
      await t.pumpAndSettle();
      expect(find.text(sample().sections.first.heading), findsOneWidget);
    },
  );

  testWidgets(
    'a worked example reveals one step at a time and then the answer',
    (t) async {
      await pump(t, sizes['phone']!);
      await t.tap(find.byKey(TestIds.lessonNext)); // to the example
      await t.pumpAndSettle();
      expect(find.text('Show next step'), findsOneWidget);
      expect(find.textContaining('Answer:'), findsNothing);
      final steps = sample().sections[1].steps.length;
      for (var i = 1; i < steps; i++) {
        await t.tap(find.byKey(TestIds.lessonNext));
        await t.pumpAndSettle();
      }
      expect(find.textContaining('Answer:'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    },
  );

  testWidgets('Skip and the last button call back', (t) async {
    var skipped = 0;
    int? tried;
    await pump(
      t,
      sizes['laptop']!,
      onSkip: () => skipped++,
      onTry: (n) => tried = n,
    );
    await t.tap(find.byKey(TestIds.lessonSkip));
    expect(skipped, 1);
    await readAll(t);
    await t.tap(find.byKey(TestIds.lessonTry));
    expect(tried, 5);
  });

  testWidgets('arrow keys move between cards', (t) async {
    await pump(t, sizes['laptop']!);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(
      t.widget<OutlinedButton>(find.byKey(TestIds.lessonPrev)).onPressed,
      isNotNull,
    );
  });

  testWidgets('reduced motion still shows the diagram', (t) async {
    await pump(t, sizes['phone']!, reduceMotion: true);
    expect(find.byKey(TestIds.lessonDiagram), findsOneWidget);
  });

  testWidgets('fractions are stacked and read as a/b', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LessonRichText(
            'Take {3/4} of *20*.',
            style: TextStyle(fontSize: 17),
          ),
        ),
      ),
    );
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.bySemanticsLabel('Take 3/4 of 20.'), findsOneWidget);
  });
}
