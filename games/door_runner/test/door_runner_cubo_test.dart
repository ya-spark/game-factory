import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_door_runner/src/ui/door_runner_cubo.dart';
import 'package:game_door_runner/src/ui/door_runner_question.dart';

void main() {
  test('Cubo paints every pose without errors', () {
    final poses = <CuboPainter>[
      CuboPainter(phase: 0.1, speed: 1),
      CuboPainter(phase: 0, speed: 0),
      CuboPainter(phase: 0.2, speed: 1, hopTime: 0.09, hopDir: -1),
      CuboPainter(phase: 0.2, speed: 1, rush: 0.5),
      CuboPainter(phase: 0, speed: 1, happyTime: 0.25),
      CuboPainter(phase: 0, speed: 1, happyTime: 2),
      CuboPainter(phase: 0, speed: 1, dazed: true, dazeTime: 0.1),
      CuboPainter(phase: 0, speed: 1, dazed: true, dazeTime: 0.4),
      CuboPainter(phase: 0, speed: 1, body: const Color(0xFFFFC740), marker: 1),
      CuboPainter(phase: 0, speed: 1, marker: 2),
      for (final f in [0.05, 0.5, 1.3, 1.9, 2.5, 2.95])
        CuboPainter(phase: 0, speed: 1, finaleTime: f),
      CuboPainter(phase: 0, speed: 1, dazed: true, dazeTime: 3),
    ];
    for (final p in poses) {
      final rec = ui.PictureRecorder();
      p.paint(Canvas(rec), const Size(72, 72));
      rec.endRecording().dispose();
    }
  });

  test('Cubo repaints when the pose changes', () {
    final a = CuboPainter(phase: 0, speed: 1);
    expect(CuboPainter(phase: 0, speed: 1).shouldRepaint(a), isFalse);
    expect(CuboPainter(phase: 0, speed: 1, rush: 0.3).shouldRepaint(a), isTrue);
    expect(
      CuboPainter(phase: 0, speed: 1, happyTime: 0).shouldRepaint(a),
      isTrue,
    );
  });

  test('a long question shrinks to fit four lines on a phone instead of being cut', () {
    const short = 'What is 0.5 as a percentage?';
    const long =
        'A jacket costs 80 dollars; take 25% off then 10% off. What is the price now?';
    const phone = 300.0; // test text is a block font, wider than the real one
    expect(questionFontSize(short, phone, TextScaler.noScaling), 20);
    final size = questionFontSize(long, phone, TextScaler.noScaling);
    expect(size, lessThan(20));
    final tp = TextPainter(
      text: TextSpan(
        text: long,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: questionMaxLines,
    )..layout(maxWidth: phone);
    expect(tp.didExceedMaxLines, isFalse);
  });
}
